import 'dart:convert';
import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/episode.dart';
import 'package:game_core/src/agents/neural/game_env.dart';
import 'package:game_core/src/agents/neural/hard_weights.dart';
import 'package:game_core/src/agents/neural/mlp.dart';
import 'package:game_core/src/agents/neural/neural_agent.dart';
import 'package:game_core/src/agents/neural/observation.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/strategy_knobs.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

void main() {
  group('the network', () {
    test('has the weights it should and gives numbers between -1 and 1', () {
      expect(Mlp.paramCount(const [54, 32, 14]), 54 * 32 + 32 + 32 * 14 + 14);
      final net = Mlp.random(const [4, 6, 3], Random(1), scale: 2);
      final out = net.forward([1, -1, 0.5, 100]);
      expect(out.length, 3);
      expect(out.every((v) => v >= -1 && v <= 1), isTrue);
      expect(Mlp(const [2, 2], [0, 0, 0, 0, 0, 0]).forward([5, 5]), [0, 0]);
      expect(net.forward([1, -1, 0.5, 100]), out, reason: 'the same input gives the same answer');
    });

    test('the saved network (if there is one) has the size the observation and the dials need', () {
      expect(hardLayers.first, Observation.size);
      expect(hardLayers.last, StrategyKnobs.count);
      if (hardWeights.isNotEmpty) expect(hardWeights.length, Mlp.paramCount(hardLayers));
    });
  });

  group('the dials', () {
    test('neutral dials change nothing, and numbers are clamped to -1..1', () {
      const k = StrategyKnobs.neutral;
      expect(k.citiesFactor, 1);
      expect(k.armyFactor, 1);
      expect(k.attackBoldness, 0);
      expect(k.distanceWeight, closeTo(0.8, 1e-9));
      expect(k.rangedShare, 0.5);
      final big = StrategyKnobs.fromList(List.filled(14, 7));
      expect(big.toList().every((v) => v == 1), isTrue);
      expect(StrategyKnobs.fromList(const []).toList(), StrategyKnobs.neutral.toList());
    });

    test('a doctrine reads the way it is named', () {
      expect(StrategyKnobs.rusher.eagerness, greaterThan(StrategyKnobs.turtle.eagerness));
      expect(StrategyKnobs.boomer.citiesFactor, greaterThan(1));
      expect(StrategyKnobs.skyAndSea.airFactor, greaterThan(1));
    });
  });

  group('the observation', () {
    test('has a fixed size, finite numbers, and tells the situation', () {
      GameRng.seed(2);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3);
      final s = c.read(gameStateProvider);
      final o = Observation.encode(s, 'ai_player_1', AiMemory(), null);
      expect(o.length, Observation.size);
      expect(o.every((v) => v.isFinite), isTrue);
      final war = s.copyWith(diplomacy: s.diplomacy.copyWith(defaultStatus: DiplomaticStatus.war));
      final atWar = Observation.encode(war, 'ai_player_1', AiMemory(), null);
      expect(atWar, isNot(o), reason: 'diplomacy shows in what the network sees');
    });
  });

  group('a player run by a network', () {
    test('the dials set from outside reach the rule AI, and a game with a network runs', () {
      final r = playEpisode(
        network: Mlp(hardLayers, List.filled(Mlp.paramCount(hardLayers), 0.0)),
        opponents: [Opponent.easy],
        seed: 12,
        maxTurns: 40,
      );
      expect(r.turns, greaterThan(30));
      expect(r.fitness, inInclusiveRange(-1, 1.3));
      expect(neuralOverride, isNull, reason: 'the candidate network is taken away again');
    });

    test('a game of three or four players runs, and the network can be placed anywhere', () {
      final net = Mlp(hardLayers, List.filled(Mlp.paramCount(hardLayers), 0.0));
      for (final (opponents, slot) in [
        ([Opponent.veryEasy, Opponent.mediumRich], 1),
        ([Opponent.easy, Opponent.easy, Opponent.veryEasy], 3),
      ]) {
        final r = playEpisode(network: net, opponents: opponents, seed: 21, slot: slot, maxTurns: 30);
        expect(r.fitness, inInclusiveRange(-1, 1.3), reason: '${opponents.length + 1} players, slot $slot');
        expect(r.turns, lessThanOrEqualTo(31)); // the round counter starts at 1
      }
    });

    test('the standing is a fair share: equal is 0, everything is 1, nothing is -1', () {
      GameRng.seed(3);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3);
      final s = c.read(gameStateProvider);
      final ids = ['ai_player_1', 'ai_player_2', 'ai_player_3'];
      expect(standing(s, 'ai_player_1', ids), closeTo(0, 0.01), reason: 'nothing is built yet: nobody has a city');
      // Everything to the first player.
      final only = s.copyWith(
          buildings: s.buildings.where((b) => b.ownerID == 'ai_player_1').toList(),
          units: s.units.where((u) => u.ownerID == 'ai_player_1').toList());
      expect(standing(only, 'ai_player_2', ids), lessThanOrEqualTo(0));
    });

    test('Hard plays Medium logic without the head start, and a zero network adds nothing', () {
      final hard = AiDifficulty.hard.profile;
      expect(hard.doctrines, isTrue);
      expect(hard.handicap.isNone, isTrue);
      String run(AiProfile profile, {Mlp? net}) {
        TurnOrchestrator.verbose = false;
        GameRng.seed(31);
        final c = ProviderContainer();
        addTearDown(c.dispose);
        c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2);
        final n = c.read(gameStateProvider.notifier);
        for (final id in ['ai_player_1', 'ai_player_2']) {
          n.setAiPlayerProfile(id, profile);
        }
        neuralOverride = net;
        final ctl = c.read(gameControllerProvider);
        for (var i = 0; i < 50; i++) {
          ctl.endTurn();
        }
        neuralOverride = null;
        // The level label in the state differs by design; everything else must match.
        final json = Map<String, dynamic>.from(c.read(gameStateProvider).toJson())..remove('aiLevels');
        return jsonEncode(json);
      }

      final plain = run(hard.copyWith(neural: false));
      final withZero = run(hard, net: Mlp(hardLayers, List.filled(Mlp.paramCount(hardLayers), 0.0)));
      expect(withZero, plain, reason: 'dials of 0 must leave the doctrine play unchanged');
    });

    test('the rich Medium starts with 3000 of every resource, a plain Medium does not', () {
      GameRng.seed(5);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2);
      final notifier = c.read(gameStateProvider.notifier);
      final h = Opponent.mediumRich.profile.handicap;
      notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), 'ai_player_1', h));
      final rich = c.read(gameStateProvider).getPlayerResources('ai_player_1');
      for (final t in ResourceType.values) {
        expect(rich.getAmount(t), greaterThanOrEqualTo(3000), reason: t.name);
      }
      expect(c.read(gameStateProvider).getPlayerResources('ai_player_2').getAmount(ResourceType.wood), lessThan(3000));
      expect(Opponent.medium.profile.handicap.resourceFloor, 0);
      expect(Opponent.byName('mediumRich'), isNotNull);
    });

    test('the environment steps: reset gives an observation, step a result', () {
      final env = GameEnv(maxTurns: 30, decisionInterval: 3);
      final first = env.reset(5);
      expect(first.length, Observation.size);
      var steps = 0;
      var done = false;
      while (!done && steps < 20) {
        final r = env.step(List.filled(StrategyKnobs.count, 0.0));
        expect(r.observation.length, Observation.size);
        done = r.done;
        steps++;
      }
      expect(done, isTrue);
      expect(steps, lessThanOrEqualTo(11));
      env.close();
    });

    test('Hard can only be played once a network is built in', () {
      expect(AiDifficulty.hard.available, hardIsTrained);
      expect(AiDifficulty.of(AiDifficulty.hard.profile), AiDifficulty.hard);
    });
  });

  test('a league opponent (frozen network) plays a seat and leaves no trace', () {
    final frozen = Mlp.random(hardLayers, Random(4), scale: 0.3);
    final net = Mlp(hardLayers, List<double>.filled(Mlp.paramCount(hardLayers), 0));
    traceKnobs = true;
    knobTrace.clear();
    final r = playEpisode(
        network: net, opponents: [Opponent.net('net:test', frozen)], seed: 3, maxTurns: 25);
    traceKnobs = false;
    expect(r.turns, greaterThan(0));
    // The seat of the league opponent (player 2) is steered by its own network, the
    // trained one (player 1, all weights zero) keeps neutral dials.
    final mine = knobTrace.where((e) => e.$2 == 'ai_player_1').toList();
    final league = knobTrace.where((e) => e.$2 == 'ai_player_2').toList();
    expect(mine, isNotEmpty);
    expect(league, isNotEmpty);
    expect(mine.every((e) => e.$3.every((v) => v == 0)), isTrue);
    expect(league.any((e) => e.$3.any((v) => v != 0)), isTrue);
    expect(playerNetworks, isEmpty);
    expect(neuralOverride, isNull);
  });
}
