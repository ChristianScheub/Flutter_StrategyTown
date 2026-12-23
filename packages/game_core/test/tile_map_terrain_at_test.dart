import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// [TileMap.terrainAt] is what the far levels of the map display read: the kind of a tile as [TileMap.getTileAt] gives it, without
/// keeping the tile, so that looking at a whole large world costs no memory and changes nothing in the game.
void main() {
  final maps = <String, TileMap Function()>{
    'a generated world': () => TileMap.generated(seed: 11),
    'a classic world': () => TileMap.generated(seed: 11, style: WorldStyle.classic),
    'Europe': () => TileMap(seed: 11, scenario: TileMap.europeScenario),
  };

  for (final entry in maps.entries) {
    test('says what getTileAt says and keeps nothing: ${entry.key}', () {
      final looked = entry.value(), made = entry.value();
      // Near the centre, past the arrays of the centre (1024) and past the key range (16384).
      final places = [
        for (var x = -90; x < 90; x += 7)
          for (var y = -90; y < 90; y += 7) (x, y),
        (1500, -1500), (-3000, 20), (20000, 5), (5, -20000),
      ];
      for (final (x, y) in places) {
        expect(looked.terrainAt(x, y), made.getTileAt(x, y).type, reason: '($x, $y)');
      }
      expect(looked.madeTileCount, 0);
    });
  }

  test('sees the tiles that were made and the changes of the game', () {
    var map = TileMap.generated(seed: 11);
    final tile = map.getTileAt(3, 4);
    expect(map.terrainAt(3, 4), tile.type);
    final other = tile.type == TileType.water ? TileType.grass : TileType.water;
    map = map.withTile(Tile(position: const Position(x: 3, y: 4), type: other));
    expect(map.terrainAt(3, 4), other);
    map = map.withTile(const Tile(position: Position(x: 20000, y: 4), type: TileType.mountain));
    expect(map.terrainAt(20000, 4), TileType.mountain);
  });
}
