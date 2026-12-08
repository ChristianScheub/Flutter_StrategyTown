import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

/// A passive human fortress (level-20 towers and walls around the capital)
/// against one rule-based AI. Reports how many AI fighters the towers killed
/// and how the AI is doing. Usage: dart run tool/fort_sim.dart [seed] [turns]
void main(List<String> args) {
  TurnOrchestrator.verbose = false;
  final seed = args.isNotEmpty ? int.parse(args[0]) : 1;
  final turns = args.length > 1 ? int.parse(args[1]) : 120;
  GameRng.seed(seed);
  GameEventLog.enabled = true;
  GameEventLog.entries.clear();

  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initSinglePlayerGame();
  final ctl = c.read(gameControllerProvider);
  final notifier = c.read(gameStateProvider.notifier);
  const human = 'human_player_1';

  // Give the human a capital first (turns pass with a passive human otherwise).
  for (var i = 0; i < 2; i++) { ctl.endTurn(); }
  var s = c.read(gameStateProvider);
  final settler = s.units.where((u) => u.ownerID == human && u.type == UnitType.settler).firstOrNull;
  if (settler != null) { ctl.selectUnit(settler.id); ctl.foundCity(); }
  s = c.read(gameStateProvider);
  final city = s.buildings.where((b) => b.ownerID == human && b.type == BuildingType.cityCenter).firstOrNull;
  if (city == null) { print('no human city'); return; }

  // Fortress: towers on a ring at distance 3 (level 20) and walls at 4.
  var st = s;
  void place(BuildingType t, int x, int y, int level) {
    final p = Position(x: x, y: y);
    if (!st.map.getTile(p).isWalkable || st.buildings.any((b) => b.position == p)) return;
    var b = Building.create(t, p, ownerID: human);
    for (var l = 1; l < level; l++) { b = b.upgrade(); }
    st = st.copyWith(buildings: [...st.buildings, b], map: st.map.withTile(st.map.getTile(p).copyWith(hasBuilding: true)));
  }
  final cx = city.position.x, cy = city.position.y;
  for (final d in [(3, 0), (-3, 0), (0, 3), (0, -3), (2, 2), (-2, -2), (2, -2), (-2, 2)]) {
    place(BuildingType.defensiveTower, cx + d.$1, cy + d.$2, 20);
  }
  notifier.updateState(st);

  var aiFightersKilledByTowers = 0;
  var lastLog = 0;
  for (var i = 0; i < turns; i++) {
    final g = c.read(gameStateProvider);
    if (g.isGameOver) { print('GAME OVER turn ${g.turn} winner=${g.winnerId}'); break; }
    ctl.endTurn();
    for (var k = lastLog; k < GameEventLog.entries.length; k++) {
      final e = GameEventLog.entries[k];
      if (e.contains('KILLED') && e.contains('of ai_player_1') && e.contains('by tower')) aiFightersKilledByTowers++;
    }
    lastLog = GameEventLog.entries.length;
  }
  final g = c.read(gameStateProvider);
  final ai = g.units.where((u) => u.ownerID == 'ai_player_1').toList();
  final army = ai.where((u) => u.isCombatUnit && u.type != UnitType.commander).length;
  final r = g.getPlayerResources('ai_player_1');
  // Where did the kills happen? (first and last few)
  final kills = GameEventLog.entries.where((e) => e.contains('KILLED') && e.contains('of ai_player_1') && e.contains('by tower')).toList();
  final spots = <String, int>{};
  for (final k in kills) { final m = RegExp(r'\((-?\d+,-?\d+)\)').firstMatch(k); if (m != null) spots[m.group(1)!] = (spots[m.group(1)!] ?? 0) + 1; }
  final top = (spots.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(4).map((e) => '${e.key}x${e.value}').join(' ');
  print('kill spots: $top; human city at (${city.position.x},${city.position.y})');
  print('seed $seed turn ${g.turn}: AI units=${ai.length} army=$army killedByTowers=$aiFightersKilledByTowers '
      'cities=${g.buildings.where((b) => b.ownerID == 'ai_player_1' && b.type == BuildingType.cityCenter).length} '
      'food=${r.getAmount(ResourceType.food)} wood=${r.getAmount(ResourceType.wood)} humanCity=${g.buildings.any((b) => b.ownerID == human && b.type == BuildingType.cityCenter)}');
}
