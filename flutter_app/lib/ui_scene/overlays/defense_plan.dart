import 'package:flutter/foundation.dart' show mapEquals, setEquals;
import 'package:game_core/game_core.dart';

import '../../ui3d/render/defense_view.dart' show DefenseView;
import 'ground_shapes.dart';
import 'overlay_plan.dart';
import 'overlay_style.dart';

/// The defence view on the ground: the tiles the shown towers reach (a light fill
/// and a solid edge) and the move tiles that lie in reach of an enemy tower (an
/// amber frame and fill). The damage numbers are not drawn.
class DefensePlan extends OverlayPlan {
  /// The tiles reached by the towers.
  final Set<Position> reach;

  /// Move tiles in reach of an enemy tower -> the most one shot takes there.
  final Map<Position, int> danger;

  const DefensePlan({this.reach = const {}, this.danger = const {}});

  bool get isEmpty => reach.isEmpty && danger.isEmpty;

  /// Null when there is nothing to draw.
  static DefensePlan? of(DefenseView? view) {
    if (view == null || view.isEmpty) return null;
    return DefensePlan(
      reach: {for (final r in view.rings) ...r.tiles},
      danger: Map.of(view.danger),
    );
  }

  @override
  bool operator ==(Object other) => other is DefensePlan && setEquals(other.reach, reach) && mapEquals(other.danger, danger);

  @override
  int get hashCode => Object.hash(reach.length, danger.length);

  @override
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    var n = 0;
    for (final p in capTiles(reach)) {
      GroundShapes.tile(out, h, p.x, p.y, OverlayStyle.c(OverlayStyle.ownColor, 0.22), lift: 0.02);
      if (++n % 40 == 0) yield null;
    }
    if (reach.isNotEmpty) {
      final rim = rimSegments(reach);
      GroundShapes.edges(out, h, rim, 0.15, OverlayStyle.c(OverlayStyle.shadow, 0.5), lift: 0.03);
      GroundShapes.edges(out, h, rim, 0.08, OverlayStyle.c(OverlayStyle.ownColor, 1), lift: 0.04);
      yield null;
    }
    for (final p in capTiles(danger.keys)) {
      GroundShapes.tile(out, h, p.x, p.y, OverlayStyle.c(OverlayStyle.towerFire, 0.3), inset: 0.16, lift: 0.05);
      GroundShapes.tileOutline(out, h, p.x, p.y, 0.05, OverlayStyle.c(OverlayStyle.towerFire, 0.9), inset: 0.16, lift: 0.06);
      if (++n % 25 == 0) yield null;
    }
  }
}
