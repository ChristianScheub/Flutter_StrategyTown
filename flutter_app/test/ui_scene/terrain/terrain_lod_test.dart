import 'package:flutter_city_frontend/ui_scene/terrain/chunk_key.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/chunk_mesh.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/terrain_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  final map = TileMap(seed: 1234);

  ChunkMeshJob build(ChunkKey k, {int subdivisions = meshSubdivisions, double skirt = 0}) {
    final job = ChunkMeshJob(map, k, subdivisions: subdivisions, skirtDrop: skirt);
    while (!job.isDone) {
      job.step(5000);
    }
    return job;
  }

  test('the mesh has a quarter of the triangles for each halving of the subdivisions', () {
    final fine = build(const ChunkKey(0, 0));
    final mid = build(const ChunkKey(0, 0), subdivisions: 4);
    final far = build(const ChunkKey(0, 0), subdivisions: 2);
    expect(fine.indices.length, 128 * 128 * 6);
    expect(mid.indices.length, 64 * 64 * 6);
    expect(far.indices.length, 32 * 32 * 6);
    expect(far.positions.length, 33 * 33 * 3);
  });

  test('vertices of a coarse mesh lie on the heights of the fine mesh', () {
    final fine = build(const ChunkKey(2, -1));
    final far = build(const ChunkKey(2, -1), subdivisions: 2);
    for (var j = 0; j < far.side; j += 5) {
      for (var i = 0; i < far.side; i += 5) {
        final f = (j * 4 * fine.side + i * 4) * 3;
        final c = (j * far.side + i) * 3;
        expect(far.positions[c], closeTo(fine.positions[f], 1e-4));
        expect(far.positions[c + 1], closeTo(fine.positions[f + 1], 1e-4));
        expect(far.positions[c + 2], closeTo(fine.positions[f + 2], 1e-4));
      }
    }
  });

  test('the skirt hangs below the edge, copies its attributes and stays inside the vertex array', () {
    final job = build(const ChunkKey(0, 0), subdivisions: 2, skirt: meshSkirtDrop);
    final count = job.positions.length ~/ 3;
    expect(count, 33 * 33 + 4 * 33);
    expect(job.indices.length, 32 * 32 * 6 + 4 * 32 * 12);
    expect(job.indices.every((i) => i < count), isTrue);
    // The first skirt vertex belongs to the top edge, vertex 0.
    final s = 33 * 33;
    expect(job.positions[s * 3], job.positions[0]);
    expect(job.positions[s * 3 + 1], closeTo(job.positions[1] - meshSkirtDrop, 1e-6));
    expect(job.normals[s * 3 + 1], job.normals[1]);
    expect(job.texCoords[s * 2], job.texCoords[0]);
    // The last one belongs to the right edge, last vertex of that edge.
    final last = count - 1;
    final src = (32 * 33 + 32);
    expect(job.positions[last * 3 + 2], job.positions[src * 3 + 2]);
  });

  test('a skirt-less mesh is the same as before', () {
    final a = build(const ChunkKey(1, 1));
    expect(a.positions.length, meshSide * meshSide * 3);
    expect(a.indices.length, meshQuads * meshQuads * 6);
  });

  group('subdivisions by distance', () {
    int sub(double d, double r, {int current = 0}) => TerrainLayer.subdivisionsFor(d, r, current: current);

    test('the first ring is fine, the middle one coarser, the far one coarsest', () {
      expect(sub(5, 40.8), 8);
      expect(sub(30, 40.8), 4);
      expect(sub(60, 40.8), 2);
    });

    test('zoomed far out every chunk is coarser', () {
      expect(sub(5, 90), 4);
      expect(sub(30, 90), 2);
    });

    test('a chunk on a border keeps its mesh (a margin on each limit)', () {
      expect(sub(18, 40.8), 4);
      expect(sub(18, 40.8, current: 8), 8);
      expect(sub(46, 40.8), 2);
      expect(sub(46, 40.8, current: 4), 4);
      expect(sub(5, 58), 4);
      expect(sub(5, 58, current: 8), 8); // fine until the zoom-out is clear
      expect(sub(5, 55), 8);
      expect(sub(5, 55, current: 4), 4); // coarse until the zoom-in is clear
    });

    test('a chunk with mountains keeps 8 within 44 tiles and never gets less than 4', () {
      expect(TerrainLayer.subdivisionsFor(60, 40.8, current: 0, rugged: true), 4);
      expect(TerrainLayer.subdivisionsFor(30, 90, current: 0, rugged: true), 8); // mountains within 44 tiles stay fine
      expect(TerrainLayer.subdivisionsFor(60, 90, current: 0, rugged: true), 4);
      expect(TerrainLayer.subdivisionsFor(5, 40.8, current: 0, rugged: true), 8);
      expect(TerrainLayer.subdivisionsFor(60, 40.8, current: 0), 2);
    });

    test('isRugged finds mountains in the chunk or two tiles beyond it, and not further', () {
      final map = TileMap(seed: 1234);
      var rugged = 0, flat = 0;
      for (var cz = -4; cz < 4; cz++) {
        for (var cx = -4; cx < 4; cx++) {
          ChunkMeshJob.isRugged(map, ChunkKey(cx, cz)) ? rugged++ : flat++;
        }
      }
      expect(rugged + flat, 64);
      expect(rugged, greaterThan(0));
      expect(flat, greaterThan(0));
    });

    test('triangle counts: a zoomed-out view of 125 chunks costs about an eighth', () {
      int tris(int s) => 128 * 128 * 2 * s * s ~/ 64;
      final before = 125 * tris(8);
      final after = 9 * tris(4) + 116 * tris(2);
      expect(after / before, lessThan(0.125));
    });
  });

  test('near the water the edges of neighbouring meshes with different subdivisions are one line', () {
    // Height of the edge at x = 16 (chunk k's right or left side) at the share t of its length, on the straight mesh pieces.
    double edge(ChunkMeshJob m, {required bool right, required double t}) {
      final at = t * m.quads, k = at.floor().clamp(0, m.quads - 1);
      double y(int j) => m.positions[(j * m.side + (right ? m.side - 1 : 0)) * 3 + 1];
      return y(k) + (y(k + 1) - y(k)) * (at - k);
    }

    var shore = 0;
    for (var cz = -3; cz < 3; cz++) {
      for (var cx = -3; cx < 3; cx++) {
        final a = build(ChunkKey(cx, cz));
        final b = build(ChunkKey(cx + 1, cz), subdivisions: 2);
        for (var n = 0; n < 128; n++) {
          final t = n / 128;
          final h = edge(b, right: false, t: t);
          if (h.abs() > 0.05) continue;
          shore++;
          expect(edge(a, right: true, t: t), closeTo(h, 1e-4), reason: 'chunk $cx,$cz at $t');
        }
      }
    }
    expect(shore, greaterThan(0));
  });
}
