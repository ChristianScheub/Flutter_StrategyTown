import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/render/ambient_clock.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

/// The tiles a selected unit can move to are drawn as one fill and one line
/// for all of them: the same pixels as a fill and a line for each.
void main() {
  const size = Size(520, 420);

  final flat = FakeMap();
  // Mountains among the grass, so that the outlines do not all lie in one plane.
  final steep = FakeMap();
  for (var x = 0; x < 20; x++) {
    for (var y = 0; y < 20; y++) {
      if ((x * 7 + y * 3) % 5 == 0) steep.set(x, y, TileType.forest);
      if ((x * 5 + y * 11) % 13 == 0) steep.set(x, y, TileType.mountain);
    }
  }

  Future<List<int>> shot(FakeMap fake, List<List<Position>> passes, double zoom) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final models = ModelPainter();
    final clock = AmbientClock();
    for (final moves in passes) {
      final painter = ScenePainter(
        camera: IsoCamera.atTile(10, 10, zoom: zoom, viewport: size),
        scene: const [],
        field: fake.field,
        overlay: SceneOverlay(moves: moves),
        colors: OwnerColors.of(const []),
        models: models,
        clock: clock,
        onError: (e, s) => throw e,
      );
      painter.paint(canvas, size);
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(size.width.toInt(), size.height.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    picture.dispose();
    image.dispose();
    models.dispose();
    clock.dispose();
    return bytes!.buffer.asUint8List();
  }

  // A reach of a few tiles round (10, 10), the tile itself left out.
  final tiles = [
    for (var dx = -4; dx <= 4; dx++)
      for (var dy = -4; dy <= 4; dy++)
        if ((dx != 0 || dy != 0) && dx.abs() + dy.abs() <= 5) Position(x: 10 + dx, y: 10 + dy),
  ];

  /// How many channels of two shots differ by more than a rounding, and the
  /// mean difference of a channel.
  (int, double) compare(List<int> a, List<int> b) {
    var differing = 0, sum = 0;
    for (var i = 0; i < a.length; i++) {
      final d = (a[i] - b[i]).abs();
      sum += d;
      if (d > 2) differing++;
    }
    return (differing, sum / a.length);
  }

  for (final zoom in [1.0, 1.8, 0.6]) {
    for (final (name, fake) in [('level', flat), ('steep', steep)]) {
      test('on $name ground the move tiles in one pass look like the move tiles one by one (zoom $zoom)', () async {
        final together = await shot(fake, [tiles], zoom);
        expect(together.any((b) => b != 0), isTrue, reason: 'something shows');
        final apart = await shot(fake, [for (final t in tiles) [t]], zoom);
        final (differing, mean) = compare(together, apart);
        // The outlines of two tiles keep a gap (the line is 1.8 wide, the gap
        // about 5.7 on level ground): the edges add up the same way, and what
        // is left is the rasteriser's antialiasing of one big path against
        // many small ones: a rim of pixels a few steps apart. Where a tile's
        // outline lies over its neighbour's on steep ground, one pass blends
        // the fill once and the old way twice (a thin band, a little more).
        expect(mean, lessThan(0.15), reason: 'mean difference of a channel');
        expect(differing, lessThan(together.length * (fake == flat ? 0.012 : 0.02)));
      });
    }
  }
}
