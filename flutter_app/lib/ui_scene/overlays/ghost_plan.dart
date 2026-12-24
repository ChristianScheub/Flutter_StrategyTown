import 'package:flutter/foundation.dart' show listEquals;
import 'package:game_core/game_core.dart';

import '../../ui3d/plan/wall_plan.dart' show PlanSpot;
import '../../ui3d/plan/wall_plan_draft.dart' show WallPlanView;
import '../../ui3d/render/scene_painter.dart' show PlacementGhost;
import 'ground_shapes.dart';
import 'overlay_plan.dart';
import 'overlay_style.dart';

/// Stand-ins for what is being placed: the building the player is about to put
/// somewhere (a see-through box on a green or red tile), the buildings architects
/// have planned (gold) and the wall plan (frames on its tiles, a see-through
/// block on each wall still to build, the next one in gold). The numbers of the
/// build order are not drawn.
class GhostPlan extends OverlayPlan {
  final PlacementGhost? ghost;
  final List<PlacementGhost> planned;
  final WallPlanView? wall;

  const GhostPlan({this.ghost, this.planned = const [], this.wall});

  bool get isEmpty => ghost == null && planned.isEmpty && (wall == null || wall!.tiles.isEmpty);

  /// Null when there is nothing to draw.
  static GhostPlan? of(PlacementGhost? ghost, List<PlacementGhost> planned, WallPlanView? wall) {
    final plan = GhostPlan(
        ghost: ghost,
        planned: [
          ...planned,
          // The blueprint's buildings stand like the autopilot's planned ones.
          for (final (type, at) in [...?wall?.buildings, ...?wall?.cityJobs]) PlacementGhost(type, at, ok: true),
        ],
        wall: wall);
    return plan.isEmpty ? null : plan;
  }

  @override
  bool operator ==(Object other) =>
      other is GhostPlan && other.ghost == ghost && other.wall == wall && listEquals(other.planned, planned);

  @override
  int get hashCode => Object.hash(ghost, Object.hashAll(planned), wall);

  /// How tall the stand-in box of a building is (the footprint is one tile).
  static double heightOf(BuildingType type) => switch (type) {
        BuildingType.wall || BuildingType.dam => 0.5,
        BuildingType.cityCenter || BuildingType.fortress => 1.1,
        BuildingType.defensiveTower || BuildingType.flakTower || BuildingType.lighthouse => 1.4,
        _ => 0.8,
      };

  void _frame(ShapeBuffer out, HeightFn h, Position p, int color, double fill, double line,
      {double inset = 0.06, double lineWidth = 0.07}) {
    GroundShapes.tile(out, h, p.x, p.y, OverlayStyle.c(color, fill), inset: inset, lift: 0.04);
    GroundShapes.tileOutline(out, h, p.x, p.y, lineWidth + 0.06, OverlayStyle.c(OverlayStyle.shadow, 0.4), inset: inset, lift: 0.045);
    GroundShapes.tileOutline(out, h, p.x, p.y, lineWidth, OverlayStyle.c(color, line), inset: inset, lift: 0.055);
  }

  @override
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    final w = wall;
    if (w != null) {
      for (final t in w.tiles) {
        final next = t.at == w.next;
        final (color, solid) = switch (t.spot) {
          PlanSpot.wall => (next ? OverlayStyle.selection : OverlayStyle.planGhost, true),
          PlanSpot.built => (null, false),
          PlanSpot.barrier => (OverlayStyle.planBlue, true),
          PlanSpot.gate => (OverlayStyle.planGold, false),
          PlanSpot.blocked => (OverlayStyle.planRed, true),
        };
        if (color == null) continue;
        _frame(out, h, t.at, color, solid ? (next ? 0.3 : 0.14) : 0.0, t.spot == PlanSpot.wall && !next && !w.draft ? 0.7 : 0.95,
            inset: 0.07, lineWidth: next ? 0.09 : 0.06);
        if (t.spot == PlanSpot.wall) {
          GroundShapes.box(out, h, t.at.x.toDouble(), t.at.y.toDouble(), 0.8, 0.6, 0.8,
              OverlayStyle.c(next ? OverlayStyle.selection : 0xFFB4CCEE, next ? 0.6 : (w.draft ? 0.5 : 0.38)));
        }
        yield null;
      }
    }
    for (final g in planned) {
      _frame(out, h, g.at, OverlayStyle.selection, 0.2, 0.95, inset: 0.1);
      GroundShapes.box(out, h, g.at.x.toDouble(), g.at.y.toDouble(), 0.7, heightOf(g.type), 0.7,
          OverlayStyle.c(OverlayStyle.ownColor, 0.5));
      yield null;
    }
    final g = ghost;
    if (g != null) {
      final color = g.ok ? OverlayStyle.good : OverlayStyle.bad;
      _frame(out, h, g.at, color, 0.22, 0.9, inset: 0.04);
      // What a tower or a fortress would claim: a dashed ring round the tiles of its diamond.
      final (tier, reach) = TerritorySource.claimFor(g.type);
      if (g.ok && tier == SourceTier.fortification) {
        final ring = rimSegments(diamondTiles(g.at, reach));
        GroundShapes.edges(out, h, ring, 0.12, OverlayStyle.c(OverlayStyle.shadow, 0.4), dashed: true, lift: 0.03);
        GroundShapes.edges(out, h, ring, 0.07, OverlayStyle.c(color, 0.9), dashed: true, lift: 0.04);
      }
      GroundShapes.box(out, h, g.at.x.toDouble(), g.at.y.toDouble(), 0.7, heightOf(g.type), 0.7,
          OverlayStyle.c(g.ok ? OverlayStyle.ownColor : OverlayStyle.bad, g.ok ? 0.65 : 0.5));
      yield null;
    }
  }
}
