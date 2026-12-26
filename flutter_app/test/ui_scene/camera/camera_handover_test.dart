import 'dart:ui';

import 'package:flutter/widgets.dart' show EdgeInsets;
import 'package:flutter_city_frontend/ui_scene/camera/camera_handover.dart';
import 'package:flutter_city_frontend/ui_scene/camera/map_camera.dart';
import 'package:flutter_city_frontend/ui_scene/camera/view_geometry.dart';
import 'package:flutter_city_frontend/widgets/map_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

SceneMapCamera _camera() {
  final c = SceneMapCamera(start: const Position(x: 3, y: 4));
  c.setView(const Size(400, 800), EdgeInsets.zero);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // a flight asks whether less motion is wanted
  test('the controller moves and zooms the camera', () async {
    final controller = GameMapController();
    final cam = _camera();
    final link = CameraHandover(controller, cam);
    expect(link.owns, isTrue);
    controller.setZoom!(1);
    expect(cam.zoom, closeTo(ViewGeometry.zoomForController(1, 800), 1e-9));
    controller.setZoom!(9);
    expect(cam.zoom, lessThan(9), reason: 'clamped by the camera');
    // Right after the link is made a jump is a jump (hand-over from the other map).
    controller.jumpToPosition!(const Position(x: 20, y: 20));
    expect(cam.moving, isFalse);
    expect(cam.centerTile, const Position(x: 20, y: 20));
    link.release(later: (f) => f());
  });

  test('the end of a game: zoomed out, the tile above the middle, at once or in a flight', () {
    final controller = GameMapController();
    final cam = _camera();
    CameraHandover(controller, cam);
    const home = Position(x: 30, y: 30);
    controller.flyToView!(home, zoom: 0.55, lift: 200);
    expect(cam.moving, isFalse);
    expect(cam.controllerZoom, closeTo(0.55, 1e-9));
    expect(cam.center, isNot(const Offset(30, 30)), reason: 'the middle is below the tile');
    cam.jumpTo(const Position(x: 28, y: 28));
    controller.flyToView!(home, zoom: 0.55, lift: 200, duration: const Duration(seconds: 1));
    expect(cam.moving, isTrue);
  });

  test('releasing clears the callbacks when nobody took over', () {
    final controller = GameMapController();
    final link = CameraHandover(controller, _camera());
    link.release(later: (f) => f());
    expect(controller.jumpToPosition, isNull);
    expect(controller.setZoom, isNull);
    expect(controller.flyToView, isNull);
    expect(controller.show, isNull);
    expect(controller.reveal, isNull);
  });

  test('releasing hands the place and zoom to the map that took over', () {
    final controller = GameMapController();
    final cam = _camera()..setControllerZoom(1.5);
    final link = CameraHandover(controller, cam);
    Position? jumped;
    double? zoomed;
    // The other renderer attaches before this one is disposed.
    controller.jumpToPosition = (p) => jumped = p;
    controller.setZoom = (z) => zoomed = z;
    link.release(later: (f) => f());
    expect(jumped, const Position(x: 3, y: 4));
    expect(zoomed, closeTo(1.5, 1e-9));
    // Its callbacks stay.
    expect(controller.jumpToPosition, isNotNull);
  });

  test('a view left before the other map was there is taken over', () {
    final controller = GameMapController();
    CameraHandover(controller, _camera()..setControllerZoom(0.8)).release(later: (f) => f());
    // The next map has no size yet: the zoom waits for it.
    final cam = SceneMapCamera();
    CameraHandover(controller, cam);
    cam.setView(const Size(400, 800), EdgeInsets.zero);
    expect(cam.centerTile, const Position(x: 3, y: 4));
    expect(cam.controllerZoom, closeTo(0.8, 1e-9));
    expect(controller.leftView, isNull);
  });
}
