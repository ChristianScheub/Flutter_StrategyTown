import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'stealth_rules_test.dart' show make, me, pos, world;

void main() {
  test('drones use the usual trainer, research, save and upkeep paths', () {
    for (final (type, crewed, trainer, tech, role) in [
      (UnitType.reconDrone, UnitType.scoutPlane, BuildingType.airfield, 'drone_warfare', CombatRole.none),
      (UnitType.combatDrone, UnitType.attackHelicopter, BuildingType.airfield, 'drone_warfare', CombatRole.drone),
      (UnitType.seaDrone, UnitType.warship, BuildingType.harbour, 'autonomous_vessels', CombatRole.warship),
      (UnitType.unmannedSubmarine, UnitType.submarine, BuildingType.harbour, 'autonomous_vessels', CombatRole.submarine),
      (UnitType.droneSwarm, UnitType.bomber, BuildingType.airfield, 'drone_swarms', CombatRole.drone),
    ]) {
      final unit = make(type, 0, 0, me);
      final trainerBuilding = Building.create(trainer, pos(0, 0), ownerID: me) as UnitTrainer;
      expect(trainerBuilding.canTrainUnit(type), isTrue);
      expect(trainerBuilding.getTrainingCost(type)[ResourceType.food], unit.spec.foodCost);
      final state = world(units: [unit]);
      expect(ResearchRules.canTrain(state, me, type), isFalse);
      expect(ResearchRules.canTrain(world(done: {me: {tech}}), me, type), isTrue);
      expect(unit.spec.role, role);
      expect(unit.isCombatUnit, role != CombatRole.none);
      expect(UpkeepRules.upkeepOf(state, me), 1);
      expect(UpkeepRules.upkeepOf(state, me), lessThan(UpkeepRules.upkeepOf(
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
}
