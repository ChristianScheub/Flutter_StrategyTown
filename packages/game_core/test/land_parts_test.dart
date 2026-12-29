import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/land_field.dart';
import 'package:game_core/src/agents/rule_based/land_parts.dart';
import 'package:test/test.dart';

void main() {
  test('a unit is cut off only where no way by land leads to the goal, however far', () {
    final map = TileMap.fixed(TileMap.europeScenario, seed: 1);
    final frame = map.frame!;
    final rng = Random(3);
    final parts = LandParts();
    Position land() {
      while (true) {
        final p = Position(
            x: frame.minX + rng.nextInt(frame.maxX - frame.minX), y: frame.minY + rng.nextInt(frame.maxY - frame.minY));
        if (map.isWalkableAt(p.x, p.y)) return p;
      }
    }

    var cut = 0, joined = 0;
    for (var g = 0; g < 40; g++) {
      final goal = land();
      final field = LandField.landDistances(GameState.empty().copyWith(map: map), goal, 400);
      for (var i = 0; i < 40; i++) {
        final from = land();
        if (parts.cutOff(map, const {}, from, goal)) {
          cut++;
          expect(field[LandField.tileKey(from)], isNull, reason: '$from to $goal');
        } else {
          joined++;
        }
      }
    }
    expect(cut, greaterThan(0));
    expect(joined, greaterThan(0));
  });

  test('a generated world, which has no end, is never cut off', () {
    final map = TileMap.generated(seed: 1);
    expect(LandParts().cutOff(map, const {}, Position(x: 0, y: 0), Position(x: 500, y: 500)), isFalse);
  });
}
