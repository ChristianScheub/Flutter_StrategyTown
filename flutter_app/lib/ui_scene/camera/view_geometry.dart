import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'package:flutter/widgets.dart' show EdgeInsets;
import 'package:vector_math/vector_math.dart' as vm;

/// A ray in world space.
class MapRay {
  final vm.Vector3 origin;
  final vm.Vector3 direction;
  const MapRay(this.origin, this.direction);

  vm.Vector3 at(double t) => origin + direction * t;

  /// The parameter where the ray is at height [y]; null if it never gets there
  /// (parallel, or the plane lies behind the origin).
  double? tAtHeight(double y) {
    if (direction.y.abs() < 1e-9) return null;
    final t = (y - origin.y) / direction.y;
    return t >= 0 ? t : null;
  }
}

/// The geometry of the map view (pure, no engine): a perspective camera that
/// looks down at a point of the ground with a fixed pitch and yaw. World: one
/// tile is one unit, tile (x, y) has its centre at x = x, z = y, +y is up. The
/// camera stands at +z of the point it looks at.
class ViewGeometry {
  ViewGeometry._();

  /// How steep the camera looks down (radians), as in stage 1.
  static const double pitch = 42 * math.pi / 180;

  /// Vertical field of view (radians).
  static const double fovY = 32 * math.pi / 180;

  /// Distance from the eye to the look-at point at zoom 1.
  static const double baseDistance = 24;

  /// Closest and furthest zoom. At the closest the eye still stands above the
  /// highest ground (about 3.4 units); the furthest still shows a small area.
  static const double minZoom = 0.45;
  static const double maxZoom = 3.6;

  /// The highest the ground can be (a safe bound for ray stepping).
  static const double maxGround = 4.0;

  /// Lower than any ground (the sea bed).
  static const double minGround = -1.0;

  static double clampZoom(double zoom) {
    if (zoom.isNaN) return 1;
    return zoom.clamp(minZoom, maxZoom).toDouble();
  }

  static double distanceFor(double zoom) => baseDistance / clampZoom(zoom);

  /// How many tiles from the centre to the edge of the view (what layers keep).
  static double viewRadius(double zoom) => math.max(28.0, 1.7 * distanceFor(zoom));

  static vm.Vector3 eye(double lookX, double lookZ, double zoom) {
    final d = distanceFor(zoom);
    return vm.Vector3(lookX, math.sin(pitch) * d, lookZ + math.cos(pitch) * d);
  }

  /// The ray through [screen] (pixels in a view of [size]) for a camera that
  /// looks at the ground point ([lookX], [lookZ]) at height 0.
  static MapRay ray(Offset screen, Size size, double lookX, double lookZ, double zoom) {
    final nx = (screen.dx / size.width) * 2 - 1;
    final ny = 1 - (screen.dy / size.height) * 2;
    final tanH = math.tan(fovY / 2);
    final aspect = size.width / size.height;
    final forward = vm.Vector3(0, -math.sin(pitch), -math.cos(pitch));
    final right = vm.Vector3(1, 0, 0);
    final up = vm.Vector3(0, math.cos(pitch), -math.sin(pitch));
    final dir = (forward + right * (nx * tanH * aspect) + up * (ny * tanH))..normalize();
    return MapRay(eye(lookX, lookZ, zoom), dir);
  }

  /// Where the world point [p] is on a screen of [size], the other way round from [ray]; null behind the camera.
  static Offset? project(vm.Vector3 p, Size size, double lookX, double lookZ, double zoom) {
    final v = p - eye(lookX, lookZ, zoom);
    final depth = -v.y * math.sin(pitch) - v.z * math.cos(pitch);
    if (depth <= 0.1) return null;
    final tanH = math.tan(fovY / 2);
    final nx = v.x / (depth * tanH * size.width / size.height);
    final ny = (v.y * math.cos(pitch) - v.z * math.sin(pitch)) / (depth * tanH);
    return Offset((nx + 1) / 2 * size.width, (1 - ny) / 2 * size.height);
  }

  /// The ground point (x, z) on the plane at height [planeY] under [screen];
  /// null above the horizon.
  static Offset? onPlane(Offset screen, Size size, double lookX, double lookZ, double zoom, [double planeY = 0]) {
    final r = ray(screen, size, lookX, lookZ, zoom);
    final t = r.tAtHeight(planeY);
    if (t == null) return null;
    final p = r.at(t);
    return Offset(p.x, p.z);
  }

  /// Where the ray meets the ground of [height] (x, z -> y): the first point
  /// where it is at or below the ground, found by stepping along the ray and
  /// bisecting. Null if it never gets below (the sky).
  static vm.Vector3? hitTerrain(MapRay ray, double Function(double x, double z) height,
      {double step = 0.25, double maxDistance = 600}) {
    final t0 = ray.tAtHeight(maxGround) ?? 0;
    final tEnd = math.min(ray.tAtHeight(minGround) ?? maxDistance, maxDistance);
    if (ray.direction.y >= 0) return null;
    bool below(double t) {
      final p = ray.at(t);
      return p.y <= height(p.x, p.z);
    }

    var lo = t0;
    if (below(lo)) return ray.at(lo);
    var hi = lo;
    while (hi < tEnd) {
      lo = hi;
      hi = math.min(hi + step, tEnd);
      if (below(hi)) {
        for (var i = 0; i < 24; i++) {
          final mid = (lo + hi) / 2;
          if (below(mid)) {
            hi = mid;
          } else {
            lo = mid;
          }
        }
        return ray.at(hi);
      }
    }
    return null;
  }

  /// The screen point where the middle of the free area is: the view minus the
  /// HUD [insets].
  static Offset freeCenter(Size size, EdgeInsets insets) => Offset(
        (insets.left + size.width - insets.right) / 2,
        (insets.top + size.height - insets.bottom) / 2,
      );

  /// How far the point the camera aims at lies from the centre tile so that
  /// the centre tile appears in the middle of the free area ([insets]).
  static Offset aimOffset(Size size, EdgeInsets insets, double zoom) {
    final middle = Offset(size.width / 2, size.height / 2);
    final free = freeCenter(size, insets);
    final a = onPlane(middle, size, 0, 0, zoom);
    final b = onPlane(free, size, 0, 0, zoom);
    if (a == null || b == null) return Offset.zero;
    return a - b;
  }

  /// How the ground moves for a finger moving by [delta] at [at]: the world
  /// offset (x, z) to subtract from the centre so the ground follows the finger.
  static Offset groundDelta(Offset at, Offset delta, Size size, double zoom) {
    final a = onPlane(at, size, 0, 0, zoom);
    final b = onPlane(at + delta, size, 0, 0, zoom);
    if (a == null || b == null) return Offset.zero;
    return b - a;
  }
}
