import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

void main() {
  group('TileMap', () {
    test('changed tiles keep their order and the latest tile, saved and loaded', () {
      final changes = [
        Tile(position: pos(3, 4), type: TileType.grass),
        Tile(position: pos(-7, 2), type: TileType.mountain),
        Tile(position: pos(3, 4), type: TileType.water),
        Tile(position: pos(2000, -5), type: TileType.forest),
        Tile(position: pos(0, 0), type: TileType.grass, hasBuilding: true),
        Tile(position: pos(-7, 2), type: TileType.grass),
      ];
      var map = TileMap(seed: 5);
      final expected = <String, Tile>{};
      final maps = <TileMap>[];
      for (final t in changes) {
        map = map.withTile(t);
        expected['${t.position.x},${t.position.y}'] = t;
        maps.add(map);
        expect(map.getTile(t.position), t);
      }
      expect(jsonEncode(map.toJson()['overrides']),
          jsonEncode({for (final e in expected.entries) e.key: e.value.toJson()}));
      expect(map.changedTiles.toList(), expected.values.toList());

      // An earlier copy still holds its own tiles, also after a later one was read.
      expect(maps[2].changedTiles.length, 2);
      expect(maps[2].getTile(pos(3, 4)).type, TileType.water);
      expect(maps[1].getTile(pos(3, 4)).type, TileType.grass);
      expect(maps[0].getTile(pos(-7, 2)), TileMap(seed: 5).getTile(pos(-7, 2)));

      // A loaded map continues the same way.
      final loaded = TileMap.fromJson(jsonDecode(jsonEncode(map.toJson())) as Map<String, dynamic>);
      expect(loaded, map);
      final next = loaded.withTile(Tile(position: pos(9, 9), type: TileType.water));
      expect(next.changedTiles.length, map.changedTiles.length + 1);
      expect(next.getTile(pos(9, 9)).type, TileType.water);
      expect(next.getTile(pos(3, 4)).type, TileType.water);
    });

    test('a change of one copy is not seen by a copy without it', () {
      final base = TileMap(seed: 9);
      final before = base.getTile(pos(1, 1));
      final changed = base.withTile(Tile(position: pos(1, 1), type: TileType.mountain, hasBuilding: true));
      expect(changed.getTile(pos(1, 1)).hasBuilding, isTrue);
      expect(base.getTile(pos(1, 1)), before);
      final other = base.withTile(Tile(position: pos(2, 2), type: TileType.grass));
      expect(other.getTile(pos(1, 1)), before);
      expect(other.getTile(pos(-1000, 1000)), base.getTile(pos(-1000, 1000)));
    });
  });
}
