import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  group('UnitSpecs', () {
    test('the table has one row per unit type and includes all merged stages', () {
      expect(UnitSpecs.length, UnitType.values.length);
      expect(UnitType.values, hasLength(82));
      expect(CombatRole.values, hasLength(19));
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
        'Recon Drone', 'Combat Drone', 'Sea Drone', 'Unmanned Submarine', 'Drone Swarm',
        'V2 Rocket', 'Cruise Missile', 'Ballistic Missile',
        'Jet Fighter', 'Jet Bomber', 'Heavy Bomber', 'Strike Fighter', 'ASW Helicopter', 'Transport Helicopter',
        'Spy',
        'Nuclear Warhead', 'ICBM', 'Missile Submarine',
        'Main Battle Tank', 'SAM Launcher',
      ]);
    });

    test('the enum order of the types is the order of the table (the first row, the last of today and the last)', () {
      expect(UnitSpecs.of(UnitType.settler).name, 'Settler');
      expect(UnitSpecs.of(UnitType.virtualTower).name, 'Virtual Tower');
      expect(UnitType.virtualTower.index, 30, reason: 'the 31 types of today come first, the new ones are appended');
      // Stage 14 appends the main battle tank and SAM launcher.
      expect(UnitSpecs.of(UnitType.values.last).name, 'SAM Launcher');
      expect(UnitType.values.last, UnitType.samLauncher);
    });
  });
}
