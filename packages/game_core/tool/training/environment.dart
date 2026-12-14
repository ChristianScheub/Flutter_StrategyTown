/// Plays one training game.
library;

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/episode.dart' show standing;
import 'package:game_core/src/agents/neural/mlp.dart';
import 'package:game_core/src/agents/neural/neural_agent.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:riverpod/riverpod.dart';

import '../early_call.dart';
import '../player_spec.dart';
import 'game_mix.dart';

/// How a training game came out for the learning player.
class Outcome {
  /// 1 won, -1 lost, 0 open at the round limit.
  final int result;
  final int rounds;

  /// From -1 (lost) to +1.2 (won fast): the outcome, and if open how well it stood.
  final double fitness;

  const Outcome(this.result, this.rounds, this.fitness);

  /// The fitness of a game: a fast win counts a little more, a lost game still
  /// tells how close it was, an open one counts by the standing.
  factory Outcome.of(int result, int rounds, int maxRounds, double standing) => Outcome(
        result,
        rounds,
        result == 0
            ? 0.8 * standing
            : result == 1
                ? 1 + 0.2 * (1 - rounds / maxRounds)
                : -1 + 0.4 * (standing + 1) / 2,
      );
}

/// Plays [spec] with [network] in the seat of the learner; other seats with a
/// network play the built-in one. The game ends early when the learner is out
/// or one side is so far ahead that it is decided (see [EarlyCall]).
///
/// Uses global settings of the engine: one game at a time per isolate.
Outcome playGame(GameSpec spec, Mlp network, {int maxRounds = 2000}) {
  TurnOrchestrator.verbose = false;
  GameRng.seed(spec.seed);
  final c = ProviderContainer();
  try {
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: spec.seats.length, distance: spec.distance);
    final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
    final me = ids[spec.learnerSeat];
    final notifier = c.read(gameStateProvider.notifier);
    for (var i = 0; i < ids.length; i++) {
      final profile = parsePlayerSpec(spec.seats[i]);
      notifier.setAiPlayerProfile(ids[i], profile);
      if (!profile.handicap.isNone) {
        notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], profile.handicap));
      }
      // Every network player has its own network: the candidate only for the learner.
      if (profile.neural) {
        final saved = savedHardNetwork;
        if (i == spec.learnerSeat) {
          neuralPlayers[ids[i]] = network;
        } else if (saved != null) {
          neuralPlayers[ids[i]] = saved;
        }
      }
    }
    if (spec.fog) notifier.setFogOfWar(true);
    if (spec.deep) notifier.setDiplomacyDeep(true);
    notifier.setEventFrequency(spec.events);

    final controller = c.read(gameControllerProvider);
    final call = EarlyCall();
    List<int>? called;
    var state = c.read(gameStateProvider);
    for (var i = 0; i < maxRounds; i++) {
      if (state.isGameOver || state.isEliminated(me)) break;
      controller.endTurn();
      state = c.read(gameStateProvider);
      if (state.turn % 5 == 0) {
        called = _look(call, state, ids);
        if (called != null) break;
      }
    }

    var result = 0;
    if (state.isGameOver) {
      result = state.winnerIds.contains(me) ? 1 : -1;
    } else if (state.isEliminated(me)) {
      result = -1;
    } else if (called != null) {
      result = called.contains(spec.learnerSeat) ? 1 : -1;
    }
    return Outcome.of(result, state.turn, maxRounds, standing(state, me, ids));
  } finally {
    neuralPlayers.clear();
    c.dispose();
  }
}

List<int>? _look(EarlyCall call, GameState s, List<String> ids) => call.look(
      s.turn,
      [for (final id in ids) s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length],
      [
        for (final id in ids)
          s.units
              .where((u) => u.ownerID == id && u.isCombatUnit && u.type != UnitType.commander)
              .fold(0.0, (a, u) => a + AiView.strengthOf(u))
      ],
      [
        for (final id in ids)
          s.isEliminated(id)
              ? const <int>[]
              : [
                  ids.indexOf(id),
                  for (final ally in s.diplomacy.alliesOf(id))
                    if (ids.contains(ally) && !s.isEliminated(ally)) ids.indexOf(ally),
                ]
      ],
    );
