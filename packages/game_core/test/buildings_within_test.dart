import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('the buildings within a range are those of a walk over the list, in its order', () {
    final rng = Random(3);
    var n = 0;
    Building wall() => Wall(
        id: 'w${n++}', position: Position(x: rng.nextInt(30) - 5, y: rng.nextInt(30) - 5), ownerID: 'p', level: 1);
    var list = <Building>[for (var i = 0; i < 200; i++) wall()];
    for (var step = 0; step < 600; step++) {
      final what = rng.nextInt(5);
      if (what == 0) list = [...list, wall()];
      if (what == 1) list = [...list]..removeAt(rng.nextInt(list.length));
      if (what == 2) list = [...list]..[rng.nextInt(list.length)] = wall();
      final center = Position(x: rng.nextInt(20), y: rng.nextInt(20));
      final range = rng.nextInt(9);
      expect(CombatRules.buildingPlacesWithin(list, center, range), [
        for (var i = 0; i < list.length; i++)
          if (list[i].position.manhattanDistance(center) <= range) i,
      ]);
    }
  });
}
