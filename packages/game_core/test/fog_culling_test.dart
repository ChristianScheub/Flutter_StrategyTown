import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_core/testing/modernisation.dart' show at, field, me, other;

/// The looks at the buildings skip the parts of the map no eye reaches: they must find what asking every building finds.
void main() {
  String ids(Iterable<Building> list) => list.map((b) => '${b.id}@${b.position}').join(',');

  test('the known buildings and the memory equal a look at every building, on spread out maps', () {
    final random = Random(1);
    for (var round = 0; round < 60; round++) {
      Position somewhere() => at(random.nextInt(200) - 100, random.nextInt(200) - 100);
      final buildings = [
        for (var i = 0; i < 150; i++)
          Building.create(BuildingType.farm, somewhere(), ownerID: random.nextInt(10) == 0 ? me : other),
      ];
      final units = [
        for (var i = 0; i < 1 + random.nextInt(4); i++)
          UnitFactory.createUnit(random.nextBool() ? UnitType.knight : UnitType.scoutPlane, somewhere(), ownerID: me),
      ];
      final state = field(units: units, buildings: buildings).copyWith(fogOfWar: true, turn: 3);
      // Twice, the second time with one building more: what is kept of the first look is taken over.
      for (final s in [
        state,
        state.copyWith(buildings: [...buildings, Building.create(BuildingType.farm, somewhere(), ownerID: other)]),
      ]) {
        final vision = Vision.of(s, me, reveal: true);
        final wanted = s.buildings.where((b) => b.ownerID == me || vision.sees(b.position));
        expect(ids(Perception.of(s, me).buildings), ids(wanted), reason: 'round $round');
        final memory = FogRules.endOfRound(s).fogMemory[me]?.buildings.keys.toList() ?? const [];
        expect(memory, [for (final b in wanted) if (b.ownerID != me) b.id], reason: 'round $round');
      }
    }
  });
}
