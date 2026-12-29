import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/testing/carrier_hangar.dart' show pos, unit, world;

void main() {
  test('a carrier repairs less than an airfield and trains nothing', () {
    final ship = unit(UnitType.carrier, 'ship', 0, 0);
    final fighter = unit(UnitType.fighter, 'plane', 0, 0);
    final wounded = fighter.copyWith(combatCapability: fighter.combatCapability!.copyWith(currentHealth: 60));
    final field = Building.create(BuildingType.airfield, pos(0, 0), ownerID: 'a');
    final atSea = world(units: [ship, wounded]).copyWith(research: {
      'a': const PlayerResearch(completed: {'flight', 'fighters'}),
    });
    final onLand = atSea.copyWith(buildings: [...atSea.buildings, field]);
    int health(GameState s) => GameState.unitById(AirRules.endOfRound(s).units, wounded.id)!.currentHealth;
    expect(health(atSea), 60 + (fighter.maxHealth * AirRules.carrierRepair).round());
    expect(TrainingRules.trainUnit(atSea, 'a', ship.id, UnitType.fighter).ok, isFalse);
    expect(TrainingRules.trainUnit(onLand, 'a', field.id, UnitType.fighter).ok, isTrue);
    final onField = (60 + (fighter.maxHealth * AirRules.airfieldRepair).round()).clamp(0, fighter.maxHealth);
    expect(health(onLand), onField);
    // Without the carrier there is no base: nothing is repaired (the loss of a base is `AirLosses`).
    final sunk = atSea.copyWith(units: [wounded]);
    expect(health(sunk), 60);
    expect(health(onLand.copyWith(units: [wounded])), onField);
  });
}
