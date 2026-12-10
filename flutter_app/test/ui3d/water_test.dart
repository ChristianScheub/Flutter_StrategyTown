import 'dart:ui';

import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/render/water_fx.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

void main() {
  test('water tiles know their shores', () {
    final m = FakeMap(fill: TileType.water);
    m.set(1, 0, TileType.grass); // north of (1, 1)
    m.set(3, 1, TileType.forest); // east of (2, 1)
    final tiles = WaterEffects.collect(const TileRect(0, 0, 3, 2), m.tileAt, null);
    int shore(int x, int y) => tiles.firstWhere((t) => t.$1 == x && t.$2 == y).$3;
    expect(tiles.length, 12 - 2);
    expect(shore(1, 1), 1);
    expect(shore(2, 1), 2);
    expect(shore(0, 2), 0);
    expect(shore(2, 0), 8); // land (1, 0) lies at x-1
  });

  test('unseen water and huge views get no effects', () {
    final m = FakeMap(fill: TileType.water);
    expect(WaterEffects.collect(const TileRect(0, 0, 3, 3), m.tileAt, (x, y) => x == 0), hasLength(4));
    expect(WaterEffects.collect(const TileRect(0, 0, 500, 500), m.tileAt, null), isEmpty);
  });

  test('effects can be drawn at any time', () {
    final m = FakeMap(fill: TileType.water)..set(2, 2, TileType.grass);
    final tiles = WaterEffects.collect(const TileRect(0, 0, 5, 5), m.tileAt, null);
    for (final t in [0.0, 0.37, 5.2, 1000.0]) {
      final r = PictureRecorder();
      WaterEffects.paint(Canvas(r), tiles, t);
      r.endRecording().dispose();
    }
  });
}
