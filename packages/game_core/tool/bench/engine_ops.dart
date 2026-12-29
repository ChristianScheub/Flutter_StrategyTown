import 'dart:convert';
import 'dart:math' as math;

import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

import 'sim.dart';
import 'package:game_ai/internals.dart';

/// Single engine operations on a saved game, timed without computer players
/// (what `tool/perf_bench.dart` did, with a fixed save, a check that every
/// command really applies, and best-of-N so that noise stays out).
///
/// Each row: `minMs` (the number to compare), `medianMs`, `applied` (false when
/// the command was refused: the row then only times the refusal).
Map<String, dynamic> runEngineOps(String save, {int reps = 15}) {
  CentralPlayers.verbose = false;
  GameEventLog.enabled = false;
  GameRng.seed(1);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2, distance: StartDistance.near);
  final text = loadSaveText(save);
  final rows = <String, dynamic>{};

  void op(String name, void Function() f, {int? n, bool applied = true}) {
    final r = n ?? reps;
    for (var i = 0; i < 3; i++) {
      f(); // warm-up (the JIT; caches that the game keeps between calls)
    }
    final sw = Stopwatch();
    // A fast call is timed in a batch: one sample takes at least ~1.5 ms, well
    // above the clock's resolution.
    sw.start();
    f();
    sw.stop();
    final once = math.max(1, sw.elapsedMicroseconds);
    final batch = once >= 1500 ? 1 : math.min(500, (1500 / once).ceil());
    final times = <double>[];
    for (var i = 0; i < r; i++) {
      sw
        ..reset()
        ..start();
      for (var k = 0; k < batch; k++) {
        f();
      }
      sw.stop();
      times.add(sw.elapsedMicroseconds / 1000 / batch);
    }
    times.sort();
    rows[name] = {
      'minMs': double.parse(times.first.toStringAsFixed(4)),
      'medianMs': double.parse(times[times.length ~/ 2].toStringAsFixed(4)),
      'applied': applied,
    };
  }

  late Map<String, dynamic> json;
  op('jsonDecode', () => json = jsonDecode(text) as Map<String, dynamic>, n: 30);
  op('GameState.fromJson', () => GameState.fromJson(json), n: 30);
  final s = GameState.fromJson(json);
  op('toJson+jsonEncode', () => jsonEncode(s.toJson()), n: 30);
  op('GameRecorder.checksum', () => GameRecorder.checksum(s));

  final me = s.playerManager.playerIds.first;
  final mine = s.units.where((u) => u.ownerID == me).toList();
  final myBuildings = s.buildings.where((b) => b.ownerID == me).toList();
  final worker = mine.firstWhere((u) => u.type == UnitType.lumberjack, orElse: () => mine.first);
  final fighter = mine.firstWhere((u) => u.isCombatUnit, orElse: () => mine.first);
  final barracks = myBuildings.firstWhere((b) => b.type == BuildingType.barracks, orElse: () => myBuildings.first);
  final markets = myBuildings.where((b) => b.type == BuildingType.market).toList();

  op('validMoves(worker)', () => MovementRules.validMoves(s, worker));
  op('validMoves(fighter)', () => MovementRules.validMoves(s, fighter));

  void command(String name, GameCommand cmd) {
    final ok = executeCommand(s, cmd).ok;
    op(name, () => executeCommand(s, cmd), applied: ok);
  }

  final targets = MovementRules.validMoves(s, fighter);
  if (targets.isNotEmpty) command('execute MoveUnit', MoveUnit(me, fighter.id, targets.first));
  command('execute Harvest', Harvest(me, worker.id));
  if (markets.isNotEmpty) {
    command('execute Exchange', Exchange(me, markets.first.id, ResourceType.food, ResourceType.wood, 10));
  }
  command('execute TrainUnit', TrainUnit(me, barracks.id, UnitType.archer));
  command('execute UpgradeBuilding', UpgradeBuilding(me, barracks.id));
  command('execute BuildWithUnit', BuildWithUnit(me, worker.id, BuildingType.farm));

  op('TurnService.finishRound (no AI)', () => TurnService.finishRound(s), n: 30);
  op('GameState.nextTurn', () => s.nextTurn(), n: 30);
  c.dispose();
  return {
    'rows': rows,
    'units': s.units.length,
    'buildings': s.buildings.length,
    'peakRssMb': 0,
  };
}
