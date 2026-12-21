import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'stealth_rules_test.dart' show make, me;

void main() {
  test('the six new types survive a save with their domains and stats', () {
    for (final t in UnitType.values.skip(UnitType.stealthFighter.index).take(6)) {
      final unit = make(t, 3, 0, me);
      expect(UnitFactory.fromJson(unit.toJson()).toJson(), unit.toJson(), reason: t.name);
    }
    expect(UnitSpecs.of(UnitType.stealthFighter).fuel, 14);
    expect(UnitSpecs.of(UnitType.stealthBomber).fuel, 18);
    final radar = make(UnitType.mobileRadar, 0, 0, me);
    expect(radar.defenseValue, 2);
    expect(radar.isCombatUnit, isFalse);
    expect(radar.isNaval, isFalse);
    expect(make(UnitType.awacs, 0, 0, me).isAir, isTrue);
  });

  test('one trainer and one technology per stage 5 unit', () {
    for (final (type, trainer, tech) in [
      (UnitType.stealthFighter, BuildingType.airfield, 'stealth_technology'),
      (UnitType.stealthBomber, BuildingType.airfield, 'stealth_technology'),
      (UnitType.specialForces, BuildingType.barracks, 'special_forces'),
      (UnitType.nuclearSubmarine, BuildingType.harbour, 'nuclear_propulsion'),
      (UnitType.awacs, BuildingType.airfield, 'aesa_radar'),
      (UnitType.mobileRadar, BuildingType.barracks, 'radar'),
    ]) {
      final trainers = <BuildingType>[];
      for (final b in BuildingType.values) {
        final building = Building.create(b, const Position(x: 0, y: 0), ownerID: me);
        if (building is UnitTrainer && (building as UnitTrainer).canTrainUnit(type)) trainers.add(b);
      }
      expect(trainers, [trainer], reason: type.name);
      expect(TechTree.standard.technologies.where((t) => t.unlocksUnits.contains(type)).single.id, tech);
    }
  });
}
