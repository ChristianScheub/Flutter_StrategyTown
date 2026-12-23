import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_coarse.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_renderer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// The far levels of the terrain: the same land with fewer points, so that the further out the camera is the same work is done.
void main() {
  const view = Size(400, 400);

  /// A small world in three stripes along x: water below 0, grass up to 40, mountain beyond.
  TileType stripes(int x, int y) => x < 0 ? TileType.water : (x < 40 ? TileType.grass : TileType.mountain);

  /// A ragged coast of high mountains: where a water cell and a land cell meet, their corners must lie at the same height.
  TileType coast(int x, int y) => (x * 7 + y * 13) % 17 < 6 ? TileType.water : TileType.mountain;

  Future<ui.Image> draw(WidgetTester tester, double zoom, void Function(Canvas canvas, IsoCamera camera) paint,
      {int x = 0, int y = 0}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final cam = IsoCamera.atTile(x, y, zoom: zoom, viewport: view);
    canvas.translate(view.width / 2, view.height / 2);
    canvas.scale(cam.zoom);
    final c = cam.centerBase;
    canvas.translate(-c.dx, -c.dy);
    paint(canvas, cam);
    final picture = recorder.endRecording();
    return (await tester.runAsync(() => picture.toImage(view.width.toInt(), view.height.toInt())))!;
  }

  /// The colour (r, g, b) on the screen where the middle of tile ([tx], [ty]) lies for a camera on tile ([x], [y]) at [zoom].
  Future<(int, int, int)> at(WidgetTester tester, ui.Image image, double zoom, int tx, int ty, {int x = 0, int y = 0}) async {
    final cam = IsoCamera.atTile(x, y, zoom: zoom, viewport: view);
    final p = cam.worldToScreen(tx + 0.5, ty + 0.5);
    final bytes = (await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.rawRgba)))!.buffer.asUint8List();
    final i = (p.dy.round() * image.width + p.dx.round()) * 4;
    return (bytes[i], bytes[i + 1], bytes[i + 2]);
  }

  test('a cell is as many tiles wide as it takes to be six pixels on the screen', () {
    expect(TerrainCoarse.cellFor(0.2), 1);
    expect(TerrainCoarse.cellFor(0.094), 1);
    expect(TerrainCoarse.cellFor(0.09), 2);
    expect(TerrainCoarse.cellFor(0.03), 4);
    expect(TerrainCoarse.cellFor(0.012), 8);
    expect(TerrainCoarse.cellFor(0.0001), TerrainCoarse.maxCell);
    for (final z in [0.2, 0.05, 0.01, 0.003]) {
      expect(64 * z * TerrainCoarse.cellFor(z), greaterThanOrEqualTo(TerrainCoarse.minCellWidth), reason: 'zoom $z');
    }
  });

  testWidgets('draws water blue, meadows green and mountains grey, at every level', (tester) async {
    for (final zoom in [0.15, 0.06, 0.03]) {
      final coarse = TerrainCoarse(buildBudget: const Duration(seconds: 5));
      addTearDown(coarse.clear);
      // The camera between the stripes, at the tile the stripes meet.
      final image = await draw(tester, zoom, (c, cam) => coarse.paint(c, cam, typeAt: stripes, mapStamp: 'm'), x: 20, y: 0);
      final water = await at(tester, image, zoom, -20, 0, x: 20);
      final grass = await at(tester, image, zoom, 15, 0, x: 20);
      final rock = await at(tester, image, zoom, 60, 0, x: 20);
      expect(water.$3, greaterThan(water.$1 + 40), reason: 'water is blue at $zoom: $water');
      expect(grass.$2, greaterThan(grass.$1), reason: 'a meadow is green at $zoom: $grass');
      expect(grass.$2, greaterThan(grass.$3 + 30), reason: 'and not blue: $grass');
      expect((rock.$1 - rock.$2).abs(), lessThan(35), reason: 'rock is grey at $zoom: $rock');
      expect(coarse.pending, 0);
    }
  });

  testWidgets('tints the land of an owner, darkens what is not explored, and makes a square again only when something changes', (tester) async {
    const zoom = 0.1;
    final coarse = TerrainCoarse(buildBudget: const Duration(seconds: 5));
    addTearDown(coarse.clear);
    // A red land from x = 0 on.
    CoarseLand land(String stamp) =>
        CoarseLand(ownerAt: (x, y) => x >= 0 ? 'p' : null, colorOf: (_) => 0xFFE00000, stamp: stamp);
    Future<ui.Image> paint({CoarseLand? with_, bool Function(int, int)? seen, int seenStamp = 0}) =>
        draw(tester, zoom, (c, cam) => coarse.paint(c, cam, typeAt: stripes, mapStamp: 'm', land: with_, seen: seen, seenStamp: seenStamp),
            x: 20);

    final plain = await at(tester, await paint(), zoom, 20, 0, x: 20);
    final made = coarse.built;
    final owned = await at(tester, await paint(with_: land('a')), zoom, 20, 0, x: 20);
    expect(owned.$1, greaterThan(plain.$1 + 10), reason: 'redder: $owned against $plain');
    expect(coarse.built, greaterThan(made), reason: 'other land: made again');
    final again = coarse.built;
    await paint(with_: land('a'));
    expect(coarse.built, again, reason: 'the same: kept');

    final dark = await at(tester, await paint(seen: (x, y) => x > 1000, seenStamp: 1), zoom, 20, 0, x: 20);
    expect(dark.$1 + dark.$2 + dark.$3, lessThan((plain.$1 + plain.$2 + plain.$3) ~/ 2), reason: 'unexplored: dark');
  });

  testWidgets('what is missing while time is short shows a patch and comes in the next frames', (tester) async {
    final coarse = TerrainCoarse(buildBudget: Duration.zero);
    addTearDown(coarse.clear);
    Future<void> frame() => draw(tester, 0.1, (c, cam) => coarse.paint(c, cam, typeAt: stripes, mapStamp: 'm'), x: 20);
    await frame();
    expect(coarse.built, 1, reason: 'one a frame at least');
    expect(coarse.pending, greaterThan(0));
    for (var i = 0; i < 200 && coarse.pending > 0; i++) {
      await frame();
    }
    expect(coarse.pending, 0);
  });

  testWidgets('a chunk of the near terrain that is not made yet asks the stand-in; without time it asks it to make nothing', (tester) async {
    final renderer = TerrainRenderer(buildBudget: Duration.zero);
    addTearDown(renderer.dispose);
    final asked = <bool>[];
    final map = TileMap(seed: 3);
    final image = await draw(tester, 0.3, (c, cam) {
      renderer.paint(c, cam,
          devicePixelRatio: 1,
          tileAt: (x, y) => map.getTile(Position(x: x, y: y)),
          mapVersion: map,
          standIn: (canvas, cx, cy, make) {
            asked.add(make);
            return false;
          });
    }, x: 30, y: 30);
    expect(image.width, 400);
    expect(renderer.stats.chunksPending, greaterThan(0));
    expect(asked, hasLength(renderer.stats.chunksPending));
    expect(asked, everyElement(isFalse), reason: 'no time: draw only what is made');
  });

  /// The bytes of [image].
  Future<List<int>> bytes(WidgetTester tester, ui.Image image) async =>
      (await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.rawRgba)))!.buffer.asUint8List();

  testWidgets('a quick square is made in full later: the picture ends up the same as with all the time in the world', (tester) async {
    final slow = TerrainCoarse(buildBudget: Duration.zero), fast = TerrainCoarse(buildBudget: const Duration(seconds: 5));
    addTearDown(slow.clear);
    addTearDown(fast.clear);
    Future<List<int>> frame(TerrainCoarse coarse) async =>
        bytes(tester, await draw(tester, 0.06, (c, cam) => coarse.paint(c, cam, typeAt: coast, mapStamp: 'm')));
    final first = await frame(slow);
    var last = first;
    for (var i = 0; i < 300 && slow.pending > 0; i++) {
      last = await frame(slow);
    }
    expect(slow.pending, 0);
    final full = await frame(fast);
    expect(last, full);
    expect(first, isNot(full), reason: 'the first frame had quick squares');
  });

  testWidgets('no gap shows along a shore with mountains, at any level', (tester) async {
    for (final zoom in [0.15, 0.06, 0.03, 0.015]) {
      final coarse = TerrainCoarse(buildBudget: const Duration(seconds: 5));
      addTearDown(coarse.clear);
      final image = await draw(tester, zoom, (c, cam) {
        c.drawColor(const Color(0xFFFF00FF), BlendMode.src);
        coarse.paint(c, cam, typeAt: coast, mapStamp: 'm');
      });
      final data = await bytes(tester, image);
      var gaps = 0;
      for (var i = 0; i < data.length; i += 4) {
        if (data[i] > 200 && data[i + 1] < 60 && data[i + 2] > 200) gaps++;
      }
      expect(gaps, 0, reason: 'at zoom $zoom the background shows through');
    }
  });

  testWidgets('on a very large screen nothing that is on it is dropped', (tester) async {
    final coarse = TerrainCoarse(buildBudget: Duration.zero);
    addTearDown(coarse.clear);
    const large = Size(3000, 2000);
    final camera = IsoCamera.atTile(0, 0, zoom: 0.094, viewport: large);
    TileType grass(int x, int y) => TileType.grass;
    coarse.paint(Canvas(ui.PictureRecorder()), camera, typeAt: grass, mapStamp: 'm');
    final shown = coarse.length;
    expect(shown, greaterThan(1200));
    coarse.paint(Canvas(ui.PictureRecorder()), camera, typeAt: grass, mapStamp: 'm');
    expect(coarse.length, shown, reason: 'the same squares, none made again');
    expect(coarse.built, 2, reason: 'one in full a paint, and no more');
  });

  testWidgets('the stand-ins of the near terrain are kept only so long, and are not tinted', (tester) async {
    final coarse = TerrainCoarse();
    addTearDown(coarse.clear);
    final canvas = Canvas(ui.PictureRecorder());
    TileType grass(int x, int y) => TileType.grass;
    for (var i = 0; i < 1300; i++) {
      coarse.drawTiles(canvas, i, 0, typeAt: grass, mapStamp: 'm');
    }
    expect(coarse.length, 1200);
    expect(coarse.drawTiles(canvas, 1299, 0, typeAt: grass, mapStamp: 'm', make: false), isTrue, reason: 'the last ones are kept');
    expect(coarse.drawTiles(canvas, 0, 0, typeAt: grass, mapStamp: 'm', make: false), isFalse, reason: 'the oldest are gone');
  });
}
