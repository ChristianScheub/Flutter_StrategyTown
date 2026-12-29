import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

/// Lets N rule-based AI players play against each other, no human.
/// Usage: dart run tool/ai_sim.dart [turns] [reportEvery] [seed] [players] [veryEasy|easy] [alltech]
void main(List<String> args) {
  CentralAi.install();
  CentralPlayers.verbose = false;
  GameEventLog.enabled = true;
  GameEventLog.entries.clear();
  final turns = args.isNotEmpty ? int.parse(args[0]) : 100;
  final every = args.length > 1 ? int.parse(args[1]) : 10;
  GameRng.seed(args.length > 2 ? int.parse(args[2]) : 1);
  final players = args.length > 3 ? int.parse(args[3]) : 3;

  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players);
  final ctl = c.read(gameControllerProvider);
  final notifier = c.read(gameStateProvider.notifier);
  final level = AiDifficulty.byName(args.length > 4 ? args[4] : 'veryEasy') ?? AiDifficulty.veryEasy;
  if (!ctl.setAiDifficulty(level.name)) notifier.setAiProfile(level.profile);
  // Testing aid: every AI player with a library knows the whole tree, so sea
  // and air get used early.
  final allTech = args.length > 5 && args[5] == 'alltech';
  void grantAllTech() {
    var s = c.read(gameStateProvider);
    final ids = TechTree.standard.technologies.where((t) => t.id != ResearchRules.victoryTech).map((t) => t.id).toSet();
    final research = {...s.research};
    for (final id in s.playerManager.playerIds) {
      if (s.buildings.any((b) => b.ownerID == id && b.type == BuildingType.library)) {
        research[id] = PlayerResearch(completed: ids, active: s.researchOf(id).active);
      }
    }
    notifier.updateState(s.copyWith(research: research));
  }

  String bcount(GameState s, String id, BuildingType t) =>
      '${s.buildings.where((b) => b.ownerID == id && b.type == t).length}';

  void report() {
    final s = c.read(gameStateProvider);
    final phases = notifier.centralPlayers.phases;
    print('--- turn ${s.turn}');
    for (final id in s.playerManager.playerIds) {
      final u = s.units.where((x) => x.ownerID == id).toList();
      final army = u.where((x) => x.isCombatUnit && x.type != UnitType.commander).length;
      final r = s.getPlayerResources(id);
      print('  $id [${phases[id] ?? '-'}] units=${u.length} army=$army '
          'cities=${bcount(s, id, BuildingType.cityCenter)} farms=${bcount(s, id, BuildingType.farm)} '
          'lumber=${bcount(s, id, BuildingType.lumberCamp)} mines=${bcount(s, id, BuildingType.mine)} '
          'barracks=${bcount(s, id, BuildingType.barracks)} towers=${bcount(s, id, BuildingType.defensiveTower)} '
          'res(w/s/i/f)=${r.getAmount(ResourceType.wood)}/${r.getAmount(ResourceType.stone)}/${r.getAmount(ResourceType.iron)}/${r.getAmount(ResourceType.food)} '
          'pts=${s.playerManager.getPlayer(id)?.points} '
          'lib=${bcount(s, id, BuildingType.library)} uni=${bcount(s, id, BuildingType.university)} '
          'techs=${s.researchOf(id).completed.length} '
          'harbour=${bcount(s, id, BuildingType.harbour)} airfield=${bcount(s, id, BuildingType.airfield)} flak=${bcount(s, id, BuildingType.flakTower)} '
          'fish=${u.where((x) => x.type == UnitType.fishingBoat).length} ships=${u.where((x) => x.isCombatUnit && x.isNaval).length} '
          'planes=${u.where((x) => x.isCombatUnit && x.isAir).length}');
    }
  }

  report();
  for (var i = 0; i < turns; i++) {
    if (c.read(gameStateProvider).isGameOver) {
      final s = c.read(gameStateProvider);
      print('GAME OVER at turn ${s.turn}: winner=${s.winnerId}');
      break;
    }
    if (allTech) grantAllTech();
    ctl.endTurn();
    if ((i + 1) % every == 0) report();
  }
  final end = c.read(gameStateProvider);
  for (final e in end.cargo.entries) {
    final carrier = end.units.where((u) => u.id == e.key).firstOrNull;
    print('cargo: ${carrier?.type.name} of ${carrier?.ownerID} at ${carrier?.position} carries ${e.value.length}');
  }
  int count(String word) => GameEventLog.entries.where((e) => e.toLowerCase().contains(word)).length;
  print('events: embark=${count('embark') - count('disembark')} disembark=${count('disembark')} (scout planes/paratroopers/boats at work)');
}
