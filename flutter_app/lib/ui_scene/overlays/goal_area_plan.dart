import 'package:flutter/foundation.dart' show listEquals;
import 'package:game_core/game_core.dart';

import 'ground_shapes.dart';
import 'overlay_plan.dart';
import 'overlay_style.dart';

/// A gold line round the ground of the open goals, along the outer edges of its tiles (as on the classic map).
class GoalAreaPlan extends OverlayPlan {
  final List<Area> areas;

  const GoalAreaPlan(this.areas);

  static GoalAreaPlan? of(List<Area> areas) => areas.isEmpty ? null : GoalAreaPlan(areas);

  @override
  bool operator ==(Object other) => other is GoalAreaPlan && listEquals(other.areas, areas);

  @override
  int get hashCode => Object.hashAll(areas);

  @override
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    for (final a in areas) {
      final sides = [
        for (var x = a.left; x <= a.right; x++) ...[edgeSegment(x, a.top, 0, -1), edgeSegment(x, a.bottom, 0, 1)],
        for (var y = a.top; y <= a.bottom; y++) ...[edgeSegment(a.left, y, -1, 0), edgeSegment(a.right, y, 1, 0)],
      ];
      for (final (x0, z0, x1, z1) in sides) {
        GroundShapes.ribbon(out, h, [(x0, z0), (x1, z1)], 0.16, OverlayStyle.c(0xFF000000, 0.55), lift: 0.05);
        GroundShapes.ribbon(out, h, [(x0, z0), (x1, z1)], 0.08, OverlayStyle.c(0xFFE3C27E, 1), lift: 0.07);
      }
      yield null;
    }
  }
}
