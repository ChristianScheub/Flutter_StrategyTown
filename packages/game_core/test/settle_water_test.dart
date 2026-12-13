import 'dart:io';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/expansion_module.dart';
import 'package:game_core/src/agents/rule_based/hunt_module.dart';
import 'package:game_core/src/agents/rule_based/settle_water.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'ai_player';
const rival = 'player';

/// An island of mine (x -14..-10, y -2..2: too small for a second city of
/// mine) in the water, and free land beyond it from x [shore] on, [shore] +
/// 1 - (-9) tiles of water away: three tiles wide at -6, wide at 6.
GameState world({required int shore, int west = -14, List<Unit> units = const []}) {
  final tiles = <Tile>[];
  for (var x = -60; x <= 40; x++) {
    for (var y = -50; y <= 50; y++) {
      final island = x >= west && x <= -10 && y >= -2 && y <= 2;
      final main = x >= shore;
      tiles.add(Tile(position: pos(x, y), type: island || main ? TileType.grass : TileType.water));
    }
  }
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap(seed: 1).withTiles(tiles),
        units: units,
        buildings: [
          Building.create(BuildingType.cityCenter, pos(-12, 0), ownerID: me),
          // The rival's city, far in the free land.
          Building.create(BuildingType.cityCenter, pos(40, 30), ownerID: rival),
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 150,
        research: {me: PlayerResearch(completed: TechTree.standard.technologies.map((t) => t.id).toSet())},
      );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 3000);
  }
  return s.updatePlayerResources(me, res);
}

/// One round of the settlers' side: the units can act again, then the hunt
/// (which carries the settlers over the water) and the settlers go.
GameState round(GameState s, AiMemory mem) {
  s = s.copyWith(turn: s.turn + 1, units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
  mem.homeBusy.clear();
  mem.drafted.clear();
  final session = AgentSession(s, me);
  final plan = AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.mediumEnhanced.profile);
  HuntModule(session, plan, mem).run();
  ExpansionModule(session, mem).run();
  return session.state;
}

List<Building> myCities(GameState s) =>
    s.buildings.where((b) => b.type == BuildingType.cityCenter && b.ownerID == me).toList();

void main() {
  setUp(() => GameRng.seed(1));
  tearDown(AiExperiment.off.clear);

  test('over narrow water an architect bridges the water and the settler founds a city on the mainland', () {
    var s = world(shore: -6, units: [
      UnitFactory.createUnit(UnitType.settler, pos(-11, 1), ownerID: me),
      UnitFactory.createUnit(UnitType.architect, pos(-11, 0), ownerID: me),
    ]);
    final mem = AiMemory();
    for (var i = 0; i < 40 && myCities(s).length < 2; i++) {
      s = round(s, mem);
    }
    final cities = myCities(s);
    expect(cities.length, 2);
    expect(cities.last.position.x, greaterThanOrEqualTo(-6));
    expect(s.buildings.where((b) => b.type == BuildingType.dam && b.ownerID == me), isNotEmpty);
  });

  test('over wide water a boat takes the settler from a harbour to the mainland', () {
    var s = world(shore: 6, units: [
      UnitFactory.createUnit(UnitType.settler, pos(-11, 1), ownerID: me),
      UnitFactory.createUnit(UnitType.architect, pos(-11, 0), ownerID: me),
      UnitFactory.createUnit(UnitType.soldierTroop, pos(-12, 1), ownerID: me),
      UnitFactory.createUnit(UnitType.soldierTroop, pos(-12, -1), ownerID: me),
    ]);
    final mem = AiMemory();
    for (var i = 0; i < 80 && myCities(s).length < 2; i++) {
      s = round(s, mem);
      // The architect has done its work: it leaves the pier free.
      if (s.buildings.any((b) => b.type == BuildingType.harbour)) {
        s = s.copyWith(units: [for (final u in s.units) if (u.type != UnitType.architect) u]);
      }
      if (Platform.environment.containsKey('TRACE')) {
        print('${s.turn} ${[for (final u in s.units) if (u.ownerID == me) '${u.type.name}@${u.position.x},${u.position.y}${s.isEmbarked(u.id) ? "*" : ""}'].join(' ')} goal=${mem.huntGoal} site=${mem.settleSite} port=${mem.huntPortSite} sail=${mem.huntSailing}');
      }
    }
    expect(s.buildings.where((b) => b.type == BuildingType.harbour && b.ownerID == me), isNotEmpty);
    final cities = myCities(s);
    expect(cities.length, 2);
    expect(cities.last.position.x, greaterThanOrEqualTo(6));
  });

  test('switched off, the settler stays on the island', () {
    AiExperiment.off.add(SettleWater.name);
    var s = world(shore: -6, units: [
      UnitFactory.createUnit(UnitType.settler, pos(-11, 1), ownerID: me),
      UnitFactory.createUnit(UnitType.architect, pos(-11, 0), ownerID: me),
    ]);
    final mem = AiMemory();
    for (var i = 0; i < 40; i++) {
      s = round(s, mem);
    }
    expect(myCities(s).length, 1);
    expect(s.buildings.where((b) => b.type == BuildingType.dam), isEmpty);
  });

  test('with land left on the island the settler stays and nothing is built over the water', () {
    var s = world(shore: 6, west: -22, units: [
      UnitFactory.createUnit(UnitType.settler, pos(-11, 1), ownerID: me),
      UnitFactory.createUnit(UnitType.architect, pos(-11, 0), ownerID: me),
    ]);
    final mem = AiMemory();
    for (var i = 0; i < 40 && myCities(s).length < 2; i++) {
      s = round(s, mem);
    }
    expect(myCities(s).length, 2);
    expect(myCities(s).last.position.x, lessThan(-10));
    expect(s.buildings.where((b) => b.type == BuildingType.dam || b.type == BuildingType.harbour), isEmpty);
  });
}
