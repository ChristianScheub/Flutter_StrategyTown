import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  group('UnitSpecs', () {
    test('the table has one row per unit type (pinned: 31 today)', () {
      expect(UnitSpecs.length, UnitType.values.length);
      expect(UnitType.values, hasLength(31));
    });

    test('the names, in the order of the enum', () {
      expect(UnitType.values.map((t) => UnitSpecs.of(t).name).toList(), [
        'Settler', 'Farmer', 'Lumberjack', 'Miner', 'Commander', 'Knight', 'Soldier Troop', 'Archer', 'Rider',
        'Mercenary', 'Battering Ram', 'Musketeer', 'Dragoon', 'Cannon', 'Tank', 'Scout Boat', 'Fishing Boat',
        'Warship', 'Cruiser', 'Minelayer', 'Minesweeper', 'Battleship', 'Flak Cruiser', 'Scout Plane', 'Propeller Fighter',
        'Propeller Bomber', 'Transport Plane', 'Maritime Patrol Bomber', 'Paratrooper', 'Architect', 'Virtual Tower',
      ]);
    });

    test('the enum order of the types is the order of the table (the first and the last row)', () {
      expect(UnitSpecs.of(UnitType.settler).name, 'Settler');
      expect(UnitSpecs.of(UnitType.values.last).name, 'Virtual Tower');
      expect(UnitType.values.last, UnitType.virtualTower);
    });
  });
}
