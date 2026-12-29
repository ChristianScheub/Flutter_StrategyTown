import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../tool/counter_matrix.dart' show unitRows;
import '../tool/counter_matrix_passes.dart' show engagement;
import 'package:game_core/testing/rocket_launcher.dart' as battlefield;
import 'package:game_core/testing/stealth_rules.dart' show foe, make, me, pos, world;

void main() {
  test('drones use the usual trainer, research, save and upkeep paths', () {
    for (final (type, crewed, trainer, tech, role) in [
      (
        UnitType.reconDrone,
        UnitType.scoutPlane,
        BuildingType.airfield,
        'drone_warfare',
        CombatRole.none
      ),
      (
        UnitType.combatDrone,
        UnitType.attackHelicopter,
        BuildingType.airfield,
        'drone_warfare',
        CombatRole.drone
      ),
      (
        UnitType.seaDrone,
        UnitType.warship,
        BuildingType.harbour,
        'autonomous_vessels',
        CombatRole.warship
      ),
      (
        UnitType.unmannedSubmarine,
        UnitType.submarine,
        BuildingType.harbour,
        'autonomous_vessels',
        CombatRole.submarine
      ),
      (
        UnitType.droneSwarm,
        UnitType.bomber,
        BuildingType.airfield,
        'drone_swarms',
        CombatRole.drone
      ),
    ]) {
      final unit = make(type, 0, 0, me);
      final trainerBuilding =
          Building.create(trainer, pos(0, 0), ownerID: me) as UnitTrainer;
      expect(trainerBuilding.canTrainUnit(type), isTrue);
      expect(trainerBuilding.getTrainingCost(type)[ResourceType.food],
          unit.spec.foodCost);
      final state = world(units: [unit]);
      expect(ResearchRules.canTrain(state, me, type), isFalse);
      expect(
          ResearchRules.canTrain(
              world(done: {
                me: {tech}
              }),
              me,
              type),
          isTrue);
      expect(unit.spec.role, role);
      expect(unit.isCombatUnit, role != CombatRole.none);
      expect(UpkeepRules.upkeepOf(state, me), 1);
      expect(
          UpkeepRules.upkeepOf(state, me),
          lessThan(UpkeepRules.upkeepOf(
              world(units: [make(crewed, 0, 0, me)]), me)));
      expect(UnitFactory.fromJson(unit.toJson()).toJson(), unit.toJson());
    }
  });

  test('the usual anti-air and naval factors apply to the new units', () {
    double matchup(UnitType attacker, UnitType defender) =>
        CounterTable.matchup(UnitSpecs.of(attacker), UnitSpecs.of(defender));
    for (final drone in [UnitType.combatDrone, UnitType.droneSwarm]) {
      expect(matchup(UnitType.mobileFlak, drone), 2.5);
      expect(matchup(UnitType.fighter, drone), 2.5);
      expect(matchup(drone, UnitType.soldierTroop), 1.3);
      expect(matchup(drone, UnitType.tank), 0.7);
    }
    expect(matchup(UnitType.destroyer, UnitType.unmannedSubmarine), 1.8);
  });

  test('fighters leave at most 40 percent of a cost-equal drone stack', () {
    final rows = unitRows();
    final fighter = rows.singleWhere((r) => r.type == UnitType.fighter);
    for (final drone in [UnitType.combatDrone, UnitType.droneSwarm]) {
      final outcome =
          engagement(fighter, rows.singleWhere((r) => r.type == drone));
      expect(outcome.forceA, greaterThan(outcome.forceB));
      expect(outcome.forceB, lessThanOrEqualTo(0.40));
    }
  });

  test('airfield and research bonuses reveal low-observable drones', () {
    for (final drone in [UnitType.reconDrone, UnitType.combatDrone]) {
      final unit = make(drone, 0, 0, foe);
      for (final (tech, range) in [
        (<String>{}, 4),
        ({'radar', 'aesa_radar'}, 8)
      ]) {
        bool seen(int x) {
          final field =
              Building.create(BuildingType.airfield, pos(x, 0), ownerID: me);
          return !StealthRules.concealedFrom(
            world(units: [unit], buildings: [field], done: {me: tech}),
            {me},
          ).contains(unit.id);
        }

        expect(seen(range), isTrue);
        expect(seen(range + 1), isFalse);
      }
    }
  });

  test(
      'an unmanned submarine clears mines along its route without taking damage',
      () {
    final sub = make(UnitType.unmannedSubmarine, 4, 0, 'a');
    final s = battlefield.world(units: [sub]).copyWith(mines: {
      GameState.mineKey(pos(4, 1)): 'b',
      GameState.mineKey(pos(4, 2)): 'b',
    });
    final moved = MovementRules.moveUnit(s, 'a', sub.id, pos(4, 3));
    expect(moved.ok, isTrue, reason: moved.error?.name);
    final after = GameState.unitById(moved.state.units, sub.id)!;
    expect(after.currentHealth, sub.currentHealth);
    expect(after.position, pos(4, 3));
    expect(moved.state.mines, isEmpty);
  });
}
