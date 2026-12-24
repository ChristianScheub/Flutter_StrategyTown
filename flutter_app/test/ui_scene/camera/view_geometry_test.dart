import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/widgets.dart' show EdgeInsets;
import 'package:flutter_city_frontend/ui_scene/camera/view_geometry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  const size = Size(400, 800);

  test('the ray through the middle meets the ground at the look-at point', () {
    final p = ViewGeometry.onPlane(const Offset(200, 400), size, 10, 20, 1)!;
    expect(p.dx, closeTo(10, 1e-6));
    expect(p.dy, closeTo(20, 1e-6));
  });

  test('the map lies as on the classic map: tile +x to the lower right, +y to the lower left', () {
    final centre = ViewGeometry.project(vm.Vector3(5, 0, 7), size, 5, 7, 1)!;
    final x = ViewGeometry.project(vm.Vector3(6, 0, 7), size, 5, 7, 1)! - centre;
    final y = ViewGeometry.project(vm.Vector3(5, 0, 8), size, 5, 7, 1)! - centre;
    expect(x.dx, greaterThan(0));
    expect(x.dy, greaterThan(0));
    expect(y.dx, lessThan(0));
    expect(y.dy, greaterThan(0));
    // The ray and the projection agree.
    final back = ViewGeometry.onPlane(centre + x, size, 5, 7, 1)!;
    expect(back.dx, closeTo(6, 1e-4));
    expect(back.dy, closeTo(7, 1e-4));
  });

  test('the top of the screen still looks at the ground (the pitch is steep)', () {
    final p = ViewGeometry.onPlane(const Offset(200, 0), size, 0, 0, 1)!;
    expect(p.dy, lessThan(-5));
  });

  test('a flat ground at height 0 agrees with the plane', () {
    final r = ViewGeometry.ray(const Offset(120, 520), size, 5, 7, 1.5);
    final hit = ViewGeometry.hitTerrain(r, (_, __) => 0.0)!;
    final plane = ViewGeometry.onPlane(const Offset(120, 520), size, 5, 7, 1.5)!;
    expect(hit.x, closeTo(plane.dx, 1e-3));
    expect(hit.z, closeTo(plane.dy, 1e-3));
    expect(hit.y, closeTo(0, 1e-3));
  });

  test('a ray stops on a raised plateau in front of the plane point', () {
    final r = ViewGeometry.ray(const Offset(200, 400), size, 0, 0, 1);
    double h(double x, double z) => (x.abs() < 3 && z.abs() < 3) ? 2.0 : 0.0;
    final hit = ViewGeometry.hitTerrain(r, h)!;
    expect(hit.y, closeTo(2.0, 0.02));
    // Hit the plateau top before the ground point (the eye is at +z, so z is larger).
    expect(hit.z, greaterThan(0));
    expect(hit.z, lessThan(3.1));
  });

  test('a ray that points up finds nothing', () {
    final r = MapRay(vm.Vector3(0, 5, 0), vm.Vector3(0, 0.3, -1).normalized());
    expect(ViewGeometry.hitTerrain(r, (_, __) => 0.0), isNull);
    expect(r.tAtHeight(0), isNull);
  });

  test('zoom is clamped and the eye stays above the highest ground', () {
    expect(ViewGeometry.clampZoom(100), ViewGeometry.maxZoom);
    expect(ViewGeometry.clampZoom(0.001), ViewGeometry.minZoom);
    expect(ViewGeometry.clampZoom(double.nan), 1);
    final eye = ViewGeometry.eye(0, 0, ViewGeometry.maxZoom);
    expect(eye.y, greaterThan(3.5));
    expect(ViewGeometry.distanceFor(2), 12);
  });

  test('view radius grows when zooming out', () {
    expect(ViewGeometry.viewRadius(0.5), greaterThan(ViewGeometry.viewRadius(1)));
    expect(ViewGeometry.viewRadius(3.6), greaterThanOrEqualTo(28));
  });

  test('pan delta: the ground follows the finger', () {
    final g = ViewGeometry.groundDelta(const Offset(200, 400), const Offset(40, 0), size, 1);
    // A finger moving right moves the ground to the right of the screen (+x, -z).
    expect(g.dx, greaterThan(0));
    expect(g.dy, closeTo(-g.dx, 1e-4));
    // A finger moving down moves the ground towards the viewer (+x, +z).
    final v = ViewGeometry.groundDelta(const Offset(200, 400), const Offset(0, 40), size, 1);
    expect(v.dy, greaterThan(0));
    expect(v.dx, closeTo(v.dy, 1e-4));
    // Closer in, the same finger move covers less ground.
    final near = ViewGeometry.groundDelta(const Offset(200, 400), const Offset(40, 0), size, 2);
    expect(near.dx, closeTo(g.dx / 2, 1e-4));
  });

  test('the centre is the middle of the free area', () {
    const insets = EdgeInsets.only(bottom: 200);
    expect(ViewGeometry.freeCenter(size, insets), const Offset(200, 300));
    final off = ViewGeometry.aimOffset(size, insets, 1);
    // The camera aims at a point nearer the viewer than the centre tile (the
    // tile sits higher on the screen, in the free part).
    expect(off.dx, closeTo(off.dy, 1e-4)); // straight down the screen
    expect(off.dy, greaterThan(0));
    expect(ViewGeometry.aimOffset(size, EdgeInsets.zero, 1), Offset.zero);
    // The centre tile really appears at the free centre.
    final p = ViewGeometry.onPlane(const Offset(200, 300), size, 0 + off.dx, 0 + off.dy, 1)!;
    expect(p.dx, closeTo(0, 1e-4));
    expect(p.dy, closeTo(0, 1e-4));
  });

  test('the pitch is about 42 degrees', () {
    expect(ViewGeometry.pitch, closeTo(42 * math.pi / 180, 1e-9));
  });
}
