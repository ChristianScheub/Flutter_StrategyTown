import 'package:flutter_city_frontend/ui_scene/terrain/chunk_book.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/chunk_key.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/chunk_mesh.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/solid_ground_baker.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/terrain_height.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// A tile of [type] with all eight neighbours of the same type, or null.
Position? _interior(TileMap map, TileType type) {
  for (var y = -60; y < 60; y++) {
    for (var x = -60; x < 60; x++) {
      var ok = true;
      for (var dy = -3; dy <= 3 && ok; dy++) {
        for (var dx = -3; dx <= 3; dx++) {
          if (map.getTileAt(x + dx, y + dy).type != type) {
            ok = false;
            break;
          }
        }
      }
      if (ok) return Position(x: x, y: y);
    }
  }
  return null;
}

void main() {
  final map = TileMap(seed: 1234);

  test('ChunkKey uses floor division', () {
    expect(ChunkKey.of(0, 0), const ChunkKey(0, 0));
    expect(ChunkKey.of(15, 16), const ChunkKey(0, 1));
    expect(ChunkKey.of(-1, -16), const ChunkKey(-1, -1));
    expect(ChunkKey.of(-17, 31), const ChunkKey(-2, 1));
    expect(ChunkKey.of(3, 4).hashCode, ChunkKey.of(5, 6).hashCode);
  });

  test('TerrainHeight is deterministic', () {
    final a = [for (var i = 0; i < 20; i++) TerrainHeight.at(map, i * 1.37 - 5, i * 0.71 + 2)];
    TerrainHeight.clearCache();
    final b = [for (var i = 0; i < 20; i++) TerrainHeight.at(map, i * 1.37 - 5, i * 0.71 + 2)];
    expect(a, b);
  });

  test('water is below 0 and grass above', () {
    final w = _interior(map, TileType.water);
    final g = _interior(map, TileType.grass);
    expect(w, isNotNull);
    expect(g, isNotNull);
    expect(TerrainHeight.at(map, w!.x.toDouble(), w.y.toDouble()), lessThan(0));
    expect(TerrainHeight.isWater(map, w.x.toDouble(), w.y.toDouble()), isTrue);
    expect(TerrainHeight.at(map, g!.x.toDouble(), g.y.toDouble()), greaterThan(0));
  });

  ChunkMeshJob build(ChunkKey k) {
    final job = ChunkMeshJob(map, k);
    while (!job.isDone) {
      job.step(5000);
    }
    return job;
  }

  test('neighbour chunk meshes share their edge vertices exactly', () {
    final a = build(const ChunkKey(0, 0));
    final b = build(const ChunkKey(1, 0));
    final c = build(const ChunkKey(0, 1));
    for (var j = 0; j < meshSide; j++) {
      final va = (j * meshSide + meshSide - 1) * 3; // right edge of a
      final vb = (j * meshSide) * 3; // left edge of b
      expect(a.positions[va], b.positions[vb]);
      expect(a.positions[va + 1], b.positions[vb + 1]);
      expect(a.positions[va + 2], b.positions[vb + 2]);
      expect(a.normals[va + 1], b.normals[vb + 1]);
    }
    for (var i = 0; i < meshSide; i++) {
      final va = ((meshSide - 1) * meshSide + i) * 3; // bottom edge of a
      final vc = i * 3; // top edge of c
      expect(a.positions[va + 1], c.positions[vc + 1]);
      expect(a.positions[va + 2], c.positions[vc + 2]);
    }
    expect(a.texCoords.first, 0);
    expect(a.texCoords[(meshSide * meshSide - 1) * 2], 1);
    expect(a.indices.length, meshQuads * meshQuads * 6);
  });

  test('mesh normals point up and vertices match TerrainHeight', () {
    final a = build(const ChunkKey(-1, 2));
    for (var v = 0; v < meshSide * meshSide; v += 97) {
      expect(a.normals[v * 3 + 1], greaterThan(0));
      expect(a.positions[v * 3 + 1], closeTo(TerrainHeight.at(map, a.positions[v * 3], a.positions[v * 3 + 2]), 1e-3));
    }
  });

  test('wanted chunks are nearest first and within the radius', () {
    final w = ChunkBook.wanted(0, 0, 40);
    expect(w.first, const ChunkKey(0, 0));
    for (final k in w) {
      expect(ChunkBook.distanceTo(k, 0, 0), lessThanOrEqualTo(40));
    }
    expect(w.length, lessThan(80));
  });

  test('the book frees far chunks and respects the cap', () {
    final book = ChunkBook<int>(maxChunks: 10, keepMargin: 16);
    for (final k in ChunkBook.wanted(0, 0, 40)) {
      book.put(k, 1);
    }
    expect(book.prune(0, 0, 40), isEmpty);
    // Move far away: everything of the old view is dropped.
    final far = book.prune(1000, 1000, 40);
    expect(far, isNotEmpty);
    expect(book.length, 0);
    // The hard cap drops the farthest chunks outside the view first.
    for (var i = 0; i < 20; i++) {
      book.put(ChunkKey(i, 0), i);
    }
    final dropped = book.prune(0, 0, 8);
    expect(book.length, lessThanOrEqualTo(10));
    expect(book.contains(const ChunkKey(0, 0)), isTrue);
    expect(dropped.map((e) => e.key.cx).every((cx) => cx > 0), isTrue);
  });

  test('the solid baker finishes and fills the texture', () {
    final job = const SolidGroundBaker().start(map, const ChunkKey(0, 0), size: 16);
    while (!job.isDone) {
      job.step(4);
    }
    expect(job.rgba.length, 16 * 16 * 4);
    expect(job.normalRgba.length, 16 * 16 * 4);
  });
}
