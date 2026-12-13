import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_profile.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/fortify_module.dart';
import 'package:game_core/src/agents/rule_based/map_scan.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'ai_player';
const rival = 'player';

GameState world() {
  final tiles = [
    for (var x = -30; x <= 60; x++)
      for (var y = -30; y <= 30; y++) Tile(position: pos(x, y), type: TileType.grass),
  ];
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap(seed: 1).withTiles(tiles),
        units: [
          for (var i = 0; i < 4; i++) UnitFactory.createUnit(UnitType.architect, pos(i, 1), ownerID: me),
        ],
        buildings: [
          Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
          Building.create(BuildingType.cityCenter, pos(50, 0), ownerID: rival),
          // The economy gate: a farm, a lumber camp and a mine.
          Building.create(BuildingType.farm, pos(-8, 8), ownerID: me),
          Building.create(BuildingType.lumberCamp, pos(-8, 10), ownerID: me),
          Building.create(BuildingType.mine, pos(-8, 12), ownerID: me),
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 60,
        research: {me: PlayerResearch(completed: TechTree.standard.technologies.map((t) => t.id).toSet())},
      );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  return s.updatePlayerResources(me, res);
}

GameState round(GameState s, AiMemory mem) {
  s = s.copyWith(turn: s.turn + 1, units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
  mem.homeBusy.clear();
  final session = AgentSession(s, me);
  final plan = AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.mediumEnhanced.profile);
  FortifyModule(session, mem, plan).run();
  return session.state;
}

List<Building> mine(GameState s, BuildingType t) =>
    s.buildings.where((b) => b.ownerID == me && b.type == t).toList();

void main() {
  setUp(() => GameRng.seed(1));

  test('a turtle builds an inner and an outer ring with towers between them', () {
    var s = world();
    final mem = AiMemory();
    for (var i = 0; i < 120; i++) {
      s = round(s, mem);
    }
    final c = pos(0, 0);
    final walls = mine(s, BuildingType.wall);
    final towers = mine(s, BuildingType.defensiveTower);
    int at(Iterable<Building> bs, int d) => bs.where((b) => b.position.manhattanDistance(c) == d).length;
    expect(at(walls, FortifyModule.innerRing), greaterThanOrEqualTo(8));
    expect(at(walls, FortifyModule.outerRing), greaterThanOrEqualTo(8));
    expect(at(towers, FortifyModule.towerRing), greaterThanOrEqualTo(3));
  });

  test('walls leave the economy a reserve', () {
    var s = world();
    var res = s.getPlayerResources(me);
    for (final t in ResourceType.values) {
      res = res.add(t, -4950);
    }
    s = s.updatePlayerResources(me, res);
    final mem = AiMemory();
    for (var i = 0; i < 30; i++) {
      s = round(s, mem);
    }
    for (final e in FortifyModule.reserve.entries) {
      expect(s.getPlayerResources(me).getAmount(e.key), greaterThanOrEqualTo(e.value));
    }
  });

  test('own walls do not block own units', () {
    var s = world();
    final mem = AiMemory();
    for (var i = 0; i < 60; i++) {
      s = round(s, mem);
    }
    final u = UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 1), ownerID: me);
    expect(s.buildings.where((b) => b.type == BuildingType.wall && b.ownerID == me), isNotEmpty);
    expect(MapScan(s).blockedFor(u, pos(3, 0)), isFalse);
  });

  for (final level in [AiDifficulty.mediumEnhanced, AiDifficulty.hard]) {
    test('${level.name} with a chosen turtle doctrine (adaptive style) walls itself in', () {
      final profile = level.profile.copyWith(fixedDoctrine: 'turtle');
      expect(profile.style, StyleMode.adaptive);
      var s = world();
      final agent = RuleBasedAgent(profile: profile);
      for (var i = 0; i < 80; i++) {
        s = s.copyWith(turn: s.turn + 1, units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
        final session = AgentSession(s, me);
        agent.playTurn(session);
        s = session.state;
      }
      expect(mine(s, BuildingType.wall).length, greaterThanOrEqualTo(5));
    });
  }
}
