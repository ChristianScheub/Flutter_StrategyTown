// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart' show ScenePainter;
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/map_controller.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart' show ExploredArea;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

/// Zoomed out so far that only the far levels of the terrain are drawn, a unit is too small to be shown, so a unit that glides there
/// is nothing to see: no frame may be asked for on its account. (Every frame the map asks for makes the engine replay the whole
/// picture, the HUD too.)
void main() {
  final map = TileMap(seed: 42);

  ExploredArea world(int half) => ExploredArea()
    ..showAll = true
    ..box = (minX: -half, minY: -half, maxX: half, maxY: half);

  Widget host(GameMapController controller, List<Unit> units, ExploredArea explored) => MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 600,
            child: GameMap3D(
              controller: controller,
              map: map,
              units: units,
              buildings: const [],
              cameraPosition: const Position(x: 0, y: 0),
              explored: explored,
              onTileTap: (_) {},
              onUnitTap: (_) {},
              onBuildingTap: (_) {},
            ),
          ),
        ),
      );

  TestUnit unitAt(int x, int y) =>
      TestUnit(id: 'u', position: Position(x: x, y: y), ownerID: 'me', type: UnitType.knight);

  /// What the layer of things draws.
  List<Object> shown(WidgetTester tester) =>
      (tester.widget<CustomPaint>(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ScenePainter)).painter! as ScenePainter).scene;

  /// Frames the map has asked for (the ticker's or the pace's) in 20 frames after the unit moved.
  Future<int> askedFrames(WidgetTester tester, {required int half, double zoom = 0.0001}) async {
    final controller = GameMapController();
    final explored = world(half);
    await tester.pumpWidget(host(controller, [unitAt(0, 0)], explored));
    controller.setZoom!(zoom);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(host(controller, [unitAt(1, 0)], explored));
    final before = tester.state<GameMap3DState>(find.byType(GameMap3D)).motionFrames;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    return tester.state<GameMap3DState>(find.byType(GameMap3D)).motionFrames - before;
  }

  testWidgets('a unit gliding where the map is zoomed far out asks for no frames', (tester) async {
    expect(await askedFrames(tester, half: 150), 0);
    expect(shown(tester), isEmpty, reason: 'nothing that stands on the map is shown there');
  });

  testWidgets('where the land is already at its far level units still show, so a glide there is drawn', (tester) async {
    final asked = await askedFrames(tester, half: 150, zoom: 0.15 / IsoCamera.fromControllerZoomFactor);
    expect(tester.state<GameMap3DState>(find.byType(GameMap3D)).camera.coarseAmount, 1);
    expect(asked, greaterThan(5));
    expect(shown(tester), isNotEmpty);
  });

  testWidgets('on the map itself a gliding unit still does', (tester) async {
    final asked = await askedFrames(tester, half: 12, zoom: 0.5 / 1.8);
    expect(asked, greaterThan(5));
    expect(shown(tester), isNotEmpty);
  });

  testWidgets('and when the map is zoomed in again the glide that is still on is drawn again', (tester) async {
    final controller = GameMapController();
    final explored = world(150);
    await tester.pumpWidget(host(controller, [unitAt(0, 0)], explored));
    controller.setZoom!(0.0001);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(host(controller, [unitAt(1, 0)], explored));
    int frames() => tester.state<GameMap3DState>(find.byType(GameMap3D)).motionFrames;
    final far = frames();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(frames(), far);
    // Zoom in to the map while the glide (a second and a bit) has not ended.
    controller.setZoom!(0.5 / 1.8);
    await tester.pump(const Duration(milliseconds: 100));
    expect(shown(tester), isNotEmpty);
    final near = frames();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(frames(), greaterThan(near), reason: 'the glide goes on where it can be seen');
  });
}
