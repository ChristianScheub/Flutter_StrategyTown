import 'dart:convert';
import 'dart:io';

import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

/// Runs a saved game forward with a passive human and reports how the rule AI
/// does against the human's defences.
/// Usage: `dart run tool/benchmark.dart <save.json> [turns] [seeds]`
void main(List<String> args) {
  CentralAi.install();
  CentralPlayers.verbose = false;
  final file = args.isNotEmpty ? args[0] : 'tool/saves/benchmark_unbesiegbar.json';
  final turns = args.length > 1 ? int.parse(args[1]) : 80;
  final seeds = args.length > 2 ? int.parse(args[2]) : 3;
  const human = 'human_player_1';
  const ai = 'ai_player_1';
  final json = jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;

  var humanSurvived = 0;
  var totalKills = 0;
  var totalArmy = 0;
  for (var seed = 1; seed <= seeds; seed++) {
    GameRng.seed(seed);
    GameEventLog.enabled = true;
    GameEventLog.entries.clear();
    final c = ProviderContainer();
    c.read(initGameForGuiServiceProvider).initSinglePlayerGame();
    final notifier = c.read(gameStateProvider.notifier);
    final ctl = c.read(gameControllerProvider);
    notifier.updateState(GameState.fromJson(json));

    final start = c.read(gameStateProvider).turn;
    var lost = 0; // AI fighters killed
    var captured = 0; // human buildings captured
    var read = 0;
    int? cityFell;
    for (var i = 0; i < turns; i++) {
      final g = c.read(gameStateProvider);
      if (g.isGameOver) break;
      ctl.endTurn();
      if (Platform.environment['DEBUG_AI'] == '1' && (c.read(gameStateProvider).turn % 10 == 0)) { final vv = AiView(c.read(gameStateProvider), ai); print('PHASE t${c.read(gameStateProvider).turn} ${notifier.centralPlayers.phases} army=${vv.army.length} siege=${vv.siegeSize} knownTowers=${vv.knownEnemyTowers.length} visTowers=${vv.visibleEnemyTowers.length} cities=${vv.enemyCities.length}'); }
      for (; read < GameEventLog.entries.length; read++) {
        final e = GameEventLog.entries[read];
        if (e.contains('KILLED') && e.contains('of $ai') && e.contains('by tower')) lost++;
        if (e.contains('CAPTURED') && e.contains('$human ->')) captured++;
        if (e.contains('CAPTURED cityCenter') && e.contains('$human ->')) cityFell ??= c.read(gameStateProvider).turn;
      }
    }
    final g = c.read(gameStateProvider);
    final aiUnits = g.units.where((u) => u.ownerID == ai).toList();
    final army = aiUnits.where((u) => u.isCombatUnit && u.type != UnitType.commander).length;
    final r = g.getPlayerResources(ai);
    final alive = g.buildings.any((b) => b.ownerID == human && b.type == BuildingType.cityCenter);
    if (alive) humanSurvived++;
    totalKills += lost;
    totalArmy += army;
    final kinds = <String, int>{};
    for (final e in GameEventLog.entries.where((e) => e.contains('KILLED') && e.contains('of $ai') && e.contains('by tower'))) {
      final m = RegExp(r'KILLED (\w+) \((-?\d+,-?\d+)\)').firstMatch(e);
      if (m != null) { final k = '${m.group(1)}@${m.group(2)}'; kinds[k] = (kinds[k] ?? 0) + 1; }
    }
    final top = (kinds.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(5).map((e) => '${e.key}x${e.value}').join(' ');
    print('  where the AI loses units: $top');
    print('seed $seed: turns $start->${g.turn} humanCity=${alive ? 'held' : 'FELL at turn $cityFell'} '
        'aiLostToTowers=$lost humanBuildingsCaptured=$captured aiArmy=$army aiUnits=${aiUnits.length} '
        'aiFood=${r.getAmount(ResourceType.food)} gameOver=${g.isGameOver}');
    if (Platform.environment['DEBUG_AI'] == '1') {
      print('AI cities/barracks: ${g.buildings.where((b) => b.ownerID == ai && (b.type == BuildingType.cityCenter || b.type == BuildingType.barracks)).map((b) => '${b.type.name}(${b.position.x},${b.position.y})').join(' ')}');
      final near = GameEventLog.entries.where((e) => e.contains('ai_player_1 move archer') && (e.contains('-> (2,-11)') || e.contains('(2,-11) ->'))).take(8);
      for (final e in near) { print(e); }
    }
    c.dispose();
  }
  print('SUMMARY humanCityHeld=$humanSurvived/$seeds avgAiLostToTowers=${totalKills / seeds} avgAiArmy=${totalArmy / seeds}');
}
