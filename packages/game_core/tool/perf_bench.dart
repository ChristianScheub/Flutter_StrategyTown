import 'dart:convert';
import 'dart:io';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

/// Times the engine on a big saved game (see tool/ai_duel.dart --save-at):
/// loading, saving, single commands and the end of a round.
///
///   `dart run tool/perf_bench.dart <save.json> [repeats]`
void main(List<String> args) {
  CentralAi.install();
  CentralPlayers.verbose = false;
  final file = args.isNotEmpty ? args[0] : 'tool/saves/big.json';
  final reps = args.length > 1 ? int.parse(args[1]) : 20;
  final text = File(file).readAsStringSync();
  const me = 'human_player_1';

  double ms(void Function() f, [int n = 0]) {
    final r = n == 0 ? reps : n;
    f();
    final w = Stopwatch()..start();
    for (var i = 0; i < r; i++) {
      f();
    }
    return w.elapsedMicroseconds / r / 1000;
  }

  void row(String name, double v) => print('${name.padRight(34)} ${v.toStringAsFixed(2).padLeft(9)} ms');

  GameEventLog.enabled = Platform.environment['EVLOG'] != '0';
  GameEventLog.printTogether = false;
  GameRng.seed(1);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initSinglePlayerGame();
  final notifier = c.read(gameStateProvider.notifier);
  final ctl = c.read(gameControllerProvider);
  late GameState s;
  row('jsonDecode', ms(() => jsonDecode(text), 5));
  final json = jsonDecode(text) as Map<String, dynamic>;
  row('GameState.fromJson', ms(() => GameState.fromJson(json), 5));
  s = GameState.fromJson(json);
  notifier.updateState(s);
  row('toJson+jsonEncode', ms(() => jsonEncode(s.toJson()), 5));
  print('units ${s.units.length} buildings ${s.buildings.length}');

  final mine = s.units.where((u) => u.ownerID == me).toList();
  final myB = s.buildings.where((b) => b.ownerID == me).toList();
  final worker = mine.firstWhere((u) => u.type == UnitType.lumberjack, orElse: () => mine.first);
  final market = myB.where((b) => b.type == BuildingType.market).toList();
  final barracks = myB.firstWhere((b) => b.type == BuildingType.barracks, orElse: () => myB.first);

  row('ScoreService.ranking', ms(() => ScoreService.getPlayerRanking(s)));
  row('StatsService.of x4', ms(() {
    for (final id in s.playerManager.playerIds) {
      StatsService.of(s, id);
    }
  }));
  row('validMoves(worker)', ms(() => MovementRules.validMoves(s, worker)));
  final fighter = mine.firstWhere((u) => u.isCombatUnit, orElse: () => mine.first);
  row('validMoves(fighter)', ms(() => MovementRules.validMoves(s, fighter)));

  // Commands that fail validation still pay the pre-check; dispatch the ones that apply.
  final tgt = MovementRules.validMoves(s, fighter);
  if (tgt.isNotEmpty) {
    row('execute MoveUnit (no notifier)', ms(() => executeCommand(s, MoveUnit(me, fighter.id, tgt.first))));
    row('dispatch MoveUnit', ms(() {
      notifier.updateState(s);
      notifier.dispatch(MoveUnit(me, fighter.id, tgt.first));
    }));
  }
  row('execute Harvest', ms(() => executeCommand(s, Harvest(me, worker.id))));
  if (market.isNotEmpty) {
    row('execute Exchange', ms(() => executeCommand(
        s, Exchange(me, market.first.id, ResourceType.food, ResourceType.wood, 10))));
  }
  row('execute TrainUnit', ms(() => executeCommand(s, TrainUnit(me, barracks.id, UnitType.archer))));
  row('execute UpgradeBuilding', ms(() => executeCommand(s, UpgradeBuilding(me, barracks.id))));
  row('execute BuildWithUnit', ms(() => executeCommand(s, BuildWithUnit(me, worker.id, BuildingType.farm))));

  row('finishRound (no AI)', ms(() => TurnService.finishRound(s), 10));
  row('  towers+nextTurn only', ms(() => s.nextTurn(), 10));
  row('  withRoundStats', ms(() => TurnService.withRoundStats(s, s.turn), 10));
  row('  FogRules.endOfRound', ms(() => FogRules.endOfRound(s, round: s.turn), 10));

  // End of round, one at a time, from the same state.
  final w = Stopwatch();
  var total = 0.0;
  const rounds = 3;
  for (var i = 0; i < rounds; i++) {
    w
      ..reset()
      ..start();
    ctl.endTurn();
    total += w.elapsedMicroseconds / 1000;
  }
  row('endTurn (avg of $rounds)', total / rounds);
  c.dispose();
}
