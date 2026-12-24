// The mini map of a world wider than its picture (stage 6): the picture stands for several tiles to a pixel and is drawn
// over the whole world, not over the first quarter of it.
import 'dart:typed_data';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart' show ExploredArea;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// The picture the mini map draws now, if it has one.
ui.Image? _picture(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.descendant(of: find.byType(MiniMap3D), matching: find.byType(CustomPaint)))
    .map((c) => c.painter)
    .whereType<CustomPainter>()
    .map((dynamic p) => p.image as ui.Image?)
    .first;

void main() {
  testWidgets('shows land and sea over the whole of a 4,100-tile world', (tester) async {
    // The west half (x < 0) is sea, the east half land.
    const frame = WorldFrame(originX: -2050, originY: -2050, width: 4100, height: 4100);
    final kinds = Uint8List(frame.width * frame.height);
    for (var y = 0; y < frame.height; y++) {
      for (var x = 0; x < frame.width; x++) {
        kinds[y * frame.width + x] = x < frame.width ~/ 2 ? WorldKind.sea : WorldKind.land;
      }
    }
    final bytes = MapCodec.encodeTerrain(id: 'bigmini', frame: frame, kinds: kinds, mountains: Uint8List(kinds.length));
    await tester.runAsync(() => WorldCatalog.ensureLoaded('bigmini', loader: (_) async => bytes));
    addTearDown(WorldCatalog.reset);
    final map = TileMap.fixed('bigmini', seed: 1);
    final explored = ExploredArea()
      ..showAll = true
      ..box = (minX: frame.minX, minY: frame.minY, maxX: frame.maxX, maxY: frame.maxY)
      ..restore([ExploredArea.keyOf(0, 0)]);
    final key = GlobalKey();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: RepaintBoundary(
            key: key,
            child: MiniMap3D(
              map: map,
              explored: explored,
              myBuildings: const [],
              myUnits: const [],
              enemyBuildings: const [],
              view: MiniMapView.iso(IsoCamera.atTile(0, 0, zoom: 1, viewport: const Size(400, 800))),
              size: const Size(368, 224),
              onJump: (_) {},
            ),
          ),
        ),
      ),
    ));
    // A picture of this size is made in the background (slices, then the image from its pixels).
    for (var i = 0; i < 100 && _picture(tester) == null; i++) {
      await tester.pump(const Duration(milliseconds: 1));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    }
    await tester.pump();
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final rgba = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    var green = 0, blue = 0;
    for (var i = 0; i < rgba!.length; i += 4) {
      final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
      if (g > r + 25 && g > b + 25) green++; // the grass of the land (0x7FA35A)
      if (b > r + 40 && b > g + 20) blue++; // the water (0x3C6E9E)
    }
    // The picture is drawn over the whole world: both halves cover a similar part of the box, and together they fill it
    // (drawn at one pixel to a tile the picture would be a quarter of that size: 3,956 pixels each, not 15,800).
    expect(green / blue, inInclusiveRange(0.3, 3.0), reason: '$green green against $blue blue pixels');
    expect(green, greaterThan(10000), reason: 'the land of the east half is drawn over its whole half');
    expect(blue, greaterThan(10000), reason: 'the sea of the west half is drawn over its whole half');
  });
}
