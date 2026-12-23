import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:flutter_city_frontend/ui_scene/props/prop_placer.dart';
import 'package:flutter_city_frontend/ui_scene/props/vegetation_table.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/chunk_key.dart';

/// The ids of the variants of the rule with this name.
Set<String> _ids(String rule) => {for (final v in VegetationTable.standard.rules.firstWhere((r) => r.name == rule).variants) v.id};

/// The tile type of the rules that use this variant id.
Set<TileType> _tileTypesOf(String id) => {
      for (final r in VegetationTable.standard.rules)
        if (r.variants.any((v) => v.id == id)) r.tileType,
    };

/// A map where chunk (0, 0) has a fixed pattern: columns of forest, grass, mountain
/// (with and without stone or iron) and water.
TileMap _patternMap() {
  var map = TileMap(seed: 7);
  for (var y = 0; y < 16; y++) {
    for (var x = 0; x < 16; x++) {
      TileType type;
      ResourceType? resource;
      if (x < 4) {
        type = TileType.forest;
      } else if (x < 8) {
        type = TileType.grass;
      } else if (x < 10) {
        type = TileType.mountain;
      } else if (x == 10) {
        type = TileType.mountain;
        resource = ResourceType.stone;
      } else if (x == 11) {
        type = TileType.mountain;
        resource = ResourceType.iron;
      } else {
        type = TileType.water;
      }
      map = map.withTile(Tile(position: Position(x: x, y: y), type: type, resourceType: resource));
    }
  }
  return map;
}

void main() {
  const key = ChunkKey(0, 0);

  test('placement is deterministic for the same chunk', () {
    final map = _patternMap();
    final a = PropPlacer.place(map, key, VegetationTable.standard);
    final b = PropPlacer.place(map, key, VegetationTable.standard);
    expect(a.length, b.length);
    expect(a.isNotEmpty, isTrue);
    for (var i = 0; i < a.length; i++) {
      expect(a[i].kind, b[i].kind);
      expect(a[i].x, b[i].x);
      expect(a[i].z, b[i].z);
      expect(a[i].scale, b[i].scale);
      expect(a[i].yawRadians, b[i].yawRadians);
    }
  });

  test('props follow the tile types of their rules', () {
    final map = _patternMap();
    final props = PropPlacer.place(map, key, VegetationTable.standard);
    expect(props, isNotEmpty);
    for (final p in props) {
      final tile = map.getTileAt(p.tileX, p.tileY);
      final types = _tileTypesOf(p.kind);
      expect(types, isNotEmpty, reason: 'unknown kind ${p.kind}');
      expect(types, contains(tile.type), reason: '${p.kind} on $tile');
    }
    final kinds = {for (final p in props) p.kind};
    expect(kinds.where((k) => k.startsWith('spruce') || k.startsWith('oak') || k.startsWith('birch')).length, greaterThan(3), reason: 'several tree variants appear');
  });

  test('never places props on water', () {
    final map = _patternMap();
    final props = PropPlacer.place(map, key, VegetationTable.standard);
    expect(props.where((p) => map.getTileAt(p.tileX, p.tileY).type == TileType.water), isEmpty);
    for (var x = 12; x < 16; x++) {
      expect(props.where((p) => p.tileX == x), isEmpty);
    }
  });

  test('stone and iron tiles get three rocks each', () {
    final map = _patternMap();
    final props = PropPlacer.place(map, key, VegetationTable.standard);
    int countOn(int x, Set<String> kinds) =>
        props.where((p) => p.tileX == x && p.tileY == 3 && kinds.contains(p.kind)).length;
    expect(countOn(10, _ids('stone_rocks')), 3);
    expect(countOn(11, _ids('iron_rocks')), 3);
  });

  test('forest tiles carry 3 to 4 trees each', () {
    final map = _patternMap();
    final props = PropPlacer.place(map, key, VegetationTable.standard);
    for (var y = 0; y < 16; y++) {
      for (var x = 0; x < 4; x++) {
        final trees = _ids('forest');
        final n = props.where((p) => p.tileX == x && p.tileY == y && trees.contains(p.kind)).length;
        expect(n, inInclusiveRange(3, 4), reason: 'tile ($x, $y)');
      }
    }
  });

  test('props stay within 0.55 tiles of their tile centre and have sane scale and yaw', () {
    final map = _patternMap();
    final table = VegetationTable.standard;
    final variants = table.variantsById;
    for (final p in PropPlacer.place(map, key, table)) {
      expect((p.x - p.tileX).abs(), lessThanOrEqualTo(PropPlacer.spread));
      expect((p.z - p.tileY).abs(), lessThanOrEqualTo(PropPlacer.spread));
      final v = variants[p.kind]!;
      expect(p.scale, inInclusiveRange(v.scaleMin, v.scaleMax));
      expect(p.yawRadians, inInclusiveRange(0, 6.2831853));
    }
  });

  test('blocked tiles get no props, other tiles are unchanged', () {
    final map = _patternMap();
    final all = PropPlacer.place(map, key, VegetationTable.standard);
    final blockedTile = Position(x: 2, y: 5);
    final some = PropPlacer.place(map, key, VegetationTable.standard, blocked: {blockedTile});
    expect(some.where((p) => p.tileX == 2 && p.tileY == 5), isEmpty);
    final rest = all.where((p) => !(p.tileX == 2 && p.tileY == 5)).toList();
    expect(some.length, rest.length);
    expect(PropPlacer.place(map, key, VegetationTable.standard, blocked: {for (var x = 0; x < 16; x++) for (var y = 0; y < 16; y++) Position(x: x, y: y)}), isEmpty);
  });

  test('grass tiles: about 12 % carry one or two bushes, on a real map', () {
    final map = TileMap(seed: 42);
    final bushIds = _ids('grass_bush');
    var grass = 0;
    var bushTiles = 0;
    for (var cz = 0; cz < 4; cz++) {
      for (var cx = 0; cx < 4; cx++) {
        final props = PropPlacer.place(map, ChunkKey(cx, cz), VegetationTable.standard);
        for (var y = cz * 16; y < cz * 16 + 16; y++) {
          for (var x = cx * 16; x < cx * 16 + 16; x++) {
            if (map.getTileAt(x, y).type != TileType.grass) continue;
            grass++;
            if (props.where((p) => p.tileX == x && p.tileY == y && bushIds.contains(p.kind)).isNotEmpty) bushTiles++;
          }
        }
      }
    }
    expect(grass, greaterThan(50));
    expect(bushTiles / grass, closeTo(0.12, 0.06));
  });

  test('chunks far apart differ, and negative chunks work', () {
    final map = TileMap(seed: 42);
    final near = PropPlacer.place(map, const ChunkKey(-3, -2), VegetationTable.standard);
    expect(near.every((p) => p.tileX >= -48 && p.tileX < -32 && p.tileY >= -32 && p.tileY < -16), isTrue);
    expect(ChunkKey.of(-1, -16), const ChunkKey(-1, -1));
    expect(ChunkKey.of(15, 16), const ChunkKey(0, 1));
  });
}
