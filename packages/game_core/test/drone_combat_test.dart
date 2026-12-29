import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/testing/rocket_launcher.dart' show healthOf, pos, unit, world;

void main() {
  test('a swarm hits enemies within one tile of the aim and spends its actions',
      () {
    final swarm = unit(UnitType.droneSwarm, 0, 0, 'a');
    final aimed = unit(UnitType.soldierTroop, 1, 0, 'b');
    final beside = unit(UnitType.archer, 1, 1, 'b');
    final far = unit(UnitType.archer, 1, 2, 'b');
    final ally = unit(UnitType.archer, 2, 0, 'c');
    final s = world(units: [swarm, aimed, beside, far, ally]);

    final preview = CombatSystem.breakdown(s, swarm, aimed);
    final hit = CombatRules.attack(s, 'a', swarm.id, aimed.position);
    expect(hit.ok, isTrue, reason: hit.error?.name);
    expect(preview.splash.single.unit.id, beside.id);
    expect(aimed.currentHealth - healthOf(hit.state, aimed), preview.damage);
    expect(beside.currentHealth - healthOf(hit.state, beside),
        preview.splash.single.damage);
    expect(healthOf(hit.state, far), far.currentHealth);
    expect(healthOf(hit.state, ally), ally.currentHealth);
    expect(GameState.unitById(hit.state.units, swarm.id)!.actionsLeft, 0);
  });

  test('laser protection follows the target and applies once at radius three',
      () {
    final drone = unit(UnitType.combatDrone, 0, 0, 'a');
    final target = unit(UnitType.farmer, 1, 0, 'b');
    Building laser(int x, String owner) =>
        Building.create(BuildingType.laserDefence, pos(x, 0), ownerID: owner);
    final s = world(units: [drone, target]);
    final covered = s.copyWith(buildings: [laser(4, 'b'), laser(3, 'b')]);
    final uncovered = s.copyWith(buildings: [laser(5, 'b'), laser(2, 'a')]);
    final preview = CombatSystem.breakdown(covered, drone, target);
    final hit = CombatRules.attack(covered, 'a', drone.id, target.position);
    expect(hit.ok, isTrue);
    expect(preview.lines.singleWhere((l) => l.key == 'laser').factor, 0.70);
    expect(
        preview.damage, lessThan(CombatSystem.attackDamage(s, drone, target)));
    expect(healthOf(hit.state, target), target.currentHealth - preview.damage);
    expect(CombatSystem.attackDamage(uncovered, drone, target),
        CombatSystem.attackDamage(s, drone, target));
    expect(
        LaserDefenceRules.factorAgainstDrone(
            covered, unit(UnitType.fighter, 0, 0, 'a'), target),
        1.0);
    expect((LaserDefenceRules.cruiseFactor, LaserDefenceRules.ballisticFactor),
        (0.80, 0.90));
  });

  test('laser defence requires its research and can be built and saved', () {
    final type = BuildingType.laserDefence;
    final city =
        Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'a');
    var s = world(buildings: [city]);
    var stores = s.getPlayerResources('a');
    for (final resource in ResourceType.values) {
      stores = stores.add(resource, 5000);
    }
    s = s.updatePlayerResources('a', stores);
    expect(ResearchRules.canBuild(s, 'a', type), isFalse);
    s = s.copyWith(research: {
      'a': const PlayerResearch(completed: {'laser_defence'})
    });
    final built = BuildRules.buildAt(s, 'a', type, pos(1, 0));
    expect(built.ok, isTrue, reason: built.error?.name);
    final back = GameState.fromJson(built.state.toJson());
    final laser = back.buildings.singleWhere((b) => b.type == type);
    expect(laser.ownerID, 'a');
    expect(laser.position, pos(1, 0));
  });
}
