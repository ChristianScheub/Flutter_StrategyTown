import 'dart:ui';

import 'package:flutter/widgets.dart' show EdgeInsets;
import 'package:flutter_city_frontend/ui_scene/camera/map_camera.dart';
import 'package:flutter_city_frontend/ui_scene/camera/view_geometry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

SceneMapCamera _camera() {
  final c = SceneMapCamera(start: const Position(x: 10, y: 10));
  c.setView(const Size(400, 800), EdgeInsets.zero);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // a flight asks whether less motion is wanted
  test('the centre tile is where the camera started and it looks at the middle', () {
    final c = _camera();
    expect(c.centerTile, const Position(x: 10, y: 10));
    expect(c.tileAt(const Offset(200, 400)), const Position(x: 10, y: 10));
    expect(c.zoom, 1);
  });

  test('without a view size there is no tile', () {
    expect(SceneMapCamera().tileAt(const Offset(200, 1)), isNull);
  });

  test('zoom is clamped and notifies', () {
    final c = _camera();
    var n = 0;
    c.changes.addListener(() => n++);
    c.setZoom(100);
    expect(c.zoom, ViewGeometry.maxZoom);
    c.zoomBy(0.0001);
    expect(c.zoom, ViewGeometry.minZoom);
    expect(n, 2);
    c.setZoom(ViewGeometry.minZoom);
    expect(n, 2, reason: 'no change, no notification');
  });

  test('dragging keeps the same tile under the finger', () {
    final c = _camera();
    const at = Offset(250, 500);
    final before = c.tileAt(at)!;
    c.panByScreen(const Offset(60, -80), at);
    // The finger moved to (310, 420): the tile that was under it is there now.
    expect(c.tileAt(const Offset(310, 420)), before);
    expect(c.centerTile, isNot(const Position(x: 10, y: 10)));
  });

  test('pinching keeps the tile under the focal point', () {
    final c = _camera();
    const focal = Offset(300, 600);
    final before = c.tileAt(focal)!;
    c.zoomAt(focal, 2);
    expect(c.zoom, 2);
    expect(c.tileAt(focal), before);
    c.zoomAt(focal, 0.25);
    expect(c.tileAt(focal), before);
  });

  test('flyTo eases to the tile in about 0.6 seconds', () {
    final c = _camera();
    c.flyTo(const Position(x: 30, y: 20));
    expect(c.moving, isTrue);
    c.tick(0.3);
    expect(c.center.dx, inExclusiveRange(10, 30));
    c.tick(0.31);
    expect(c.centerTile, const Position(x: 30, y: 20));
    expect(c.moving, isFalse);
  });

  test('a far flight jumps; jumpTo stops motion', () {
    final c = _camera();
    c.flyTo(const Position(x: 500, y: 500));
    expect(c.centerTile, const Position(x: 500, y: 500));
    c.flyTo(const Position(x: 505, y: 500));
    c.jumpTo(const Position(x: 1, y: 2));
    expect(c.moving, isFalse);
    expect(c.centerTile, const Position(x: 1, y: 2));
  });

  test('a swipe glides on and ends', () {
    final c = _camera();
    c.fling(const Offset(1500, 0));
    expect(c.moving, isTrue);
    final x0 = c.center.dx;
    for (var i = 0; i < 600 && c.moving; i++) {
      c.tick(1 / 60);
    }
    expect(c.moving, isFalse);
    expect(c.center.dx, lessThan(x0), reason: 'the ground moved right, the centre left');
  });

  test('the HUD insets move the centre to the middle of the free area', () {
    final c = SceneMapCamera(start: const Position(x: 0, y: 0));
    c.setView(const Size(400, 800), const EdgeInsets.only(bottom: 300));
    expect(c.tileAt(const Offset(200, 250)), const Position(x: 0, y: 0));
  });

  test('a tile on a raised ground is picked by the ray, not by the plane', () {
    final flat = _camera();
    final hill = SceneMapCamera(
        start: const Position(x: 10, y: 10), heightAt: (x, z) => (z > 8 && z < 20 && x > 5 && x < 15) ? 2.0 : 0.0);
    hill.setView(const Size(400, 800), EdgeInsets.zero);
    // The ray meets the hill top earlier, nearer to the viewer (larger z).
    final a = flat.tileAt(const Offset(200, 500))!;
    final b = hill.tileAt(const Offset(200, 500))!;
    expect(b.y, greaterThan(a.y));
  });

  test('the ground corners frame the centre tile and close in with the zoom (mini map)', () {
    expect(SceneMapCamera().groundCorners, isEmpty);
    final c = SceneMapCamera(start: const Position(x: 10, y: 10))..setView(const Size(800, 600), EdgeInsets.zero);
    final corners = c.groundCorners;
    expect(corners.length, 4);
    // Top left, top right, bottom right, bottom left round the middle of tile (10, 10).
    expect(corners[0].dx, lessThan(10.5));
    expect(corners[0].dy, lessThan(10.5));
    expect(corners[2].dx, greaterThan(10.5));
    expect(corners[2].dy, greaterThan(10.5));
    final wide = corners[1].dx - corners[0].dx;
    c.zoomBy(2);
    expect(c.groundCorners[1].dx - c.groundCorners[0].dx, closeTo(wide / 2, 1e-6));
  });
}
