import 'dart:typed_data';

import 'package:flutter_city_frontend/ui_scene/terrain/chunk_key.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/ground_bake_job.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/ground_recipe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// Bakes a whole chunk in one go.
GroundBakeJob _bake(RecipeGroundBaker baker, TileMap map, ChunkKey key, {int size = 65}) {
  final job = baker.start(map, key, size: size);
  job.step(size * 2);
  expect(job.isDone, isTrue);
  return job;
}

/// Bytes of one pixel (RGBA) at column [i], row [j] of a square texture.
Uint8List _pixel(Uint8List bytes, int size, int i, int j) {
  final p = (j * size + i) * 4;
  return Uint8List.fromList(bytes.sublist(p, p + 4));
}

double _meanLuma(Uint8List rgba) {
  var sum = 0.0;
  for (var p = 0; p < rgba.length; p += 4) {
    sum += rgba[p] + rgba[p + 1] + rgba[p + 2];
  }
  return sum / (rgba.length ~/ 4);
}

void main() {
  final map = TileMap(seed: 42);
  final baker = RecipeGroundBaker();
  const chunk = ChunkKey(3, -2);

  // Checksums of the baked pixels (rgba, then normal). The colour sums were taken before the baker was sped up (noise lattice
  // cache, local variables): a speed-up must not change the picture. Taken again for the calmer palette and for the rock showing through the snow. The normal sums were taken when the normal map was
  // computed straight from the relief instead of from the colour bake's coarse grid.
  test('the baked pixels do not change', () {
    const expected = {
      '0,0': (10800203, 6623507),
      '3,-2': (11622718, 10124645),
      '-5,4': (9354246, 673652),
      '10,10': (15666268, 2657554),
    };
    final seen = <String, (int, int)>{};
    for (final key in const [ChunkKey(0, 0), ChunkKey(3, -2), ChunkKey(-5, 4), ChunkKey(10, 10)]) {
      final job = _bake(baker, map, key);
      int sum(Uint8List bytes) => bytes.fold(0, (h, b) => (h * 31 + b) & 0xffffff);
      seen['${key.cx},${key.cz}'] = (sum(job.rgba), sum(job.normalRgba));
    }
    expect(seen, expected);
  });

  test('the normal map has a quarter of the pixels of a sharp texture and the size of a small one', () {
    expect(RecipeGroundBaker().start(map, chunk, size: 1024).normalSize, 256);
    expect(RecipeGroundBaker().start(map, chunk, size: 256).normalSize, 128);
    expect(RecipeGroundBaker().start(map, chunk, size: 128).normalSize, 128);
    expect(RecipeGroundBaker().start(map, chunk, size: 65).normalSize, 65);
  });

  test('the same seed and chunk give the same pixels', () {
    final a = _bake(baker, map, chunk);
    final b = _bake(baker, TileMap(seed: 42), chunk);
    expect(a.rgba, equals(b.rgba));
    expect(a.normalRgba, equals(b.normalRgba));
  });

  test('neighbouring chunks agree exactly on their shared border', () {
    // The texture samples corner to corner: pixel 0 is at the chunk's left
    // edge (cx * 16 - 0.5) and the last pixel at its right edge (cx * 16 + 15.5),
    // which is exactly where the next chunk's pixel 0 sits. Colour is a pure
    // function of world position, so the two edge columns (and rows) are equal.
    const size = 65;
    final west = _bake(baker, map, const ChunkKey(3, -2), size: size);
    final east = _bake(baker, map, const ChunkKey(4, -2), size: size);
    final north = _bake(baker, map, const ChunkKey(3, -1), size: size);
    for (var j = 0; j < size; j++) {
      expect(_pixel(west.rgba, size, size - 1, j), _pixel(east.rgba, size, 0, j), reason: 'x border, row $j');
      expect(_pixel(west.normalRgba, size, size - 1, j), _pixel(east.normalRgba, size, 0, j),
          reason: 'x border normal, row $j');
    }
    for (var i = 0; i < size; i++) {
      expect(_pixel(west.rgba, size, i, size - 1), _pixel(north.rgba, size, i, 0), reason: 'z border, column $i');
    }
  });

  test('water tiles are bluish', () {
    // Find a water tile whose four neighbours are water too, so the pixel at its
    // centre is not on the shore.
    int? wx, wy;
    search:
    for (var y = -60; y <= 60; y++) {
      for (var x = -60; x <= 60; x++) {
        bool water(int tx, int ty) => map.getTileAt(tx, ty).type == TileType.water;
        if (water(x, y) && water(x + 1, y) && water(x - 1, y) && water(x, y + 1) && water(x, y - 1)) {
          wx = x;
          wy = y;
          break search;
        }
      }
    }
    expect(wx, isNotNull, reason: 'the test map needs an open water tile');
    final key = ChunkKey.of(wx!, wy!);
    const size = 65; // 4 pixels per tile, so a tile centre is an exact pixel
    final job = _bake(baker, map, key, size: size);
    final i = (wx - (key.cx * 16 - 0.5)) * (size - 1) / 16;
    final j = (wy - (key.cz * 16 - 0.5)) * (size - 1) / 16;
    final px = _pixel(job.rgba, size, i.round(), j.round());
    expect(px[2], greaterThan(px[0]), reason: 'blue beats red on water');
    expect(px[2], greaterThan(px[1]), reason: 'blue beats green on water');
  });

  test('snow is brighter than grass', () {
    const size = 65;
    final grass = _bake(baker, map, chunk, size: size);
    final snowy = RecipeGroundBaker(height: (_, __, ___) => 4.0);
    final snow = _bake(snowy, map, chunk, size: size);
    expect(_meanLuma(snow.rgba), greaterThan(_meanLuma(grass.rgba)));
  });

  test('flat ground has a flat normal map', () {
    // A constant height has no slope anywhere, so every normal points up.
    final flat = RecipeGroundBaker(height: (_, __, ___) => 0.35);
    final job = _bake(flat, map, chunk, size: 33);
    for (var p = 0; p < job.normalRgba.length; p += 4) {
      expect(job.normalRgba.sublist(p, p + 4), [128, 128, 255, 255]);
    }
  });

  test('default size is 512 and both buffers have the right length', () {
    final job = baker.start(map, chunk);
    expect(job.size, 512);
    expect(job.isDone, isFalse);
    job.step(100);
    expect(job.isDone, isFalse);
    job.step(10000);
    expect(job.isDone, isTrue);
    expect(job.rgba.length, 512 * 512 * 4);
    expect(job.normalSize, 128);
    expect(job.normalRgba.length, 128 * 128 * 4);
    expect(job.rgba.every((v) => v >= 0 && v <= 255), isTrue);
  });

  test('small steps give the same result as one big step', () {
    const size = 97;
    final big = _bake(baker, map, chunk, size: size);
    final small = baker.start(map, chunk, size: size);
    var calls = 0;
    while (!small.isDone) {
      small.step(7);
      calls++;
    }
    expect(calls, greaterThan(1), reason: 'the bake must really be split');
    expect(small.rgba, equals(big.rgba));
    expect(small.normalRgba, equals(big.normalRgba));
  });
}
