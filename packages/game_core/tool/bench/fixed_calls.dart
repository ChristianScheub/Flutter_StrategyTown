import 'dart:convert';

import 'package:game_core/game_core.dart';

import 'sim.dart';
import 'package:game_ai/internals.dart';

/// The fixed calls of the performance gate (arsenal concept, N-02 (2), PR 0.3c).
///
/// After a change that moves the computer players or the fights on purpose, the head and the base play different
/// games, and the totals of a played game measure the trajectory: one more war raises them. The gate therefore runs a
/// fixed set of calls on a fixed save, with no computer player, and counts the work of the engine in them. The program
/// depends on nothing but the save:
///
///  (a) [PathFinder.reachable] with the unit's full budget for the first [unitLimit] land units of the save in id order
///      that are not on board a boat;
///  (b) [PathFinder.path] for the same units to the position of the nearest building of another owner (Manhattan
///      distance, ties by building id);
///  (c) for the first [moveLimit] of those units that have a valid move: `executeCommand` of a `MoveUnit` to the first tile
///      of [MovementRules.validMoves] (the state it returns goes on to the next call), each followed by one
///      [Perception.of] for the unit's owner and one read of [GameState.isGameOver] (the game asks both before
///      every command).
///
/// The route and reach memos are on, as in a turn of a computer player (`PathFinder.memoize`), so that the share of
/// queries that are computed shows a memo key that breaks. `calls` counts the queries of (a) and (b), `commands` the
/// commands of (c), refused ones included.
///
/// The numbers 200 and 100 are proposals of the concept; changing one is a new scenario with a new name (a scenario is
/// never changed in place, `tool/bench/README.md`), so [version] is part of the hash of every `calls` scenario.
const int unitLimit = 200, moveLimit = 100;

/// Part of the scenario hash: what the program does, in a line.
const String version = 'fixed-calls-1: reach+path of the first $unitLimit land units in id order, then $moveLimit moves';

/// The program on the save [save] (the scenarios `calls-mid` and `calls-late`).
Map<String, dynamic> runFixedCalls(String save, {String? stripTech}) {
  CentralPlayers.verbose = false;
  GameEventLog.enabled = false;
  GameRng.seed(1);
  final state = GameState.fromJson(jsonDecode(loadSaveText(save)) as Map<String, dynamic>);
  return runFixedCallsOn(withoutTechnology(state, stripTech));
}

