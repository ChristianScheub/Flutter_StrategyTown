import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/hard_weights.dart';
import 'package:game_core/src/agents/neural/mlp.dart';
import 'package:game_core/src/agents/neural/neural_agent.dart';
import 'package:test/test.dart';

import '../tool/player_spec.dart';
import '../tool/training/environment.dart';
import '../tool/training/es.dart';
import '../tool/training/game_mix.dart';
import '../tool/training/train.dart';

void main() {
  const mix = GameMix();

  test('the drawn games have the planned shares and only known players', () {
    final games = mix.games(2000, firstSeed: 1);
    for (final g in games) {
      expect(g.seats[g.learnerSeat], learner);
      g.seats.forEach(parsePlayerSpec);
      expect(g.seats.length, inInclusiveRange(2, 8));
    }
    double share(bool Function(GameSpec) test) => games.where(test).length / games.length;
    expect(share((g) => g.seats.length == 2), closeTo(0.35, 0.04));
    expect(share((g) => g.fog), closeTo(0.75, 0.04));
    expect(share((g) => g.deep), closeTo(0.75, 0.04));
    expect(share((g) => g.events != EventFrequency.off), closeTo(0.30, 0.04));
    final opponents = [
      for (final g in games)
        for (var i = 0; i < g.seats.length; i++)
          if (i != g.learnerSeat) g.seats[i]
    ];
    expect(opponents.where((o) => o == 'mediumEnhanced').length / opponents.length, closeTo(0.15, 0.03));
    expect(opponents.where((o) => o.contains('~')).length / opponents.length, closeTo(0.15, 0.03));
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
}
