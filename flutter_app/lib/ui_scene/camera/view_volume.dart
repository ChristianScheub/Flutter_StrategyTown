import 'dart:math' as math;

import 'package:vector_math/vector_math.dart' as vm;

import 'view_geometry.dart';

/// What the camera has on the screen, as a test for things that move by themselves: only those on the screen keep the
/// map at its idle frame rate (see `FramePacer`). The whole view counts, also what lies under the translucent HUD.
class ViewVolume {
  final vm.Vector3 eye;

  /// Width of the view divided by its height.
  final double aspect;

  ViewVolume({required this.eye, required this.aspect});

  static final vm.Vector3 _forward = ViewGeometry.forward, _right = ViewGeometry.right, _up = ViewGeometry.up;
  static final double _tanY = math.tan(ViewGeometry.fovY / 2);

  /// Whether a ball of [radius] around the world point ([x], [y], [z]) reaches into the view. Errs towards yes: near a
  /// corner it may say so for a ball just outside.
  bool sees(double x, double y, double z, double radius) {
    final dx = x - eye.x, dy = y - eye.y, dz = z - eye.z;
    final depth = dx * _forward.x + dy * _forward.y + dz * _forward.z;
    if (depth < -radius) return false;
    final across = dx * _right.x + dy * _right.y + dz * _right.z;
    final above = dx * _up.x + dy * _up.y + dz * _up.z;
    final tanX = _tanY * aspect;
    return across.abs() - depth * tanX <= radius * math.sqrt(1 + tanX * tanX) &&
        above.abs() - depth * _tanY <= radius * math.sqrt(1 + _tanY * _tanY);
  }
}
