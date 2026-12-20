import 'dart:math' as math;

import 'package:flutter_city_frontend/ui_scene/overlays/ground_shapes.dart';
import 'package:flutter_city_frontend/ui_scene/overlays/overlay_mesh.dart' show groundHeightFn;
import 'package:flutter_city_frontend/ui_scene/terrain/terrain_height.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

const _c = OverlayColor(1, 0.5, 0.25, 0.6);

double _slope(double x, double z) => 0.5 * x + 0.25 * z;

/// The (x, y, z) of vertex [i] of [part].
List<double> _v(ShapePart part, int i) => [part.positions[i * 3], part.positions[i * 3 + 1], part.positions[i * 3 + 2]];

/// Normal of triangle [t] of [part] (not normalised).
List<double> _normal(ShapePart part, int t) {
  final a = _v(part, part.indices[t * 3]), b = _v(part, part.indices[t * 3 + 1]), c = _v(part, part.indices[t * 3 + 2]);
  final u = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], v = [c[0] - a[0], c[1] - a[1], c[2] - a[2]];
  return [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
}

void main() {
  test('tile: a grid of vertices that follow the height function, facing up', () {
    final out = ShapeBuffer();
    GroundShapes.tile(out, _slope, 3, 4, _c, lift: 0.1, sub: 2);
    final part = out.parts.single;
    expect(part.vertexCount, 9);
    expect(part.triangleCount, 8);
    for (var i = 0; i < part.vertexCount; i++) {
      final p = _v(part, i);
      expect(p[0], inInclusiveRange(2.5, 3.5));
      expect(p[2], inInclusiveRange(3.5, 4.5));
      expect(p[1], closeTo(_slope(p[0], p[2]) + 0.1, 1e-6));
    }
    for (var t = 0; t < part.triangleCount; t++) {
      expect(_normal(part, t)[1], greaterThan(0));
    }
  });

  test('tile: an inset shrinks it, the colour goes in as linear with straight alpha', () {
    final out = ShapeBuffer();
    GroundShapes.tile(out, (x, z) => 0, 0, 0, _c, inset: 0.2, sub: 1);
    final part = out.parts.single;
    final xs = [for (var i = 0; i < 4; i++) _v(part, i)[0]];
    expect(xs.reduce(math.min), closeTo(-0.3, 1e-9));
    expect(xs.reduce(math.max), closeTo(0.3, 1e-9));
    expect(part.colors[0], closeTo(1, 1e-9));
    expect(part.colors[1], closeTo(0.214, 0.002)); // 0.5 in sRGB
    expect(part.colors[3], closeTo(0.6, 1e-9));
  });

  test('subdivide: no piece is longer than the step, the ends stay', () {
    final p = GroundShapes.subdivide([(0, 0), (2, 0), (2, 1)], 0.5);
    expect(p.first, (0.0, 0.0));
    expect(p.last, (2.0, 1.0));
    for (var i = 0; i + 1 < p.length; i++) {
      final d = math.sqrt(math.pow(p[i + 1].$1 - p[i].$1, 2) + math.pow(p[i + 1].$2 - p[i].$2, 2));
      expect(d, lessThanOrEqualTo(0.5 + 1e-9));
    }
    expect(p.length, 7);
  });

  test('ribbon: width, height following the ground, facing up', () {
    final out = ShapeBuffer();
    GroundShapes.ribbon(out, _slope, [(0, 0), (2, 0)], 0.2, _c, lift: 0.05, step: 0.5);
    final part = out.parts.single;
    expect(part.vertexCount, 10); // 5 points, 2 each
    for (var i = 0; i < part.vertexCount; i++) {
      final p = _v(part, i);
      expect(p[2].abs(), closeTo(0.1, 1e-9));
      expect(p[1], closeTo(_slope(p[0], p[2]) + 0.05, 1e-6));
    }
    for (var t = 0; t < part.triangleCount; t++) {
      expect(_normal(part, t)[1], greaterThan(0));
    }
  });

  test('ribbon: also up when it runs the other way and round a corner; a closed one has no end', () {
    final out = ShapeBuffer();
    GroundShapes.ribbon(out, (x, z) => 0, [(2, 2), (0, 2), (0, 0)], 0.2, _c);
    GroundShapes.ribbon(out, (x, z) => 0, [(0, 0), (0, 1), (1, 1), (1, 0)], 0.1, _c, closed: true);
    final part = out.parts.single;
    for (var t = 0; t < part.triangleCount; t++) {
      expect(_normal(part, t)[1], greaterThan(0), reason: 'triangle $t');
    }
  });

  test('dashPieces: dashes of the given length with gaps between', () {
    final pieces = GroundShapes.dashPieces([(0, 0), (3, 0)], 0.5, 0.25);
    expect(pieces.length, 4);
    expect(pieces.first.first, (0.0, 0.0));
    expect(pieces.first.last.$1, closeTo(0.5, 1e-9));
    expect(pieces[1].first.$1, closeTo(0.75, 1e-9));
    // Crosses a corner.
    final bent = GroundShapes.dashPieces([(0, 0), (1, 0), (1, 1)], 0.6, 0.2);
    expect(bent.any((p) => p.length == 3), isTrue);
  });

  test('edges: a dashed edge is shorter than the tile edge, a solid one reaches past it', () {
    final solid = ShapeBuffer(), dashed = ShapeBuffer();
    const seg = [(0.0, 0.0, 1.0, 0.0)];
    GroundShapes.edges(solid, (x, z) => 0, seg, 0.1, _c);
    GroundShapes.edges(dashed, (x, z) => 0, seg, 0.1, _c, dashed: true);
    double span(ShapeBuffer b) {
      final xs = [for (var i = 0; i < b.parts.single.vertexCount; i++) _v(b.parts.single, i)[0]];
      return xs.reduce(math.max) - xs.reduce(math.min);
    }

    expect(span(solid), closeTo(1.1, 1e-9));
    expect(span(dashed), closeTo(0.6, 1e-9));
  });

  test('disc: faces up, centre and rim follow the ground', () {
    final out = ShapeBuffer();
    GroundShapes.disc(out, _slope, 1, 1, 0.3, _c, lift: 0.02, segments: 8);
    final part = out.parts.single;
    expect(part.vertexCount, 9);
    for (var i = 0; i < 9; i++) {
      final p = _v(part, i);
      expect(p[1], closeTo(_slope(p[0], p[2]) + 0.02, 1e-6));
    }
    for (var t = 0; t < part.triangleCount; t++) {
      expect(_normal(part, t)[1], greaterThan(0));
    }
  });

  test('box: every face looks away from the box', () {
    final out = ShapeBuffer();
    GroundShapes.box(out, (x, z) => 1.0, 5, 6, 0.4, 0.8, 0.6, _c);
    final part = out.parts.single;
    expect(part.triangleCount, 10);
    final centre = [5.0, 1.4, 6.0];
    for (var t = 0; t < part.triangleCount; t++) {
      final n = _normal(part, t);
      final a = _v(part, part.indices[t * 3]);
      final out3 = [a[0] - centre[0], a[1] - centre[1], a[2] - centre[2]];
      expect(n[0] * out3[0] + n[1] * out3[1] + n[2] * out3[2], greaterThan(0), reason: 'triangle $t');
    }
    final ys = [for (var i = 0; i < part.vertexCount; i++) _v(part, i)[1]];
    expect(ys.reduce(math.min), closeTo(1.0, 1e-9));
    expect(ys.reduce(math.max), closeTo(1.8, 1e-9));
  });

  test('a buffer starts a new part before the index limit and keeps shapes whole', () {
    final out = ShapeBuffer();
    for (var i = 0; i < 8000; i++) {
      GroundShapes.tile(out, (x, z) => 0, i, 0, _c, sub: 2); // 9 vertices each
    }
    expect(out.parts.length, 2);
    for (final p in out.parts) {
      expect(p.vertexCount, lessThanOrEqualTo(ShapeBuffer.maxPartVertices));
      for (final i in p.indices) {
        expect(i, lessThan(p.vertexCount));
      }
    }
    expect(out.vertexCount, 72000);
  });

  test('groundHeightFn follows TerrainHeight and stays above the water', () {
    final map = TileMap(seed: 99);
    final h = groundHeightFn(map);
    var seenWater = false;
    for (var x = -80.0; x < 80; x += 2.9) {
      for (var z = -80.0; z < 80; z += 3.1) {
        final raw = TerrainHeight.at(map, x, z);
        if (raw < 0) seenWater = true;
        expect(h(x, z), raw < 0 ? 0 : raw);
      }
    }
    expect(seenWater, isTrue);
  });

  test('flag: pole and cloth stand on the ground', () {
    final out = ShapeBuffer();
    GroundShapes.flag(out, (x, z) => 1.0, 2, 2, _c);
    expect(out.parts.single.vertexCount, 40);
    final ys = [for (var i = 0; i < 40; i++) _v(out.parts.single, i)[1]];
    expect(ys.reduce(math.min), closeTo(1.0, 1e-9));
    expect(ys.reduce(math.max), closeTo(1.8, 1e-9));
  });
}
