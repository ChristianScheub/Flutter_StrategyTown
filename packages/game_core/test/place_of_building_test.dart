import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/rules/rule_helpers.dart';
import 'package:test/test.dart';

void main() {
  test('the place of a building is that of a plain search, while the list changes', () {
    final random = Random(1);
    Building make(int n) => Building.create(BuildingType.farm, Position(x: n, y: 0), ownerID: 'p');
    var list = [for (var i = 0; i < 300; i++) make(i)];
    final gone = <String>[];
    var made = list.length;
    for (var step = 0; step < 4000; step++) {
      list = [...list];
      switch (random.nextInt(8)) {
        case 0 when list.length > 1:
          gone.add(list.removeAt(random.nextInt(list.length)).id);
        case 1:
          list.add(make(made++));
        case 2:
          final i = random.nextInt(list.length);
          list[i] = list[i].upgrade();
        case 3 when step % 500 == 3:
          list = [for (var i = 0; i < random.nextInt(40) + 1; i++) make(made++)];
        default:
      }
      final id = gone.isNotEmpty && random.nextInt(10) == 0
          ? gone[random.nextInt(gone.length)]
          : list[random.nextInt(list.length)].id;
      expect(RuleLookup.placeOfBuilding(list, id), list.indexWhere((b) => b.id == id), reason: 'step $step');
    }
  });
}
