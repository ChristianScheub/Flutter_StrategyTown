import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/render/profile.dart';
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart' show ExploredArea;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

/// The dots of the mini map are kept until one moves, and after a frame of
/// staying as they are drawn from an image: it must look like the picture.
void main() {
  final map = TileMap(seed: 3);
  final explored = ExploredArea();
  for (var i = 0; i < 4; i++) {
    explored.restore([ExploredArea.keyOf(i * 7, i * 5)]);
  }

  final key = GlobalKey();

  Widget host(List<Unit> units, List<Building> mine, List<Building> theirs, IsoCamera camera) => MaterialApp(
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: MiniMap3D(
                map: map,
                explored: explored,
                myBuildings: mine,
                myUnits: units,
                enemyBuildings: theirs,
                view: MiniMapView.iso(camera),
                onJump: (_) {},
              ),
            ),
          ),
        ),
      );

  Future<List<int>> pixels(WidgetTester tester, {double ratio = 2}) async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: ratio);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    return bytes!;
  }

  testWidgets('the mini map looks the same drawn from its picture and from its image', (tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    final units = [
      for (var i = 0; i < 40; i++)
        TestUnit(id: 'u$i', position: Position(x: 2 + i % 9, y: 3 + i ~/ 9), ownerID: 'me', type: UnitType.knight),
    ];
    final mine = [
      Building.create(BuildingType.cityCenter, const Position(x: 4, y: 4), ownerID: 'me'),
      Building.create(BuildingType.farm, const Position(x: 6, y: 3), ownerID: 'me'),
    ];
    final theirs = [Building.create(BuildingType.cityCenter, const Position(x: 12, y: 10), ownerID: 'them')];
    final camera = IsoCamera.atTile(5, 5, zoom: 1, viewport: const Size(400, 800));

    await tester.pumpWidget(host(units, mine, theirs, camera));
    final first = await pixels(tester);
    // The dots stay as they are while new lists come in every frame.
    for (var i = 0; i < 3; i++) {
      await tester.pumpWidget(host([...units], [...mine], [...theirs], camera.copy()));
    }
    final later = await pixels(tester);
    var off = 0;
    for (var i = 0; i < first.length; i++) {
      if ((first[i] - later[i]).abs() > 6) off++;
    }
    expect(off, lessThan(first.length * 0.001), reason: '$off values differ');

    // A dot that moved shows.
    final moved = [...units]..[0] = TestUnit(id: 'u0', position: const Position(x: 14, y: 3), ownerID: 'me');
    await tester.pumpWidget(host(moved, mine, theirs, camera));
    final after = await pixels(tester);
    var changed = 0;
    for (var i = 0; i < first.length; i++) {
      if ((first[i] - after[i]).abs() > 24) changed++;
    }
    expect(changed, greaterThan(0));
  });
  testWidgets('a change of the screen density redraws the dots (the image of the old one is not stretched)', (tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    final units = [
      for (var i = 0; i < 30; i++)
        TestUnit(id: 'u$i', position: Position(x: 2 + i % 9, y: 3 + i ~/ 9), ownerID: 'me', type: UnitType.knight),
    ];
    final mine = [Building.create(BuildingType.cityCenter, const Position(x: 4, y: 4), ownerID: 'me')];
    final camera = IsoCamera.atTile(5, 5, zoom: 1, viewport: const Size(400, 800));
    await tester.pumpWidget(host(units, mine, const [], camera));
    // Long enough at 2x to be an image.
    for (var i = 0; i < 4; i++) {
      await tester.pumpWidget(host([...units], [...mine], const [], camera.copy()));
    }
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(host([...units], [...mine], const [], camera.copy()));
    final changed = await pixels(tester, ratio: 3);
    // The same map, started afresh at 3x.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(host([...units], [...mine], const [], camera.copy()));
    final fresh = await pixels(tester, ratio: 3);
    expect(changed.length, fresh.length);
    var off = 0;
    for (var i = 0; i < fresh.length; i++) {
      if ((fresh[i] - changed[i]).abs() > 12) off++;
    }
    expect(off, lessThan(fresh.length * 0.001), reason: '$off values differ');
  });

  testWidgets('dots that nothing repaints are made into an image on their own, and look the same', (tester) async {
    // A mini map that is drawn once (the camera stands, the game waits) kept its picture of
    // hundreds of circles for good: the image waited for two more paints that never came.
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    final units = [
      for (var i = 0; i < 40; i++)
        TestUnit(id: 'u$i', position: Position(x: 2 + i % 9, y: 3 + i ~/ 9), ownerID: 'me', type: UnitType.knight),
    ];
    final mine = [Building.create(BuildingType.cityCenter, const Position(x: 4, y: 4), ownerID: 'me')];
    final camera = IsoCamera.atTile(5, 5, zoom: 1, viewport: const Size(400, 800));
    final before = Ui3dProfile.miniMapImages;
    await tester.pumpWidget(host(units, mine, const [], camera));
    final picture = await pixels(tester);
    expect(Ui3dProfile.miniMapImages, before, reason: 'drawn once: a picture so far');
    await tester.pump(const Duration(milliseconds: 200));
    expect(Ui3dProfile.miniMapImages, before, reason: 'not yet: the dots may still change');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(Ui3dProfile.miniMapImages, before + 1, reason: 'settled: one image');
    final image = await pixels(tester);
    var off = 0;
    for (var i = 0; i < picture.length; i++) {
      if ((picture[i] - image[i]).abs() > 6) off++;
    }
    expect(off, lessThan(picture.length * 0.001), reason: '$off values differ');
    // Nothing more to make while nothing changes.
    await tester.pump(const Duration(seconds: 2));
    expect(Ui3dProfile.miniMapImages, before + 1);
  });

  testWidgets('dots that keep moving are not made into an image until they settle', (tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    final camera = IsoCamera.atTile(5, 5, zoom: 1, viewport: const Size(400, 800));
    final mine = [Building.create(BuildingType.cityCenter, const Position(x: 4, y: 4), ownerID: 'me')];
    final before = Ui3dProfile.miniMapImages;
    for (var i = 0; i < 8; i++) {
      final units = [TestUnit(id: 'u', position: Position(x: 2 + i, y: 3), ownerID: 'me', type: UnitType.knight)];
      await tester.pumpWidget(host(units, mine, const [], camera));
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(Ui3dProfile.miniMapImages, before, reason: 'every 150 ms a dot moved: no image made for nothing');
    await tester.pump(const Duration(milliseconds: 500));
    expect(Ui3dProfile.miniMapImages, before + 1, reason: 'the last position settled');
  });
}
