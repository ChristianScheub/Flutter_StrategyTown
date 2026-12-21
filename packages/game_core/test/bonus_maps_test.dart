import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The bonus-map test of the arsenal concept (6.3, rule 3 of the technologies; section 17): `Technology.attackBonus`, `defenceBonus`
/// and `healthBonus` are maps keyed by unit type, so a new type gets no bonus unless it joins the map of the unit it extends. This
/// compares every map with the table below, which is the table of 6.3: the model units, and the technologies and maps in which the new
/// type follows them. A new armed unit adds its rows here in the pull request that adds the type.

/// What a new type follows: the units whose entries it copies, and for each technology the maps (a: attack, d: defence, h: health)
/// in which it joins.
final follows = <UnitType, ({List<UnitType> models, Map<String, String> maps})>{
  for (final type in [UnitType.legionary, UnitType.partisan])
    type: (
      models: [UnitType.soldierTroop, UnitType.mercenary],
      maps: {'protective_equipment': 'd', 'bronze_weapons': 'a', 'ironworking': 'd', 'drill': 'ah', 'steel_armour': 'd', 'rifled_weapons': 'ad', 'robotics': 'h'},
    ),
  UnitType.warElephant: (
    models: [UnitType.knight],
    maps: {'ironworking': 'd', 'cavalry_charge': 'ah', 'cavalry_doctrine': 'ad', 'robotics': 'h'},
  ),
  UnitType.catapult: (
    models: [UnitType.cannon],
    maps: {'siege_crews': 'a', 'heavy_ordnance': 'ah', 'robotics': 'h'},
  ),
  UnitType.pikeman: (
    models: [UnitType.soldierTroop, UnitType.mercenary],
    maps: {'protective_equipment': 'd', 'bronze_weapons': 'a', 'ironworking': 'd', 'drill': 'ah', 'steel_armour': 'd', 'rifled_weapons': 'ad', 'robotics': 'h'},
  ),
  UnitType.specialForces: (
    models: [UnitType.soldierTroop, UnitType.mercenary],
    maps: {'protective_equipment': 'd', 'bronze_weapons': 'a', 'ironworking': 'd', 'drill': 'ah', 'steel_armour': 'd', 'rifled_weapons': 'ad', 'robotics': 'h'},
  ),
  UnitType.machineGunTeam: (
    models: [UnitType.musketeer],
    maps: {'sharpshooters': 'ad', 'drill': 'ah', 'rifled_weapons': 'ad', 'robotics': 'h'},
  ),
  UnitType.antiTankGun: (
    models: [UnitType.musketeer],
    maps: {'sharpshooters': 'ad', 'drill': 'ah', 'rifled_weapons': 'ad', 'robotics': 'h'},
  ),
  UnitType.samLauncher: (
    models: [UnitType.mobileFlak],
    maps: {'sharpshooters': 'ad', 'drill': 'ah', 'rifled_weapons': 'ad', 'robotics': 'h'},
  ),
  UnitType.mainBattleTank: (
    models: [UnitType.tank],
    maps: {'armoured_warfare': 'adh', 'robotics': 'h'},
  ),
  UnitType.mobileFlak: (
    models: [UnitType.musketeer],
    maps: {'sharpshooters': 'ad', 'drill': 'ah', 'rifled_weapons': 'ad', 'robotics': 'h'},
  ),
  UnitType.tankDestroyer: (
    models: [UnitType.tank],
    maps: {'armoured_warfare': 'adh', 'robotics': 'h'},
  ),
  // Stage 12 (6.3 rule 3): the heavy tank, the light tank and the mechanised infantry follow the tank, each joining every map in which the
  // tank appears (the three maps of `armoured_warfare` and `robotics`); the rocket launcher and the self-propelled gun follow the cannon
  // (`siege_crews`, `heavy_ordnance`, `robotics`); the marines follow the soldier troop and the mercenary like the pikeman.
  UnitType.heavyTank: (
    models: [UnitType.tank],
    maps: {'armoured_warfare': 'adh', 'robotics': 'h'},
  ),
  UnitType.lightTank: (
    models: [UnitType.tank],
    maps: {'armoured_warfare': 'adh', 'robotics': 'h'},
  ),
  UnitType.mechanizedInfantry: (
    models: [UnitType.tank],
    maps: {'armoured_warfare': 'adh', 'robotics': 'h'},
  ),
  UnitType.armouredCar: (
    models: [UnitType.tank],
    maps: {'armoured_warfare': 'adh', 'robotics': 'h'},
  ),
  UnitType.rocketLauncher: (
    models: [UnitType.cannon],
    maps: {'siege_crews': 'a', 'heavy_ordnance': 'ah', 'robotics': 'h'},
  ),
  UnitType.selfPropelledGun: (
    models: [UnitType.cannon],
    maps: {'siege_crews': 'a', 'heavy_ordnance': 'ah', 'robotics': 'h'},
  ),
  UnitType.howitzer: (
    models: [UnitType.cannon],
    maps: {'siege_crews': 'a', 'heavy_ordnance': 'ah', 'robotics': 'h'},
  ),
  UnitType.gasArtillery: (
    models: [UnitType.cannon],
    maps: {'siege_crews': 'a', 'heavy_ordnance': 'ah', 'robotics': 'h'},
  ),
  UnitType.marines: (
    models: [UnitType.soldierTroop, UnitType.mercenary],
    maps: {'protective_equipment': 'd', 'bronze_weapons': 'a', 'ironworking': 'd', 'drill': 'ah', 'steel_armour': 'd', 'rifled_weapons': 'ad', 'robotics': 'h'},
  ),
  UnitType.motorizedInfantry: (
    models: [UnitType.soldierTroop, UnitType.mercenary],
    maps: {'protective_equipment': 'd', 'bronze_weapons': 'a', 'ironworking': 'd', 'drill': 'ah', 'steel_armour': 'd', 'rifled_weapons': 'ad', 'robotics': 'h'},
  ),
};

