import 'package:flutter/foundation.dart' show listEquals;
import 'package:game_core/game_core.dart';

import 'ground_shapes.dart';
import 'overlay_plan.dart';
import 'overlay_style.dart';

/// A broad, light, dashed line round the ground of the open goals, along the outer edges of its tiles (as on the classic
/// map), so that it is not taken for the border of a land.
class GoalAreaPlan extends OverlayPlan {
  final List<Area> areas;

  const GoalAreaPlan(this.areas);

  static GoalAreaPlan? of(List<Area> areas) => areas.isEmpty ? null : GoalAreaPlan(areas);

  // (an Area has no equality of its own)
  static List<(int, int, int, int)> _sides(List<Area> areas) => [for (final a in areas) (a.left, a.top, a.right, a.bottom)];

  @override
  bool operator ==(Object other) => other is GoalAreaPlan && listEquals(_sides(other.areas), _sides(areas));

  @override
  int get hashCode => Object.hashAll(_sides(areas));

  @override
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    for (final a in areas) {
      final sides = [
        for (var x = a.left; x <= a.right; x++) ...[edgeSegment(x, a.top, 0, -1), edgeSegment(x, a.bottom, 0, 1)],
        for (var y = a.top; y <= a.bottom; y++) ...[edgeSegment(a.left, y, -1, 0), edgeSegment(a.right, y, 1, 0)],
      ];
      for (final (x0, z0, x1, z1) in sides) {
        // One dash in the middle of each side of a tile.
        (double, double) at(double t) => (x0 + (x1 - x0) * t, z0 + (z1 - z0) * t);
        GroundShapes.ribbon(out, h, [at(0.17), at(0.83)], 0.3, OverlayStyle.c(0xFF000000, 0.9), lift: 0.08);
        GroundShapes.ribbon(out, h, [at(0.22), at(0.78)], 0.17, OverlayStyle.c(0xFFFFF6DC, 1), lift: 0.1);
      }
      yield null;
    }
  }
}
