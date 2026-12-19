import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_city_frontend/widgets/mini_map.dart' show ExploredArea;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

/// The dots of the mini map are kept until one moves, and after a frame of
/// staying as they are drawn from an image: it must look like the picture.
void main() {
  final map = TileMap(seed: 3);
  final explored = ExploredArea();
  for (var i = 0; i < 4; i++) {
    explored.restore([(i * 7 + 5000) * 10001 + (i * 5 + 5000)]);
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
                camera: camera,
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
}
