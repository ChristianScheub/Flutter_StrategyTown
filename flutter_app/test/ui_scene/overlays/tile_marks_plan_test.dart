import 'package:flutter_city_frontend/ui_scene/overlays/tile_marks_plan.dart';
import 'package:flutter_city_frontend/ui_scene/terrain/terrain_height.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

double _flatGround(double x, double z) => 0;

double _slope(double x, double z) => 0.5 * x + 2 * z + 0.25;

Position _p(int x, int y) => Position(x: x, y: y);

void main() {
  group('snapshot', () {
    test('empty sets and no selection or frame draw nothing', () {
      final snap = TileMarkSnapshot.of(moves: const [], centre: _p(0, 0), viewRadius: 10);
      for (final kind in TileMarkKind.values) {
        expect(TileMarksPlan.meshFor(kind, snap, _flatGround).isEmpty, isTrue, reason: kind.name);
      }
    });

    test('an unchanged set gives an equal snapshot (no rebuild)', () {
      final a = TileMarkSnapshot.of(moves: [_p(1, 1), _p(2, 1)], centre: _p(0, 0), viewRadius: 10, groundKey: 7);
      final b = TileMarkSnapshot.of(moves: [_p(2, 1), _p(1, 1)], centre: _p(0, 0), viewRadius: 10, groundKey: 7);
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    test('a changed set gives a different snapshot (rebuild)', () {
      final a = TileMarkSnapshot.of(moves: [_p(1, 1)], centre: _p(0, 0), viewRadius: 10);
      final b = TileMarkSnapshot.of(moves: [_p(1, 1), _p(1, 2)], centre: _p(0, 0), viewRadius: 10);
      final c = TileMarkSnapshot.of(attacks: [_p(1, 1)], moves: const [], centre: _p(0, 0), viewRadius: 10);
      expect(a == b, isFalse);
      expect(a == c, isFalse, reason: 'the same tile in another kind is another mark');
    });

    test('a changed selection, frame or ground key gives a different snapshot', () {
      final base = TileMarkSnapshot.of(moves: const [], centre: _p(0, 0), viewRadius: 10, groundKey: 1);
      expect(
        base == TileMarkSnapshot.of(moves: const [], selection: _p(1, 0), centre: _p(0, 0), viewRadius: 10, groundKey: 1),
        isFalse,
      );
      expect(
        base ==
            TileMarkSnapshot.of(
                moves: const [], frame: const MarkRect(0, 0, 1, 1), centre: _p(0, 0), viewRadius: 10, groundKey: 1),
        isFalse,
      );
      expect(base == TileMarkSnapshot.of(moves: const [], centre: _p(0, 0), viewRadius: 10, groundKey: 2), isFalse);
    });

    test('marks outside the view radius are left out', () {
      final snap = TileMarkSnapshot.of(
        moves: [_p(2, 2), _p(3, 3), _p(10, 0), _p(-1, 0)],
        centre: _p(0, 0),
        viewRadius: 3,
      );
      // (2, 2) is 2.83 tiles away: in. (3, 3) is 4.24: out. (10, 0) and (-1, 0) by the same rule.
      expect(snap.moves, {_p(2, 2), _p(-1, 0)});
    });

    test('a selection outside the view is dropped, a frame off screen too', () {
      final snap = TileMarkSnapshot.of(
        moves: const [],
        selection: _p(50, 50),
        frame: const MarkRect(40, 40, 45, 45),
        centre: _p(0, 0),
        viewRadius: 10,
      );
      expect(snap.selection, isNull);
      expect(snap.frame, isNull);
      final near = TileMarkSnapshot.of(
        moves: const [],
        frame: const MarkRect(8, -2, 14, 2),
        centre: _p(0, 0),
        viewRadius: 10,
      );
      expect(near.frame, const MarkRect(8, -2, 14, 2), reason: 'the frame touches the view square');
    });
  });

  group('mesh', () {
    test('one tile is four vertices and two triangles, facing up, on the ground', () {
      final mesh = TileMarksPlan.fillTiles([_p(3, 4)], _flatGround);
      expect(mesh.vertexCount, 4);
      expect(mesh.indices.length, 6);
      for (var i = 0; i < mesh.vertexCount; i++) {
        expect(mesh.positions[i * 3 + 1], closeTo(TileMarksPlan.lift, 1e-6));
        expect(mesh.normals[i * 3 + 1], 1);
      }
      // Counter-clockwise seen from above: the first triangle's normal points up.
      // For a triangle (a, c, b) the y component of (c - a) x (b - a) is
      // (c - a).z * (b - a).x - (c - a).x * (b - a).z; it must be positive.
      final v = mesh.positions;
      final a = mesh.indices[0] * 3, c = mesh.indices[1] * 3, b = mesh.indices[2] * 3;
      final normalY = (v[c + 2] - v[a + 2]) * (v[b] - v[a]) - (v[c] - v[a]) * (v[b + 2] - v[a + 2]);
      expect(normalY, greaterThan(0));
    });

    test('vertex heights follow the ground function', () {
      final mesh = TileMarksPlan.fillTiles([_p(0, 0), _p(5, 2)], _slope);
      for (var i = 0; i < mesh.vertexCount; i++) {
        final x = mesh.positions[i * 3];
        final y = mesh.positions[i * 3 + 1];
        final z = mesh.positions[i * 3 + 2];
        expect(y, closeTo(_slope(x, z) + TileMarksPlan.lift, 1e-4));
      }
    });

    test('vertex heights follow TerrainHeight on a real map', () {
      final map = TileMap(seed: 1234);
      final tiles = [for (var x = -3; x <= 3; x++) _p(x, 2)];
      final mesh = TileMarksPlan.fillTiles(tiles, (x, z) => TerrainHeight.at(map, x, z));
      expect(mesh.vertexCount, greaterThan(0));
      for (var i = 0; i < mesh.vertexCount; i++) {
        final x = mesh.positions[i * 3];
        final z = mesh.positions[i * 3 + 2];
        expect(
          mesh.positions[i * 3 + 1],
          closeTo(TerrainHeight.at(map, x, z) + TileMarksPlan.lift, 1e-4),
        );
      }
    });

    test('indices stay inside the vertex list', () {
      final mesh = TileMarksPlan.fillTiles([for (var x = 0; x < 6; x++) _p(x, 0)], _flatGround);
      expect(mesh.indices.every((i) => i >= 0 && i < mesh.vertexCount), isTrue);
    });

    test('the selection ring stays on its tile and is a ring (a hole in the middle)', () {
      final mesh = TileMarksPlan.selectionRing(_p(2, 2), _flatGround);
      expect(mesh.isEmpty, isFalse);
      final v = mesh.positions;
      for (var i = 0; i < mesh.vertexCount; i++) {
        expect(v[i * 3], inInclusiveRange(1.5, 2.5));
        expect(v[i * 3 + 2], inInclusiveRange(1.5, 2.5));
      }
      // No triangle covers the tile centre.
      for (var t = 0; t < mesh.indices.length; t += 3) {
        final xs = [for (var k = 0; k < 3; k++) v[mesh.indices[t + k] * 3]];
        final zs = [for (var k = 0; k < 3; k++) v[mesh.indices[t + k] * 3 + 2]];
        final inside = _triangleContains(xs, zs, 2, 2);
        expect(inside, isFalse, reason: 'triangle $t covers the centre');
      }
    });

    test('the frame outline surrounds the rectangle of tiles', () {
      final mesh = TileMarksPlan.frameOutline(const MarkRect(0, 0, 3, 1), _flatGround);
      expect(mesh.isEmpty, isFalse);
      final v = mesh.positions;
      for (var i = 0; i < mesh.vertexCount; i++) {
        expect(v[i * 3], inInclusiveRange(-0.5, 3.5));
        expect(v[i * 3 + 2], inInclusiveRange(-0.5, 1.5));
      }
    });

    test('a snapshot with a selection gives a selection mesh only', () {
      final snap = TileMarkSnapshot.of(moves: const [], selection: _p(0, 0), centre: _p(0, 0), viewRadius: 5);
      expect(TileMarksPlan.meshFor(TileMarkKind.selection, snap, _flatGround).isEmpty, isFalse);
      expect(TileMarksPlan.meshFor(TileMarkKind.move, snap, _flatGround).isEmpty, isTrue);
      expect(TileMarksPlan.meshFor(TileMarkKind.frame, snap, _flatGround).isEmpty, isTrue);
    });
  });
}

/// Whether the point (px, pz) lies inside the triangle with corners (xs, zs).
bool _triangleContains(List<double> xs, List<double> zs, double px, double pz) {
  double sign(double ax, double az, double bx, double bz) => (px - bx) * (az - bz) - (ax - bx) * (pz - bz);
  final d1 = sign(xs[0], zs[0], xs[1], zs[1]);
  final d2 = sign(xs[1], zs[1], xs[2], zs[2]);
  final d3 = sign(xs[2], zs[2], xs[0], zs[0]);
  final hasNeg = d1 < 0 || d2 < 0 || d3 < 0;
  final hasPos = d1 > 0 || d2 > 0 || d3 > 0;
  return !(hasNeg && hasPos);
}