/// The program on [start], with at most [units] land units and [moves] commands (the test of the hand counts uses
/// small numbers on a small field; the scenarios use the proposals of the concept).
Map<String, dynamic> runFixedCallsOn(GameState start, {int units = unitLimit, int moves = moveLimit}) {
  var state = start;
  // Making or loading [start] drew ids; the count starts again, so that `idCalls` is what the calls themselves draw.
  GameRng.seed(1);
  final chosen = [
    for (final u in state.units)
      if (u.spec.domain == UnitDomain.land && !state.isEmbarked(u.id)) u,
  ]..sort((a, b) => a.id.compareTo(b.id));
  if (chosen.length > units) chosen.removeRange(units, chosen.length);
  final ids = [for (final u in chosen) u.id];

  // The counters start at 0 and count from here on.
  PathFinder.measure = true;
  GameState.measure = true;
  Perception.measure = true;
  Perception.perceptionScans = Perception.concealTiles = 0;
  PathFinder.pathCalls = PathFinder.reachCalls = PathFinder.pathNodes = PathFinder.reachNodes = 0;
  PathFinder.pathMicros = PathFinder.reachMicros = 0;
  GameState.gameOverRuns = 0;
  ResearchRules.victorsRuns = 0;
  final wasMemoizing = PathFinder.memoize;
  PathFinder.memoize = true;
  PathFinder.clearMemo();
  final sw = Stopwatch()..start();
  var calls = 0, commands = 0, accepted = 0, lookedAt = 0;
  final stealth = [for (final u in start.units) if (u.spec.stealth != null) u].length;

  // (a) and (b): what each unit could reach and the way to the nearest foreign building.
  for (final unit in chosen) {
    PathFinder.reachable(state, unit, unit.maxActions);
    calls++;
    final target = _nearestForeignBuilding(state, unit);
    if (target != null) {
      PathFinder.path(state, unit, target);
      calls++;
    }
  }

  // (c) moves, each with the perception of the owner and the game-over question.
  for (final id in ids) {
    if (commands >= moves) break;
    final unit = state.units.where((u) => u.id == id).firstOrNull;
    if (unit == null) continue;
    final valid = MovementRules.validMoves(state, unit);
    if (valid.isEmpty) continue;
    final result = executeCommand(state, MoveUnit(unit.ownerID, unit.id, valid.first));
    commands++;
    if (result.ok) {
      accepted++;
      state = result.state;
    }
    Perception.of(state, unit.ownerID);
    if (state.isGameOver) lookedAt++;
  }
  sw.stop();

  final out = <String, dynamic>{
    'counters': {
      'pathCalls': PathFinder.pathCalls,
      'reachCalls': PathFinder.reachCalls,
      'idCalls': GameRng.idCalls,
      'pathNodes': PathFinder.pathNodes,
      'reachNodes': PathFinder.reachNodes,
      'gameOverRuns': GameState.gameOverRuns,
      'victorsRuns': ResearchRules.victorsRuns,
      'calls': calls,
      'commands': commands,
      // The concealment layer (N-02b): the concealed sets worked out and the tiles they looked at; `stealthUnits` and `stealthDiamond` (the tiles
      // one unit's scan may look at, `2r^2 + 2r + 1`) give the bound of the gate.
      'perceptionScans': Perception.perceptionScans,
      'concealTiles': Perception.concealTiles,
      'stealthUnits': stealth,
      'stealthDiamond': _diamond(start),
    },
    // Information, not a gate: what the commands did (the fingerprint of the state they led to).
    'result': {'units': chosen.length, 'accepted': accepted, 'gameOver': lookedAt, 'final': GameRecorder.checksum(state)},
    'totalMs': double.parse((sw.elapsedMicroseconds / 1000).toStringAsFixed(3)),
    'peakRssMb': 0,
  };
  PathFinder.measure = false;
  GameState.measure = false;
  Perception.measure = false;
  PathFinder.memoize = wasMemoizing;
  PathFinder.clearMemo();
  return out;
}

/// The tiles that the scan of one stealth unit may look at in [state]: the diamond of the largest detection range of any medium of a stealth
/// unit that stands in it, `2r^2 + 2r + 1` with `r = max(1, the largest base range + the largest bonus of any player - the least signature)`.
int _diamond(GameState state) {
  var r = 1;
  for (final u in state.units) {
    final stealth = u.spec.stealth;
    if (stealth == null) continue;
    var bonus = 0;
    for (final p in state.research.keys) {
      final b = StealthRules.bonusOf(state, p, stealth.medium);
      if (b > bonus) bonus = b;
    }
    final reach = StealthRules.rangeOf(StealthRules.maxBase(stealth.medium), bonus, stealth.signature);
    if (reach > r) r = reach;
  }
  return 2 * r * r + 2 * r + 1;
}

/// The position of the building of another owner that is nearest to [unit] (Manhattan distance, ties by the lower
/// building id); null when no other owner has one.
Position? _nearestForeignBuilding(GameState state, Unit unit) {
  Building? best;
  var bestDistance = 1 << 30;
  for (final b in state.buildings) {
    if (b.ownerID == unit.ownerID) continue;
    final d = b.position.manhattanDistance(unit.position);
    if (d < bestDistance || d == bestDistance && b.id.compareTo(best!.id) < 0) {
      best = b;
      bestDistance = d;
    }
  }
  return best?.position;
}
