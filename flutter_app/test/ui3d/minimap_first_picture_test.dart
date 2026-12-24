// The first picture of the mini map: a small one is there with the first frame; a large one is made in the background, so
// that entering a game is not held up, and arrives whole.
import 'dart:typed_data';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart' show ExploredArea;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// The picture the mini map draws now, if it has one.
ui.Image? picture(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(find.descendant(
      of: find.byType(MiniMap3D), matching: find.byWidgetPredicate((w) => w is CustomPaint && w.painter != null)));
  return (paint.painter as dynamic).image as ui.Image?;
}

/// The mini map of all of a world, shown as far as [side] tiles across.
Widget miniMap(TileMap map, int side, void Function(Position) onJump) {
  final explored = ExploredArea()
    ..showAll = true
    ..box = (minX: 0, minY: 0, maxX: side - 1, maxY: side - 1)
    ..restore([ExploredArea.keyOf(0, 0)]);
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: MiniMap3D(
          map: map,
          explored: explored,
          myBuildings: const [],
          myUnits: const [],
          enemyBuildings: const [],
          view: MiniMapView.iso(IsoCamera.atTile(0, 0, zoom: 1, viewport: const Size(400, 800))),
          onJump: onJump,
        ),
      ),
    ),
  );
}

/// Lets the slices run and the image come.
Future<void> build(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 1));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pump();
}

void main() {
  const frame = WorldFrame(originX: 0, originY: 0, width: 400, height: 400);

  Future<TileMap> world(WidgetTester tester) async {
    final kinds = Uint8List(frame.width * frame.height)..fillRange(0, frame.width * frame.height, WorldKind.land);
    final bytes = MapCodec.encodeTerrain(id: 'firstmini', frame: frame, kinds: kinds, mountains: Uint8List(kinds.length));
    await tester.runAsync(() => WorldCatalog.ensureLoaded('firstmini', loader: (_) async => bytes));
    addTearDown(WorldCatalog.reset);
    return TileMap.fixed('firstmini', seed: 1);
  }

  testWidgets('has a small picture with its first frame', (tester) async {
    await tester.pumpWidget(miniMap(await world(tester), 100, (_) {}));
    expect(picture(tester)?.width, 100);
  });

  testWidgets('makes a large one in the background and takes taps meanwhile', (tester) async {
    final jumps = <Position>[];
    await tester.pumpWidget(miniMap(await world(tester), 200, jumps.add));
    expect(picture(tester), isNull);
    await tester.tapAt(tester.getCenter(find.byType(MiniMap3D)));
    expect(jumps, hasLength(1));
    await build(tester);
    expect(picture(tester)?.width, 200);
  });

  testWidgets('finishes the first picture when the game changes meanwhile, then makes the newer one', (tester) async {
    final map = await world(tester);
    await tester.pumpWidget(miniMap(map, 200, (_) {}));
    await tester.pumpWidget(miniMap(map, 220, (_) {}));
    expect(picture(tester), isNull);
    await build(tester);
    expect(picture(tester)?.width, 200, reason: 'the one that was begun');
    await build(tester);
    expect(picture(tester)?.width, 220);
  });
}
