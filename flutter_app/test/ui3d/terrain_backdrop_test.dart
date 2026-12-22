import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_chunk.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_renderer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// Coming near from the far view the terrain is made chunk by chunk (a few milliseconds a frame). A chunk that is not made yet shows
/// the land of the picture of the world instead of a plain patch, so that the far view turns into the terrain without a dark flash.
void main() {
  const view = Size(400, 400);
  const red = Color(0xFFFF0000);

  Future<ui.Image> pictureOf(WidgetTester tester, {required int size}) async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()), Paint()..color = red);
    final picture = recorder.endRecording();
    final image = await tester.runAsync(() => picture.toImage(size, size));
    return image!;
  }

  /// The pixels of one frame of [renderer] (the camera on tile (30, 30)).
  Future<ui.Image> frame(WidgetTester tester, TerrainRenderer renderer, TerrainBackdrop? backdrop) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final cam = IsoCamera.atTile(30, 30, zoom: 0.3, viewport: view);
    canvas.translate(view.width / 2, view.height / 2);
    canvas.scale(cam.zoom);
    final c = cam.centerBase;
    canvas.translate(-c.dx, -c.dy);
    final map = TileMap(seed: 3);
    final saves = canvas.getSaveCount();
    renderer.paint(canvas, cam,
        devicePixelRatio: 1, tileAt: (x, y) => map.getTile(Position(x: x, y: y)), mapVersion: map, backdrop: backdrop);
    expect(canvas.getSaveCount(), saves, reason: 'a frame leaves the canvas as it found it (also when the picture is gone)');
    final picture = recorder.endRecording();
    return (await tester.runAsync(() => picture.toImage(view.width.toInt(), view.height.toInt())))!;
  }

  Future<int> redPixels(WidgetTester tester, ui.Image image) async {
    final bytes = (await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.rawRgba)))!.buffer.asUint8List();
    var n = 0;
    for (var i = 0; i < bytes.length; i += 4) {
      if (bytes[i] > 200 && bytes[i + 1] < 60 && bytes[i + 2] < 60 && bytes[i + 3] > 200) n++;
    }
    return n;
  }

  testWidgets('a chunk that is not made yet shows the picture of the world, not a plain patch; the made ones show the terrain', (tester) async {
    final backdrop = TerrainBackdrop(await pictureOf(tester, size: 200), const Rect.fromLTWH(-50, -50, 200, 200), 1);

    // No time to build: one chunk is made, the others are still missing.
    final slow = TerrainRenderer(buildBudget: Duration.zero);
    addTearDown(slow.dispose);
    final withBackdrop = await frame(tester, slow, backdrop);
    expect(slow.stats.chunksPending, greaterThan(0), reason: 'chunks are missing');
    expect(await redPixels(tester, withBackdrop), greaterThan(2000), reason: 'where a chunk is missing the picture of the world shows');

    // The same frame without a picture: the plain patch, nothing red.
    final plain = TerrainRenderer(buildBudget: Duration.zero);
    addTearDown(plain.dispose);
    expect(await redPixels(tester, await frame(tester, plain, null)), 0);

    // Chunks that are made show the terrain: with all of them made (time enough) the picture is not seen at all.
    final fast = TerrainRenderer(buildBudget: const Duration(seconds: 5));
    addTearDown(fast.dispose);
    final made = await frame(tester, fast, backdrop);
    expect(fast.stats.chunksPending, 0);
    expect(await redPixels(tester, made), 0, reason: 'the terrain covers the picture');
  });

  testWidgets('a picture of several tiles to a pixel covers the same land as one of a tile to a pixel', (tester) async {
    const land = Rect.fromLTWH(-50, -50, 200, 200);
    final one = TerrainRenderer(buildBudget: Duration.zero);
    final two = TerrainRenderer(buildBudget: Duration.zero);
    addTearDown(one.dispose);
    addTearDown(two.dispose);
    final fine = await redPixels(tester, await frame(tester, one, TerrainBackdrop(await pictureOf(tester, size: 200), land, 1)));
    final coarse = await redPixels(tester, await frame(tester, two, TerrainBackdrop(await pictureOf(tester, size: 100), land, 2)));
    expect(fine, greaterThan(2000));
    expect((coarse - fine).abs(), lessThan(fine * 0.1), reason: 'the same land, whatever a pixel stands for');
  });

  testWidgets('a chunk outside the picture keeps the plain patch, and a picture that is gone does not break the frame', (tester) async {
    final far = TerrainBackdrop(await pictureOf(tester, size: 20), const Rect.fromLTWH(5000, 5000, 20, 20), 1);
    final renderer = TerrainRenderer(buildBudget: Duration.zero);
    addTearDown(renderer.dispose);
    expect(await redPixels(tester, await frame(tester, renderer, far)), 0, reason: 'the picture is elsewhere');

    final gone = await pictureOf(tester, size: 50);
    final backdrop = TerrainBackdrop(gone, const Rect.fromLTWH(0, 0, 50, 50), 1);
    gone.dispose();
    final again = TerrainRenderer(buildBudget: Duration.zero);
    addTearDown(again.dispose);
    await frame(tester, again, backdrop); // (does not throw: the plain patch)
    expect(TerrainChunk.size, greaterThan(0));
  });
}
