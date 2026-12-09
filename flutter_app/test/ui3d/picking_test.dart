import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/input/picking.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

void main() {
  test('every point drawn on a flat-ish map picks its own tile', () {
    final m = FakeMap();
    final field = m.field;
    for (var y = -3; y <= 3; y++) {
      for (var x = -3; x <= 3; x++) {
        final s = field.surface(x, y);
        for (final (u, v) in [(0.5, 0.5), (0.2, 0.3), (0.8, 0.7), (0.3, 0.75), (0.75, 0.2)]) {
          final base = IsoProjection.toBase(x + u, y + v, s.heightAt(x + u, y + v));
          expect(TilePicker.pick(base, field), Position(x: x, y: y), reason: 'tile ($x, $y) at ($u, $v)');
        }
      }
    }
  });

  test('a mountain in front hides the tile behind it', () {
    final m = FakeMap()..set(5, 5, TileType.mountain);
    final field = m.field;
    final peak = field.surface(5, 5);
    // The peak is drawn high up, where the ground plane shows tiles behind.
    final base = IsoProjection.toBase(5.5, 5.5, peak.center);
    final (gx, gy) = IsoProjection.toWorld(base);
    expect(gx.floor() + gy.floor(), lessThan(10), reason: 'the ground below lies behind');
    expect(TilePicker.pick(base, field), Position(x: 5, y: 5));
  });

  test('points on mountains and shores pick their tile', () {
    final m = FakeMap();
    for (var x = 0; x < 4; x++) {
      m.set(x, 0, TileType.mountain);
      m.set(x, 1, TileType.mountain);
      m.set(x, 3, TileType.water);
    }
    final field = m.field;
    for (var y = -1; y <= 4; y++) {
      for (var x = -1; x <= 4; x++) {
        final s = field.surface(x, y);
        final base = IsoProjection.toBase(x + 0.5, y + 0.5, s.center);
        // A centre can only be hidden by something in front of it.
        final picked = TilePicker.pick(base, field);
        expect(picked.x + picked.y, greaterThanOrEqualTo(x + y));
        if (picked != Position(x: x, y: y)) {
          expect(field.surface(picked.x, picked.y).highest, greaterThan(s.center));
        }
      }
    }
  });

  test('picking far away from the origin', () {
    final field = FakeMap().field;
    final base = IsoProjection.toBase(-4000.5, 7000.5, field.surface(-4001, 7000).center);
    expect(TilePicker.pick(base, field), Position(x: -4001, y: 7000));
    expect(TilePicker.pick(Offset.zero, field), isA<Position>());
  });
}
