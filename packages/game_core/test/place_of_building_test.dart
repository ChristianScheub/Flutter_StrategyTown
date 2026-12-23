import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/rules/rule_helpers.dart';
import 'package:test/test.dart';

void main() {
  test('the place of a building is that of its id, however the list has changed since', () {
    final rng = Random(1);
    var n = 0;
    Building wall() => Wall(id: 'w${n++}', position: Position(x: n, y: 0), ownerID: 'p', level: 1);
    var list = <Building>[for (var i = 0; i < 300; i++) wall()];
    for (var step = 0; step < 4000; step++) {
      final what = rng.nextInt(10);
      if (what == 0) list = [...list, wall()];
      if (what == 1 && list.isNotEmpty) list = [...list]..removeAt(rng.nextInt(list.length));
      if (what == 2) list = [...list]..shuffle(rng);
      final id = 'w${rng.nextInt(n + 5)}';
      expect(RuleLookup.placeOfBuilding(list, id), list.indexWhere((b) => b.id == id), reason: id);
    }
  });
}
