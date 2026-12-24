import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// [TileMap.isOpenWater] reads a byte per tile where it can; it has to say what the tiles themselves say: water with at
/// least [TileMap.openWaterNeighbours] water tiles around it, whatever has been changed in this map or another one.
void main() {
  bool fromTiles(TileMap map, int x, int y) {
    bool water(int dx, int dy) => map.getTileAt(x + dx, y + dy).type == TileType.water;
    if (!water(0, 0)) return false;
    var n = 0;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if ((dx != 0 || dy != 0) && water(dx, dy)) n++;
      }
    }
    return n >= TileMap.openWaterNeighbours;
  }

  final maps = <String, TileMap Function()>{
    'a generated world': () => TileMap.generated(seed: 11),
    'Europe': () => TileMap(seed: 11, scenario: TileMap.europeScenario),
  };
  // Near the centre and across the edge of the arrays of the centre (1024).
  final places = [
    for (var x = -60; x < 60; x += 3)
      for (var y = -60; y < 60; y += 3) (x, y),
    for (var x = 1020; x < 1028; x++)
      for (var y = -1028; y < -1020; y++) (x, y),
  ];

  for (final entry in maps.entries) {
    test('says what the tiles say, before and after changes: ${entry.key}', () {
      var map = entry.value();
      var open = 0;
      void check(TileMap m) {
        for (final (x, y) in places) {
          final expected = fromTiles(m, x, y);
          if (expected) open++;
          expect(m.isOpenWater(x, y), expected, reason: '($x, $y)');
        }
      }

      // Twice: the second time every byte is known.
      check(map);
      check(map);
      expect(open, greaterThan(0));
      final before = map;
      for (var i = 0; i < places.length; i += 5) {
        final (x, y) = places[i];
        final other = map.getTileAt(x, y).type == TileType.water ? TileType.grass : TileType.water;
        map = map.withTile(Tile(position: Position(x: x, y: y), type: other));
      }
      check(map);
      check(before);
      final many = map.withTiles([
        for (var i = 1; i < places.length; i += 7)
          Tile(position: Position(x: places[i].$1, y: places[i].$2), type: TileType.water),
      ]);
      check(many);
      check(map);
    });
  }
}
