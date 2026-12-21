import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  group('UnitSpecs', () {
    test('the table has one row per unit type (pinned through stage 13)', () {
      expect(UnitSpecs.length, UnitType.values.length);
      expect(UnitType.values, hasLength(31 + 6 + 2 + 6 + 7 + 5 + 5 + 6));
    });

    test('the names, in the order of the enum', () {
      expect(UnitType.values.map((t) => UnitSpecs.of(t).name).toList(), [
        'Settler',
        'Farmer',
        'Lumberjack',
        'Miner',
        'Commander',
        'Knight',
        'Soldier Troop',
        'Archer',
        'Rider',
        'Mercenary',
        'Battering Ram',
        'Musketeer',
        'Dragoon',
        'Cannon',
        'Tank',
        'Scout Boat',
        'Fishing Boat',
        'Warship',
        'Cruiser',
        'Minelayer',
        'Minesweeper',
        'Battleship',
        'Flak Cruiser',
        'Scout Plane',
        'Propeller Fighter',
        'Propeller Bomber',
        'Transport Plane',
        'Maritime Patrol Bomber',
        'Paratrooper',
        'Architect',
        'Virtual Tower',
        'Pikeman',
        'Machine-gun Team',
        'Anti-tank Gun',
        'Tank Destroyer',
        'Mobile Flak',
        'Attack Helicopter',
        'Submarine',
        'Destroyer',
        'Stealth Fighter',
        'Stealth Bomber',
        'Special Forces',
        'Nuclear Submarine',
        'AWACS',
        'Mobile Radar',
        'Heavy Tank',
        'Rocket Launcher',
        'Light Tank',
        'Mechanised Infantry',
        'Self-propelled Gun',
        'Marines',
        'Aircraft Carrier',
        'Legionary',
        'War Elephant',
        'Catapult',
        'Galley',
        'Partisan',
        'Motorised Infantry',
        'Armoured Car',
        'Howitzer',
        'Gas Artillery',
        'Airship',
        'Jet Fighter',
        'Jet Bomber',
        'Heavy Bomber',
        'Strike Fighter',
        'ASW Helicopter',
        'Transport Helicopter',
      ]);
    });

    test(
        'the enum order of the types is the order of the table (the first row, the last of today and the last)',
        () {
      expect(UnitSpecs.of(UnitType.settler).name, 'Settler');
      expect(UnitSpecs.of(UnitType.virtualTower).name, 'Virtual Tower');
      expect(UnitType.virtualTower.index, 30,
          reason:
              'the 31 types of today come first, the new ones are appended');
      // Stage 13 appends its six aircraft after the historic ladder.
      expect(UnitSpecs.of(UnitType.values.last).name, 'Transport Helicopter');
      expect(UnitType.values.last, UnitType.transportHelicopter);
    });
  });
}
