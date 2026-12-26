import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('the buildings by tile are those of a fresh look while buildings come and go', () {
    final random = Random(1);
    Building make() =>
        Building.create(BuildingType.farm, Position(x: random.nextInt(12), y: random.nextInt(12)), ownerID: 'p');
    var list = [for (var i = 0; i < 120; i++) make()];
    final empty = GameState.empty();
    for (var step = 0; step < 1500; step++) {
      list = [...list];
      switch (random.nextInt(5)) {
        case 0 || 1 when list.length > 1:
          list.removeAt(random.nextInt(list.length));
        case 2:
          list.add(make());
        case 3:
          final i = random.nextInt(list.length);
          list[i] = list[i].upgrade();
        default:
      }
      final state = empty.copyWith(buildings: list);
      for (var x = 0; x < 12; x++) {
        for (var y = 0; y < 12; y++) {
          final p = Position(x: x, y: y);
          expect(identical(CombatRules.buildingAt(state, p), list.where((b) => b.position == p).firstOrNull), isTrue,
              reason: 'step $step, tile $x/$y');
        }
      }
    }
  });

  test('older, current and what-if lists asked in turns are answered as by a fresh look', () {
    final random = Random(2);
    Position tile() => Position(x: random.nextInt(8), y: random.nextInt(8));
    Building make() => Building.create(BuildingType.farm, tile(), ownerID: 'p');
    final empty = GameState.empty();
    final lists = [
      [for (var i = 0; i < 60; i++) make()]
    ];
    for (var step = 0; step < 1500; step++) {
      // A new list from one of the last few: one taken out, one upgraded, one added, or the last one put elsewhere
      // (as the next what-if wall is).
      final list = [...lists[random.nextInt(lists.length)]];
      switch (random.nextInt(4)) {
        case 0 when list.length > 1:
          list.removeAt(random.nextInt(list.length));
        case 1:
          final i = random.nextInt(list.length);
          list[i] = list[i].upgrade();
        case 2:
          list.add(make());
        default:
          list[list.length - 1] = make();
      }
      lists.add(list);
      if (lists.length > 4) lists.removeAt(0);
      for (var ask = 0; ask < 3; ask++) {
        final asked = lists[random.nextInt(lists.length)];
        final state = empty.copyWith(buildings: asked);
        for (var x = 0; x < 8; x++) {
          for (var y = 0; y < 8; y++) {
            final p = Position(x: x, y: y);
            expect(identical(CombatRules.buildingAt(state, p), asked.where((b) => b.position == p).firstOrNull), isTrue,
                reason: 'step $step, tile $x/$y');
          }
        }
      }
    }
  });
}
