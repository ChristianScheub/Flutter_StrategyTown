import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('lists every unit but the tower, each in exactly one group', () {
    expect(UnitCatalog.units, hasLength(UnitType.values.length - 1));
    expect(UnitCatalog.units, isNot(contains(UnitType.virtualTower)));
    final grouped = [for (final g in UnitGroup.values) ...UnitCatalog.inGroup(g)];
    expect(grouped, unorderedEquals(UnitCatalog.units));
  });

  test('no group is empty and a group goes by era', () {
    for (final group in UnitGroup.values) {
      final eras = [for (final t in UnitCatalog.inGroup(group)) UnitCatalog.eraOf(t)];
      expect(eras, isNotEmpty, reason: group.name);
      expect(eras, [...eras]..sort(), reason: group.name);
    }
  });

  test('puts units where a player looks for them', () {
    expect(UnitCatalog.groupOf(UnitType.settler), UnitGroup.civilian);
    expect(UnitCatalog.groupOf(UnitType.commander), UnitGroup.infantry);
    expect(UnitCatalog.groupOf(UnitType.archer), UnitGroup.ranged);
    expect(UnitCatalog.groupOf(UnitType.knight), UnitGroup.cavalry);
  });

  test('a unit that needs a technology has its era', () {
    final locked = UnitCatalog.units.where((t) => UnitCatalog.unlockerOf(t) != null);
    expect(locked, isNotEmpty);
    for (final type in locked) {
      expect(UnitCatalog.unlockerOf(type)!.unlocksUnits, contains(type));
      expect(UnitCatalog.eraOf(type), UnitCatalog.unlockerOf(type)!.era);
    }
  });
}
