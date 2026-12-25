import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/economy_module.dart';
import 'package:test/test.dart';

import 'ai_counter_picker_test.dart' show world, me, pos;

/// Hard and Very hard leave the harvest once their buildings bring far more than a worker could.
void main() {
  tearDown(AiExperiment.off.clear);

  /// What the worker's turn adds to the store, with [farms] farms of level [level] at home.
  int harvested(UnitType type, ResourceType resource,
      {required int farms, int level = 1, AiDifficulty difficulty = AiDifficulty.hardRules}) {
    final at = pos(-10, 0);
    var s = world(buildings: [
      Building.create(BuildingType.cityCenter, pos(-6, 0), ownerID: me),
      for (var i = 0; i < farms; i++)
        () {
          var farm = Building.create(BuildingType.farm, pos(-20 + i % 10, 5 + i ~/ 10), ownerID: me);
          while (farm.level < level) {
            farm = farm.upgrade();
          }
          return farm;
        }(),
    ]);
    s = s.copyWith(
      units: [UnitFactory.createUnit(type, at, ownerID: me)],
      map: s.map.withTiles([s.map.getTile(at).copyWith(resourceType: resource, resourceAmount: 500)]),
    );
    // No wood, so that nothing is built and the harvest is all there is to do; no stone, so that a miner goes for stone.
    var stock = s.getPlayerResources(me);
    for (final t in [ResourceType.wood, ResourceType.stone]) {
      stock = stock.add(t, -stock.getAmount(t));
    }
    s = s.updatePlayerResources(me, stock);
    final session = AgentSession(s, me);
    final plan = AiPlan.decide(AiView(s, me), AiMemory(), difficulty.profile);
    EconomyModule(session, AiMemory(), plan).run();
    return session.real.getPlayerResources(me).getAmount(resource) - s.getPlayerResources(me).getAmount(resource);
  }

  /// Enough farms that their food is over 100 times a farmer's turn.
  const rich = 60, high = 12;

  test('a poor country harvests', () {
    expect(harvested(UnitType.farmer, ResourceType.food, farms: 1), greaterThan(0));
  });

  test('where the buildings bring far more, the field is left alone', () {
    expect(harvested(UnitType.farmer, ResourceType.food, farms: rich, level: high), 0);
  });

  test('plenty of food does not stop the harvest of what the buildings do not bring', () {
    expect(harvested(UnitType.miner, ResourceType.stone, farms: rich, level: high), greaterThan(0));
  });

  test('Very easy to Medium harvest as before', () {
    for (final d in [AiDifficulty.veryEasy, AiDifficulty.easy, AiDifficulty.medium]) {
      expect(harvested(UnitType.farmer, ResourceType.food, farms: rich, level: high, difficulty: d), greaterThan(0), reason: '$d');
    }
  });

  test('it can be switched off', () {
    AiExperiment.off.add('leaveHarvest');
    expect(harvested(UnitType.farmer, ResourceType.food, farms: rich, level: high), greaterThan(0));
  });

  test('a worker that leaves the harvest is still put to building', () {
    final at = pos(-10, 0);
    var s = world(buildings: [
      Building.create(BuildingType.cityCenter, pos(-6, 0), ownerID: me),
      for (var i = 0; i < 4; i++)
        () {
          var farm = Building.create(BuildingType.farm, pos(-20 + i, 8), ownerID: me);
          while (farm.level < 40) {
            farm = farm.upgrade();
          }
          return farm;
        }(),
    ]);
    s = s.copyWith(
      units: [UnitFactory.createUnit(UnitType.farmer, at, ownerID: me)],
      map: s.map.withTiles([s.map.getTile(at).copyWith(resourceType: ResourceType.food, resourceAmount: 500)]),
    );
    final income = s.collectResourcesForPlayer(me, ResourcesCollection.empty()).getAmount(ResourceType.food);
    expect(income, greaterThanOrEqualTo(EconomyModule.handShare * 45), reason: 'the field is not worth a harvest');
    final session = AgentSession(s, me);
    final plan = AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.hardRules.profile);
    expect(plan.farmsTarget * 2, greaterThan(4), reason: 'another farm is allowed');
    final mem = AiMemory();
    EconomyModule(session, mem, plan).run();
    final built = session.real.buildings.where((b) => b.type == BuildingType.farm).length > 4;
    expect(built || mem.buildSites.isNotEmpty, isTrue, reason: 'it builds or walks to a site');
    expect(session.accepted['harvest'], isNull);
  });
}
