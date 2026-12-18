import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/hard_weights.dart';
import 'package:game_core/src/agents/neural/mlp.dart';
import 'package:game_core/src/agents/neural/neural_agent.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import '../tool/player_spec.dart';
import '../tool/training/environment.dart';
import '../tool/training/fixed_opponents.dart';
import '../tool/training/es.dart';
import '../tool/training/game_mix.dart';
import '../tool/training/train.dart';

void main() {
  const mix = GameMix();

  test('the drawn games have the planned shares and only known players', () {
    final games = mix.games(2000, firstSeed: 1);
    for (final g in games) {
      expect(g.seats[g.learnerSeat], learner);
      g.seats.where((seat) => !fixedOpponents.containsKey(seat)).forEach(parsePlayerSpec);
      expect(g.seats.length, inInclusiveRange(2, 8));
    }
    double share(bool Function(GameSpec) test) => games.where(test).length / games.length;
    expect(share((g) => g.seats.length == 2), closeTo(0.28, 0.04));
    expect(share((g) => g.seats.length == 3), closeTo(0.45, 0.04));
    expect(share((g) => g.distance == StartDistance.near), closeTo(0.60, 0.04));
    expect(share((g) => g.distance == StartDistance.far), closeTo(0.10, 0.03));
    expect(share((g) => g.fog), closeTo(0.75, 0.04));
    expect(share((g) => g.deep), closeTo(0.75, 0.04));
    expect(share((g) => g.events != EventFrequency.off), closeTo(0.30, 0.04));
    final opponents = [
      for (final g in games)
        for (var i = 0; i < g.seats.length; i++)
          if (i != g.learnerSeat) g.seats[i]
    ];
    expect(opponents.where((o) => o == 'mediumEnhanced').length / opponents.length, closeTo(0.12, 0.03));
    for (final name in fixedOpponents.keys) {
      expect(opponents, contains(name));
    }
    expect(opponents.where((o) => o.contains('~')).length / opponents.length, closeTo(0.12, 0.03));
  });

  test('the same seed draws the same games, training never the validation maps', () {
    expect('${mix.games(20, firstSeed: 7)}', '${mix.games(20, firstSeed: 7)}');
    expect(trainingSeed(0), greaterThan(validationSeed + 100000));
  });

  test('a game plays out the same way every time', () {
    const game = GameSpec(seed: 3, seats: ['hard', 'hard'], learnerSeat: 1);
    final net = Mlp.random(hardLayers, Random(1));
    final a = playGame(game, net, maxRounds: 60), b = playGame(game, net, maxRounds: 60);
    expect((a.rounds, a.result, a.fitness), (b.rounds, b.result, b.fitness));
    expect(neuralPlayers, isEmpty);
  });

  test('a fast win counts more, a near loss less than a clear one', () {
    expect(Outcome.of(1, 100, 1000, 1).fitness, greaterThan(Outcome.of(1, 900, 1000, 1).fitness));
    expect(Outcome.of(-1, 100, 1000, 0).fitness, greaterThan(Outcome.of(-1, 100, 1000, -1).fitness));
    expect(Outcome.of(0, 1000, 1000, 0.5).fitness, 0.4);
  });

  group('evolution strategy', () {
    test('equal results share a rank and give no step', () {
      expect(centredRanks([1, 1, 1, 1]), [0, 0, 0, 0]);
      expect(centredRanks([3, 1, 2]), [0.5, -0.5, 0]);
      final state = EsState([1, 2]);
      step(state, directions(1, 2, 2), [5, 5, 5, 5], sigma: 0.1, learningRate: 0.1);
      expect(state.theta, [1, 2]);
    });

    test('it climbs towards the better weights', () {
      final state = EsState(List.filled(5, 0.0));
      double score(List<double> w) => -w.fold(0.0, (a, x) => a + (x - 1) * (x - 1));
      for (var gen = 0; gen < 200; gen++) {
        final d = directions(gen, 10, 5);
        step(state, d, [for (final c in candidates(state.theta, d, 0.1)) score(c)], sigma: 0.1, learningRate: 0.05);
      }
      expect(score(state.theta), greaterThan(-0.2));
    });
  });

  test('a run is saved and goes on where it stopped', () async {
    final dir = Directory.systemTemp.createTempSync('train_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    const options = TrainOptions(
        pairs: 1,
        games: 1,
        rounds: 30,
        longEvery: 2,
        longRounds: 40,
        workers: 2,
        validateEvery: 2,
        validationGames: 2,
        mix: GameMix(players: {2: 100}));
    await train(dir, 1, options);
    await train(dir, 1, options);
    final state = jsonDecode(File('${dir.path}/state.json').readAsStringSync()) as Map;
    expect(state['generation'], 2);
    expect((state['params'] as List).length, Mlp.paramCount(hardLayers));
    final history = File('${dir.path}/history.jsonl').readAsLinesSync();
    expect(history.length, 2);
    expect((jsonDecode(history.last) as Map)['validation'], isNotNull);
  });

  test('a new run can start from the weights of another run', () async {
    final first = Directory.systemTemp.createTempSync('from_a');
    final second = Directory.systemTemp.createTempSync('from_b');
    addTearDown(() {
      first.deleteSync(recursive: true);
      second.deleteSync(recursive: true);
    });
    const base = TrainOptions(
        pairs: 1, games: 1, rounds: 30, longEvery: 0, workers: 2, validationGames: 0, mix: GameMix(players: {2: 100}));
    await train(first, 1, base);
    final trained = (jsonDecode(File('${first.path}/state.json').readAsStringSync()) as Map)['params'] as List;
    await train(second, 1, TrainOptions(
        pairs: 1, games: 1, rounds: 30, longEvery: 0, workers: 2, validationGames: 0,
        mix: const GameMix(players: {2: 100}), from: '${first.path}/state.json'));
    final loaded = jsonDecode(File('${second.path}/state.json').readAsStringSync()) as Map;
    expect(loaded['start'], trained, reason: 'the run begins at the weights of the other run');
    expect(loaded['generation'], 1);
  });

  test('a game where no city changes for long counts as stuck', () {
    final watch = StallWatch(after: 100, from: 200);
    expect(watch.stuck(50, 'a'), isFalse);
    expect(watch.stuck(199, 'a'), isFalse, reason: 'not before the start round');
    expect(watch.stuck(200, 'a'), isTrue);
    expect(watch.stuck(210, 'b'), isFalse, reason: 'a city was taken');
    expect(watch.stuck(310, 'b'), isTrue);
  });

  test('a stopped step plays only the missing games, a crash counts as even', () async {
    final dir = Directory.systemTemp.createTempSync('part_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/part.jsonl');
    final games = const GameMix(players: {2: 100}).games(4, firstSeed: 7);
    var played = 0;
    Future<Outcome> fake(GameSpec g, List<int> l, List<double> w, int r) async {
      played++;
      if (g.seed == games[3].seed) throw StateError('boom');
      return const Outcome(1, 10, 1);
    }

    final first = PartCache(file, 'step', 4)..add(0, const Outcome(-1, 5, -1));
    expect(first.done.length, 1);
    file.writeAsStringSync('{"i":1,"res', mode: FileMode.append);
    const o = TrainOptions(workers: 2);
    final results = await playAll([List<double>.filled(3, 0)], games, const [1, 1], o,
        part: PartCache(file, 'step', 4), play: fake);
    expect(played, 3, reason: 'game 0 was already there, the cut line is played again');
    expect([for (final r in results) r.result], [-1, 1, 1, 0]);
    expect(PartCache(file, 'other step', 4).done, isEmpty);
  });

  test('an open game counts by the share of the points', () {
    TurnOrchestrator.verbose = false;
    GameRng.seed(3);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2);
    var s = c.read(gameStateProvider);
    final ids = s.playerManager.playerIds.toList();
    final points = ScoreService.getAllPlayerPoints(s);
    expect(pointsStanding(s, ids[0], ids), closeTo(-pointsStanding(s, ids[1], ids), 1e-9));
    // A farm more is worth points, so it shows in the standing.
    final before = pointsStanding(s, ids[0], ids);
    s = s.copyWith(buildings: [
      ...s.buildings,
      Building.create(BuildingType.farm, Position(x: 0, y: 0), ownerID: ids[0]),
    ]);
    expect(pointsStanding(s, ids[0], ids), greaterThan(before), reason: 'points before: $points');
  });

  test('large games get fewer rounds', () {
    expect([for (final p in [2, 3, 4, 5, 8]) roundsFor(p, 600)], [600, 600, 400, 200, 200]);
  });

  test('short games are called early in proportion', () {
    for (final (limit, from, hold, stall, after) in [
      (1000, 400, 150, 500, 300),
      (600, 400, 150, 500, 300),
      (400, 266, 100, 333, 200),
      (200, 133, 50, 166, 100),
    ]) {
      final call = earlyCallFor(limit);
      final watch = stallWatchFor(limit);
      expect([call.from, call.hold, watch.from, watch.after], [from, hold, stall, after], reason: '$limit');
    }
  });

  test('the fixed frame plays two opponents, two players, the small map', () {
    final games = GameMix.fixedFrame.games(400, firstSeed: 1);
    for (final g in games) {
      expect(g.seats.length, 2);
      expect(g.distance, StartDistance.near);
      expect(g.events, EventFrequency.off);
      g.seats.forEach(parsePlayerSpec);
    }
    final opponents = {for (final g in games) g.seats[1 - g.learnerSeat]};
    expect(opponents, {'hardRules@balanced', 'mediumEnhanced@balanced'});
  });

  test('the stepped frame plays the step and Very hard, only the resources doubled', () {
    final games = GameMix.steppedFrame.games(400, firstSeed: 1);
    final opponents = {for (final g in games) g.seats[1 - g.learnerSeat]};
    expect(opponents, {'hardRules@balanced+res', 'mediumEnhanced@balanced'});
    expect(games.where((g) => g.seats.contains('hardRules@balanced+res')).length / games.length, closeTo(0.6, 0.07));
    final step = parsePlayerSpec('hardRules@balanced+res').handicap;
    expect([step.resourceFactor, step.extraSettlers, step.visionBonus], [2, 0, 0]);
  });
}
