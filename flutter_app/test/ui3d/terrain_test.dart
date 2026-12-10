import 'dart:ui';

import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_chunk.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_field.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_renderer.dart';
import 'package:flutter_city_frontend/ui3d/render/resource_look.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

void main() {
  group('chunks', () {
    test('chunkOf rounds down, also for negative tiles', () {
      expect(TerrainChunk.chunkOf(0, 0), (0, 0));
      expect(TerrainChunk.chunkOf(15, 16), (0, 1));
      expect(TerrainChunk.chunkOf(-1, -16), (-1, -1));
      expect(TerrainChunk.chunkOf(-17, 31), (-2, 1));
    });

    test('the bounds hold every tile of the chunk and its apron, peaks included', () {
      for (final (cx, cy) in [(0, 0), (-3, 2), (5, -7)]) {
        final b = TerrainChunk.bounds(cx, cy);
        for (var y = cy * 16; y <= cy * 16 + 17; y++) {
          for (var x = cx * 16; x <= cx * 16 + 17; x++) {
            for (final z in [0.0, TerrainField.maxHeight]) {
              final p = IsoProjection.toBase(x.toDouble(), y.toDouble(), z);
              expect(b.contains(p) || p.dx == b.right || p.dy == b.bottom, isTrue, reason: '($x, $y, $z) in $b');
            }
          }
        }
      }
    });

    test('the signature follows tiles and the seen area', () {
      final m = FakeMap();
      final s0 = TerrainChunk.signature(0, 0, m.tileAt, null);
      expect(TerrainChunk.signature(0, 0, m.tileAt, null), s0);
      m.set(4, 4, TileType.water);
      final s1 = TerrainChunk.signature(0, 0, m.tileAt, null);
      expect(s1, isNot(s0));
      // A tile right outside the chunk changes its shore and corners too.
      m.set(-1, 3, TileType.mountain);
      expect(TerrainChunk.signature(0, 0, m.tileAt, null), isNot(s1));
      final s2 = TerrainChunk.signature(0, 0, m.tileAt, null);
      expect(TerrainChunk.signature(0, 0, m.tileAt, (x, y) => x == 2 && y == 2), isNot(s2));
      // Far away changes do not matter.
      m.set(100, 100, TileType.water);
      expect(TerrainChunk.signature(0, 0, m.tileAt, null), s2);
    });

    test('a chunk can be recorded', () {
      final m = FakeMap();
      m.set(3, 3, TileType.forest);
      m.set(4, 3, TileType.mountain);
      m.set(5, 3, TileType.water);
      final pic = TerrainChunk.record(0, 0, m.tileAt, (x, y) => x < 8);
      expect(pic, isNotNull);
      pic.dispose();
    });
  });

  group('heights', () {
    test('water is flat at the water line and its corners are shore', () {
      final m = FakeMap()..set(0, 0, TileType.water);
      final s = m.field.surface(0, 0);
      expect([s.center, s.north, s.east, s.south, s.west], everyElement(0));
      expect(m.field.surface(1, 0).north, 0); // the shared corner
    });

    test('a lone mountain is a peak above its corners', () {
      final m = FakeMap()..set(0, 0, TileType.mountain);
      final s = m.field.surface(0, 0);
      expect(s.center, greaterThan(s.north + 0.2));
      expect(s.highest, lessThanOrEqualTo(TerrainField.maxHeight));
    });

    test('heights do not change between calls and stay in range', () {
      final m = FakeMap();
      for (var i = 0; i < 40; i++) {
        m.set(i, i % 7, TileType.values[i % 4]);
      }
      for (var y = -2; y < 10; y++) {
        for (var x = -2; x < 42; x++) {
          final a = m.field.surface(x, y), b = m.field.surface(x, y);
          expect(a.center, b.center);
          expect(a.highest, inInclusiveRange(0, TerrainField.maxHeight));
        }
      }
    });

    test('heightAt meets the corners and the centre', () {
      final s = const TileSurface(2, 3, 1.0, 0.1, 0.2, 0.3, 0.4);
      expect(s.heightAt(2.5, 3.5), closeTo(1.0, 1e-9));
      expect(s.heightAt(2, 3), closeTo(0.1, 1e-9));
      expect(s.heightAt(3, 3), closeTo(0.2, 1e-9));
      expect(s.heightAt(3, 4), closeTo(0.3, 1e-9));
      expect(s.heightAt(2, 4), closeTo(0.4, 1e-9));
    });
  });

  group('place noise', () {
    test('is stable and spread', () {
      expect(PlaceNoise.hash(3, 4, 5), PlaceNoise.hash(3, 4, 5));
      final values = {for (var i = 0; i < 1000; i++) (PlaceNoise.unit(i, -i, 1) * 10).floor()};
      expect(values.length, 10);
    });
  });

  group('renderer', () {
    test('image resolutions step by the square root of two, up to where pictures take over', () {
      const top = TerrainRenderer.pictureAbove;
      expect(TerrainRenderer.imageScaleFor(1.0), 1.0);
      expect(TerrainRenderer.imageScaleFor(0.9), 1.0);
      expect(TerrainRenderer.imageScaleFor(0.7), closeTo(0.7071, 1e-3));
      expect(TerrainRenderer.imageScaleFor(0.5), closeTo(0.5, 1e-9));
      expect(TerrainRenderer.imageScaleFor(0.001), 1 / 16);
      expect(TerrainRenderer.imageScaleFor(5), top);
      for (var s = 0.07; s <= top; s += 0.01) {
        final r = TerrainRenderer.imageScaleFor(s);
        expect(r, greaterThanOrEqualTo(s - 1e-9));
        expect(r, lessThan(s * 1.42));
      }
    });

    test('visible chunks are sorted back to front and cover the view', () {
      final cam = IsoCamera(centerX: 40, centerY: 10, zoom: 0.5, viewport: const Size(1200, 800));
      final chunks = TerrainRenderer.visibleChunks(cam);
      for (var i = 1; i < chunks.length; i++) {
        expect(chunks[i].$1 + chunks[i].$2, greaterThanOrEqualTo(chunks[i - 1].$1 + chunks[i - 1].$2));
      }
      final tiles = cam.visibleTiles(maxZ: 0, above: 0);
      for (var y = tiles.minY + 1; y < tiles.maxY; y += 5) {
        for (var x = tiles.minX + 1; x < tiles.maxX; x += 5) {
          if (!cam.tileMayShow(x, y, maxZ: 0, above: 0)) continue;
          expect(chunks.contains(TerrainChunk.chunkOf(x, y)), isTrue, reason: 'tile ($x, $y)');
        }
      }
    });
  });

  test('resources show how much is left', () {
    Tile t(ResourceType? type, int amount, [TileType tile = TileType.grass]) =>
        Tile(position: const Position(x: 0, y: 0), type: tile, resourceType: type, resourceAmount: amount);
    expect(ResourceLook.stage(t(ResourceType.stone, 25)), 3);
    expect(ResourceLook.stage(t(ResourceType.stone, 12)), 2);
    expect(ResourceLook.stage(t(ResourceType.stone, 3)), 1);
    expect(ResourceLook.stage(t(null, 0)), 0);
    expect(ResourceLook.stage(t(ResourceType.food, 100, TileType.water)), 3);
    expect(ResourceLook.stage(t(ResourceType.wood, 45, TileType.forest)), 3);

    // A harvest that changes the look draws the chunk anew.
    var amount = 25;
    Tile at(int x, int y) => x == 3 && y == 3 ? t(ResourceType.food, amount) : t(null, 0);
    final full = TerrainChunk.signature(0, 0, at, null);
    amount = 22;
    expect(TerrainChunk.signature(0, 0, at, null), full, reason: 'still looks full');
    amount = 5;
    expect(TerrainChunk.signature(0, 0, at, null), isNot(full));
    for (final stage in [3, 2, 1]) {
      amount = [0, 5, 12, 25][stage];
      final picture = TerrainChunk.record(0, 0, at, null);
      picture.dispose();
    }
  });

  test('wild forest, wood to harvest and cut forest are drawn apart', () {
    Tile forest(ResourceType? type, int amount) =>
        Tile(position: const Position(x: 3, y: 3), type: TileType.forest, resourceType: type, resourceAmount: amount);
    final looks = [forest(null, 0), forest(ResourceType.wood, 40), forest(ResourceType.wood, 0)];
    final signatures = {
      for (final look in looks) TerrainChunk.signature(0, 0, (x, y) => x == 3 && y == 3 ? look : forest(null, 0), null),
    };
    expect(signatures, hasLength(3));
    for (final look in looks) {
      TerrainChunk.record(0, 0, (x, y) => x == 3 && y == 3 ? look : forest(null, 0), null).dispose();
    }
  });
}
