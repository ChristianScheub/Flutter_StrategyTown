/// Plays one training game.
library;

import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/mlp.dart';
import 'package:game_core/src/agents/neural/neural_agent.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:riverpod/riverpod.dart';

import '../early_call.dart';
import '../player_spec.dart';
import 'fixed_opponents.dart';
import 'game_mix.dart';

/// How a training game came out for the learning player.
class Outcome {
  /// 1 won, -1 lost, 0 open at the round limit.
  final int result;
  final int rounds;

  /// From -1 (lost) to +1.2 (won fast): the outcome, and if open how well it stood.
  final double fitness;

  /// How long the game took to compute.
  final int millis;

  const Outcome(this.result, this.rounds, this.fitness, {this.millis = 0});

  /// The fitness of a game: a fast win counts a little more, a lost game still
  /// tells how close it was, an open one counts by the standing.
  factory Outcome.of(int result, int rounds, int maxRounds, double standing, {int millis = 0}) => Outcome(
        result,
        rounds,
        result == 0
            ? 0.8 * standing
            : result == 1
                ? 1 + 0.2 * (1 - rounds / maxRounds)
                : -1 + 0.4 * (standing + 1) / 2,
        millis: millis,
      );
}

/// How [me] stands by the points of the game (cities, buildings, economy, army,
/// research): from -1 to +1, 0 for an equal share among the players.
double pointsStanding(GameState s, String me, List<String> everyone) {
  final points = ScoreService.getAllPlayerPoints(s);
  final total = everyone.fold(0, (a, id) => a + (points[id] ?? 0));
  if (total <= 0) return 0;
  final fair = 1 / everyone.length;
  final span = fair > 1 - fair ? fair : 1 - fair;
  return (((points[me] ?? 0) / total - fair) / span).clamp(-1.0, 1.0);
}

/// A game is stuck when no city was founded, taken or razed for this many
/// rounds, after [stallFrom]; it then counts as open, by the standing.
const int stallRounds = 300;
const int stallFrom = 500;

/// The round limit of a game with [players] players when a two player game
/// gets [maxRounds]. Time per round grows steeply with the players, and every
/// game of a generation is played dozens of times: a single game of seven
/// players over 600 rounds held up a whole generation for hours.
int roundsFor(int players, int maxRounds) => players <= 3
    ? maxRounds
    : players == 4
        ? maxRounds * 2 ~/ 3
        : maxRounds ~/ 3;

/// The rules that end a game early, for a round limit of [limit]. They are made
/// for 600 rounds; a shorter game is called in proportion, or they would never
/// apply to it. A longer one keeps them.
EarlyCall earlyCallFor(int limit) => EarlyCall(from: min(400, limit * 2 ~/ 3), hold: min(150, limit ~/ 4));

StallWatch stallWatchFor(int limit) =>
    StallWatch(from: min(stallFrom, limit * 5 ~/ 6), after: min(stallRounds, limit ~/ 2));

/// Watches the cities of a game and tells when nothing moves any more.
class StallWatch {
  final int after, from;
  String _cities = '';
  int _since = 0;

  StallWatch({this.after = stallRounds, this.from = stallFrom});

  /// [cities] names every city and its owner; true when the game is stuck.
  bool stuck(int turn, String cities) {
    if (cities != _cities) {
      _cities = cities;
      _since = turn;
    }
    return turn >= from && turn - _since >= after;
  }
}

/// Plays [spec] with [network] in the seat of the learner; other seats with a
/// network play the built-in one. The game ends early when the learner is out,
/// one side is so far ahead that it is decided (see [EarlyCall]) or nothing
/// moves any more (see [StallWatch]).
///
/// Uses global settings of the engine: one game at a time per isolate.
Outcome playGame(GameSpec spec, Mlp network, {int maxRounds = 2000}) {
  final clock = Stopwatch()..start();
  final limit = roundsFor(spec.seats.length, maxRounds);
  TurnOrchestrator.verbose = false;
  GameRng.seed(spec.seed);
  final c = ProviderContainer();
  try {
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: spec.seats.length, distance: spec.distance);
    final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
    final me = ids[spec.learnerSeat];
    final notifier = c.read(gameStateProvider.notifier);
    for (var i = 0; i < ids.length; i++) {
      final fixed = fixedOpponents[spec.seats[i]];
      final profile = parsePlayerSpec(fixed == null ? spec.seats[i] : 'hard');
      notifier.setAiPlayerProfile(ids[i], profile);
      if (!profile.handicap.isNone) {
        notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], profile.handicap));
      }
      // Every network player has its own network: the candidate only for the learner.
      if (fixed != null) {
        externalKnobs[ids[i]] = fixed;
      } else if (profile.neural) {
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
    final call = earlyCallFor(limit);
    final stall = stallWatchFor(limit);
    List<int>? called;
    var state = c.read(gameStateProvider);
    for (var i = 0; i < limit; i++) {
      if (state.isGameOver || state.isEliminated(me)) break;
      controller.endTurn();
      state = c.read(gameStateProvider);
      if (state.turn % 5 == 0) {
        called = _look(call, state, ids);
        if (called != null) break;
        if (stall.stuck(state.turn, _cities(state))) break;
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
    return Outcome.of(result, state.turn, limit, pointsStanding(state, me, ids), millis: clock.elapsedMilliseconds);
  } finally {
    neuralPlayers.clear();
    externalKnobs.clear();
    c.dispose();
  }
}

String _cities(GameState s) => [
      for (final b in s.buildings)
        if (b.type == BuildingType.cityCenter) '${b.position.x},${b.position.y}:${b.ownerID}'
    ].join(';');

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
