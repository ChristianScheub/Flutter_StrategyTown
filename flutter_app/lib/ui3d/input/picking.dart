import 'dart:ui';

import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import '../render/terrain_field.dart';

/// Finds the tile drawn at a point of the screen, heights included.
class TilePicker {
  TilePicker._();

  /// The tile whose surface is drawn at [base] (a point in base pixels).
  ///
  /// The point is first dropped onto the ground plane; raised tiles in front
  /// of that ground tile can cover it, so those are tested too and the front
  /// most hit wins (the same tile the painter's algorithm draws last).
  static Position pick(Offset base, TerrainField field) {
    final (wx, wy) = IsoProjection.toWorld(base);
    final gx = wx.floor(), gy = wy.floor();
    // A surface z high is drawn z * heightPx higher, which is a tile that
    // lies that much further in front (larger x + y).
    final reach = (TerrainField.maxHeight * IsoProjection.heightPx / IsoProjection.halfH / 2).ceil() + 1;
    Position? best;
    var bestDepth = -1 << 30;
    for (var y = gy - 1; y <= gy + reach; y++) {
      for (var x = gx - 1; x <= gx + reach; x++) {
        final depth = x + y;
        if (depth < bestDepth) continue;
        if (_hits(base, field.surface(x, y))) {
          if (depth > bestDepth || (best != null && y > best.y)) {
            best = Position(x: x, y: y);
            bestDepth = depth;
          }
        }
      }
    }
    return best ?? Position(x: gx, y: gy);
  }

  /// Whether [p] lies on the drawn surface of [s].
  static bool _hits(Offset p, TileSurface s) {
    final x = s.x.toDouble(), y = s.y.toDouble();
    final c = IsoProjection.toBase(x + 0.5, y + 0.5, s.center);
    final n = IsoProjection.toBase(x, y, s.north);
    final e = IsoProjection.toBase(x + 1, y, s.east);
    final so = IsoProjection.toBase(x + 1, y + 1, s.south);
    final w = IsoProjection.toBase(x, y + 1, s.west);
    return _inTriangle(p, n, e, c) ||
        _inTriangle(p, e, so, c) ||
        _inTriangle(p, so, w, c) ||
        _inTriangle(p, w, n, c);
  }

  static bool _inTriangle(Offset p, Offset a, Offset b, Offset c) {
    double side(Offset p1, Offset p2, Offset p3) =>
        (p1.dx - p3.dx) * (p2.dy - p3.dy) - (p2.dx - p3.dx) * (p1.dy - p3.dy);
    final d1 = side(p, a, b), d2 = side(p, b, c), d3 = side(p, c, a);
    final neg = d1 < 0 || d2 < 0 || d3 < 0;
    final pos = d1 > 0 || d2 > 0 || d3 > 0;
    return !(neg && pos);
  }
}
