import 'package:flutter_city_frontend/ui_scene/look/look_preset.dart';
import 'package:flutter_city_frontend/ui_scene/look/water_chunk_job.dart';
import 'package:flutter_city_frontend/ui_scene/look/water_math.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/chunk_key.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/terrain_height.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

double _luma(LookRgb c) => 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;

void main() {
  const look = LookPreset.day;
  final water = WaterMath(look.water);

  group('depth to colour', () {
    test('is monotonic: deeper water is darker and more opaque', () {
      var prevLuma = double.infinity;
      var prevAlpha = -1.0;
      for (var d = 0.0; d <= 2.0; d += 0.02) {
        final l = _luma(water.colorAt(d));
        final a = water.alphaAt(d);
        expect(l, lessThanOrEqualTo(prevLuma + 1e-12), reason: 'depth $d');
        expect(a, greaterThanOrEqualTo(prevAlpha - 1e-12), reason: 'depth $d');
        prevLuma = l;
        prevAlpha = a;
      }
    });

    test('starts at the shallow colour and ends at the deep colour', () {
      expect(water.colorAt(0), look.water.shallow);
      expect(water.colorAt(look.water.deepDepth), look.water.deep);
      expect(water.colorAt(10), look.water.deep);
      expect(water.colorAt(-1), look.water.shallow);
    });
  });

  group('foam', () {
    test('only near the shore', () {
      expect(water.foamAt(0.0), greaterThan(0.5));
      expect(water.foamAt(look.water.foamWidth), 0);
      expect(water.foamAt(look.water.deepDepth), 0);
      expect(water.foamAt(5), 0);
      // Well inside the land there is no foam either.
      expect(water.foamAt(-0.2), 0);
    });

    test('never exceeds its strength and falls off with depth', () {
      var prev = double.infinity;
      for (var d = 0.0; d <= 0.5; d += 0.01) {
        final f = water.foamAt(d);
        expect(f, inInclusiveRange(0, look.water.foamStrength + 1e-12));
        expect(f, lessThanOrEqualTo(prev + 1e-12));
        prev = f;
      }
    });
  });

  group('waves', () {
    test('are deterministic', () {
      expect(water.waveHeight(3.2, -7.5, 12.3, 0.5), water.waveHeight(3.2, -7.5, 12.3, 0.5));
    });

    test('are bounded by the amplitude', () {
      var max = 0.0;
      for (var i = 0; i < 4000; i++) {
        final h = water.waveHeight(i * 0.37 - 50, i * 0.91 + 3, i * 0.05, 1.0);
        max = h.abs() > max ? h.abs() : max;
      }
      expect(max, lessThanOrEqualTo(look.water.waveAmplitude + 1e-12));
      expect(max, greaterThan(look.water.waveAmplitude * 0.5), reason: 'the waves actually move');
    });

    test('move over time', () {
      expect(water.waveHeight(1, 1, 0, 1), isNot(water.waveHeight(1, 1, 1.5, 1)));
    });

    test('die out at the shore and never lift the water over the ground', () {
      expect(water.waveHeight(5, 5, 3, 0), 0);
      for (var i = 0; i < 3000; i++) {
        final depth = (i % 100) * 0.004; // 0 .. 0.4
        final h = water.waveHeight(i * 0.31, i * 0.17 - 9, i * 0.07, depth);
        // The surface never rises above the water level by more than the depth gained.
        expect(h, lessThanOrEqualTo(depth + 1e-9), reason: 'depth $depth');
      }
    });
  });

  group('chunk vertex data', () {
    final map = TileMap(seed: 1234);

    ({ChunkKey key, WaterChunkJob job}) build(ChunkKey key) {
      final job = WaterChunkJob(map, key);
      while (!job.isDone) {
        job.step(700);
      }
      return (key: key, job: job);
    }

    test('depth is the water level minus the ground height', () {
      final r = build(const ChunkKey(0, 0));
      for (final (i, j) in [(0, 0), (10, 5), (waterQuads, waterQuads), (33, 61)]) {
        final x = -0.5 + i / waterSubdivisions;
        final z = -0.5 + j / waterSubdivisions;
        expect(r.job.depthAt(i, j), closeTo(TerrainHeight.waterLevel - TerrainHeight.at(map, x, z), 1e-5));
        final v = j * waterSide + i;
        expect(r.job.positions[v * 3], closeTo(x, 1e-6));
        expect(r.job.positions[v * 3 + 1], TerrainHeight.waterLevel);
        expect(r.job.colors[v * 4], closeTo(r.job.depthAt(i, j), 1e-6));
      }
    });

    test('neighbouring chunks agree on the shared edge', () {
      final a = build(const ChunkKey(0, 0));
      final b = build(const ChunkKey(1, 0));
      for (var j = 0; j < waterSide; j++) {
        expect(a.job.depthAt(waterQuads, j), closeTo(b.job.depthAt(0, j), 1e-6));
      }
    });

    test('is built in slices and the indices stay in range', () {
      final job = WaterChunkJob(map, const ChunkKey(2, -1));
      var steps = 0;
      while (!job.isDone) {
        job.step(300);
        steps++;
      }
      expect(steps, greaterThan(10));
      expect(job.indices.length % 3, 0);
      for (final i in job.indices) {
        expect(i, lessThan(waterSide * waterSide));
      }
    });

    test('a chunk of open land has no water mesh, a chunk with sea has one', () {
      var dry = 0, wet = 0;
      for (var cz = -6; cz <= 6; cz++) {
        for (var cx = -6; cx <= 6; cx++) {
          final job = build(ChunkKey(cx, cz)).job;
          if (job.hasWater) {
            wet++;
            expect(job.indices, isNotEmpty);
          } else {
            dry++;
          }
        }
      }
      expect(wet, greaterThan(0));
      expect(dry, greaterThan(0));
    });
  });

  test('the cells of a water mesh cover the water that may be seen, not the mesh hidden under low land', () {
    final map = TileMap(seed: 7);
    var cells = 0, hidden = 0;
    for (var cz = -3; cz <= 3; cz++) {
      for (var cx = -3; cx <= 3; cx++) {
        final job = WaterChunkJob(map, ChunkKey(cx, cz));
        while (!job.isDone) {
          job.step(10000);
        }
        final found = job.waterCells;
        cells += found.length;
        if (job.hasWater && found.isEmpty) hidden++;
        var seen = false;
        for (final v in job.indices) {
          if (job.colors[v * 4] < 0) continue;
          seen = true;
          final x = job.positions[v * 3], z = job.positions[v * 3 + 2];
          expect(found.any((c) => (c.$1 - x).abs() <= 2 && (c.$2 - z).abs() <= 2), isTrue);
        }
        if (seen) expect(found, isNotEmpty);
      }
    }
    expect(cells, greaterThan(0));
    expect(hidden, greaterThan(0), reason: 'a chunk of low land has a mesh but no water to be seen');
  });
}
