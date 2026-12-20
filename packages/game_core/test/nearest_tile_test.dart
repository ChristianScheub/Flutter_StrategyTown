import 'package:game_core/game_core.dart';
import 'package:game_core/src/rules/nearest_tile.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

void main() {
  test('the nearest tile that passes the test, never the place itself', () {
    expect(NearestTile.find(pos(0, 0), (x, y) => true), pos(0, -1));
    expect(NearestTile.find(pos(5, 5), (x, y) => x == 5 && y == 5), isNull);
  });

  test('ring by ring: the rows above first, the left tile before the right one', () {
    final seen = <Position>[];
    NearestTile.find(pos(0, 0), (x, y) {
      seen.add(pos(x, y));
      return seen.length == 12;
    });
    expect(seen.take(4), [pos(0, -1), pos(-1, 0), pos(1, 0), pos(0, 1)]); // distance 1
    expect(seen.skip(4).take(8), [pos(0, -2), pos(-1, -1), pos(1, -1), pos(-2, 0), pos(2, 0), pos(-1, 1), pos(1, 1), pos(0, 2)]);
  });

  test('nothing beyond the maximum distance', () {
    expect(NearestTile.find(pos(0, 0), (x, y) => x == 3 && y == 0, maxDistance: 2), isNull);
    expect(NearestTile.find(pos(0, 0), (x, y) => x == 3 && y == 0, maxDistance: 3), pos(3, 0));
  });

  test('a nearer tile wins over a farther one, whatever the direction', () {
    final blocked = {pos(0, -1), pos(-1, 0), pos(1, 0), pos(0, 1)};
    expect(NearestTile.find(pos(0, 0), (x, y) => !blocked.contains(pos(x, y))), pos(0, -2));
  });
}
