import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  group('UnitSpecs', () {
    test('the table has one row per unit type (pinned: the 31 of today, the 6 that stage 1 adds the 2 of stage 2 and the 6 of stage 5 plus 7 of stage 12 and 5 of stage 10)', () {
      expect(UnitSpecs.length, UnitType.values.length);
      expect(UnitType.values, hasLength(31 + 6 + 2 + 6 + 7 + 5 + 5 + 3));
    });

    test('the names, in the order of the enum', () {
      expect(UnitType.values.map((t) => UnitSpecs.of(t).name).toList(), [
        'Settler', 'Farmer', 'Lumberjack', 'Miner', 'Commander', 'Knight', 'Soldier Troop', 'Archer', 'Rider',
        'Mercenary', 'Battering Ram', 'Musketeer', 'Dragoon', 'Cannon', 'Tank', 'Scout Boat', 'Fishing Boat',
        'Warship', 'Cruiser', 'Minelayer', 'Minesweeper', 'Battleship', 'Flak Cruiser', 'Scout Plane', 'Propeller Fighter',
        'Propeller Bomber', 'Transport Plane', 'Maritime Patrol Bomber', 'Paratrooper', 'Architect', 'Virtual Tower',
        'Pikeman', 'Machine-gun Team', 'Anti-tank Gun', 'Tank Destroyer', 'Mobile Flak', 'Attack Helicopter', 'Submarine', 'Destroyer',
        'Stealth Fighter', 'Stealth Bomber', 'Special Forces', 'Nuclear Submarine', 'AWACS', 'Mobile Radar',
        'Heavy Tank', 'Rocket Launcher', 'Light Tank', 'Mechanised Infantry', 'Self-propelled Gun', 'Marines', 'Aircraft Carrier',
        'Legionary', 'War Elephant', 'Catapult', 'Galley', 'Partisan',
        'Motorised Infantry', 'Armoured Car', 'Howitzer', 'Gas Artillery', 'Airship',
        'V2 Rocket', 'Cruise Missile', 'Ballistic Missile',
      ]);
    });

    test('the enum order of the types is the order of the table (the first row, the last of today and the last)', () {
      expect(UnitSpecs.of(UnitType.settler).name, 'Settler');
      expect(UnitSpecs.of(UnitType.virtualTower).name, 'Virtual Tower');
      expect(UnitType.virtualTower.index, 30, reason: 'the 31 types of today come first, the new ones are appended');
      // Stage 7 appends the three conventional missiles.
      expect(UnitSpecs.of(UnitType.values.last).name, 'Ballistic Missile');
      expect(UnitType.values.last, UnitType.ballisticMissile);
    });
  });
}