Map<UnitType, double> mapOf(Technology t, String which) => switch (which) {
      'a' => t.attackBonus,
      'd' => t.defenceBonus,
      _ => t.healthBonus,
    };

void main() {
  group('the bonus maps follow the table of 6.3', () {
    test('a new type is in exactly the maps of the table, with the value of the unit it extends', () {
      follows.forEach((type, spec) {
        for (final t in TechTree.standard.technologies) {
          for (final which in ['a', 'd', 'h']) {
            final map = mapOf(t, which);
            // Modernisation bonuses name particular weapons, not every descendant.
            final modern = switch (t.id) {
              'smart_munitions' => const {UnitType.machineGunTeam, UnitType.antiTankGun, UnitType.tankDestroyer,
                  UnitType.howitzer, UnitType.selfPropelledGun, UnitType.rocketLauncher},
              'reactive_armour' => const {UnitType.armouredCar, UnitType.lightTank, UnitType.heavyTank, UnitType.mainBattleTank, UnitType.mechanizedInfantry},
              'combined_arms' => const {UnitType.lightTank, UnitType.heavyTank, UnitType.mainBattleTank, UnitType.mechanizedInfantry, UnitType.motorizedInfantry},
              _ => null,
            };
            if (modern != null) {
              final armour = t.id == 'reactive_armour';
              final applies = modern.contains(type) && which == (armour ? 'd' : 'a');
              expect(map[type], applies ? (armour ? 0.15 : 0.10) : null, reason: '${t.id} $type $which');
              continue;
            }
            final joins = (spec.maps[t.id] ?? '').contains(which);
            expect(map.containsKey(type), joins, reason: '${t.id} ${which == 'a' ? 'attackBonus' : which == 'd' ? 'defenceBonus' : 'healthBonus'}: ${type.name}');
            if (joins) {
              final modelValues = [for (final m in spec.models) if (map.containsKey(m)) map[m]!];
              expect(modelValues, isNotEmpty, reason: '${t.id}: ${type.name} follows a unit that is in the map');
              expect(map[type], modelValues.first, reason: '${t.id}: ${type.name}');
              expect(modelValues.toSet(), hasLength(1), reason: '${t.id}: the models have one value');
            }
          }
        }
      });
    });

    test('every type that a bonus map names is a unit type that fights', () {
      for (final t in TechTree.standard.technologies) {
        for (final which in ['a', 'd', 'h']) {
          for (final type in mapOf(t, which).keys) {
            expect(UnitFactory.isCombatUnit(type), isTrue, reason: '${t.id}: ${type.name}');
          }
        }
      }
    });

    test('the new armed land types of the stage are all in the table above (the unit table says which types are new)', () {
      final added = UnitType.values.skip(31).where((t) => UnitSpecs.of(t).domain == UnitDomain.land && UnitSpecs.of(t).attack > 0);
      expect(follows.keys.toSet(), added.toSet());
    });
  });
}
