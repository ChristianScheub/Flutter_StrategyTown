import 'package:flutter/foundation.dart' show mapEquals, setEquals;
import 'package:game_core/game_core.dart';

import '../../ui3d/render/defense_view.dart';
import '../../ui3d/render/reach_style.dart';
import 'ground_shapes.dart';
import 'overlay_plan.dart';
import 'overlay_style.dart';

/// The defence view on the ground: the reaches of towers, air defence and radar
/// (the looks of [ReachStyle]) and the move tiles that lie in reach of an enemy
/// tower (an amber frame and fill). The damage numbers are not drawn.
class DefensePlan extends OverlayPlan {
  /// The reaches joined per side and kind.
  final List<ReachArea> areas;

  /// Move tiles in reach of an enemy tower -> the most one shot takes there.
  final Map<Position, int> danger;

  /// The enemy's areas keep only their edges.
  final bool enemyOutlineOnly;

  const DefensePlan({this.areas = const [], this.danger = const {}, this.enemyOutlineOnly = false});

  bool get isEmpty => areas.isEmpty && danger.isEmpty;

  /// Null when there is nothing to draw.
  static DefensePlan? of(DefenseView? view) {
    if (view == null || view.isEmpty) return null;
    return DefensePlan(areas: view.areas, danger: Map.of(view.danger), enemyOutlineOnly: view.enemyOutlineOnly);
  }

  static bool _sameArea(ReachArea a, ReachArea b) => a.kind == b.kind && a.enemy == b.enemy && setEquals(a.tiles, b.tiles);

  @override
  bool operator ==(Object other) =>
      other is DefensePlan &&
      other.enemyOutlineOnly == enemyOutlineOnly &&
      other.areas.length == areas.length &&
      [for (var i = 0; i < areas.length; i++) _sameArea(areas[i], other.areas[i])].every((same) => same) &&
      mapEquals(other.danger, danger);

  @override
  int get hashCode => Object.hash(areas.fold<int>(0, (n, a) => n + a.tiles.length), danger.length, enemyOutlineOnly);

  static OverlayColor _c(int argb, double alpha) => OverlayStyle.c(argb, alpha);

  @override
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    var n = 0;
    for (final a in areas) {
      var argb = ReachStyle.argb(a.kind, a.enemy);
      if (argb == ReachStyle.ownRadarArgb) argb = ReachStyle.ownRadarLitArgb;
      final lift = 0.02 + 0.004 * a.kind.index + (a.enemy ? 0.012 : 0);
      if (a.kind != ReachKind.radar && !(a.enemy && enemyOutlineOnly)) {
        for (final p in capTiles(a.tiles)) {
          if (a.kind == ReachKind.air) {
            _hatch(out, h, p, a.enemy, _c(argb, 0.75), lift);
          } else {
            GroundShapes.tile(out, h, p.x, p.y, _c(argb, a.enemy ? 0.14 : 0.24), lift: lift);
            if (a.enemy) {
              for (final (dx, dz) in const [(-0.25, -0.25), (0.25, -0.25), (-0.25, 0.25), (0.25, 0.25)]) {
                GroundShapes.disc(out, h, p.x + dx, p.y + dz, 0.05, _c(argb, 1), lift: lift + 0.004, segments: 6);
              }
            }
          }
          if (++n % 40 == 0) yield null;
        }
      }
      final rim = rimSegments(a.tiles);
      if (a.kind == ReachKind.radar) {
        for (final (x0, z0, x1, z1) in rim) {
          for (final f in const [0.25, 0.75]) {
            final x = x0 + (x1 - x0) * f, z = z0 + (z1 - z0) * f;
            if (a.enemy) {
              _diamond(out, h, x, z, 0.11, _c(ReachStyle.darkArgb, 1), lift + 0.02);
              _diamond(out, h, x, z, 0.07, _c(argb, 1), lift + 0.028);
            } else {
              GroundShapes.disc(out, h, x, z, 0.11, _c(ReachStyle.darkArgb, 1), lift: lift + 0.02, segments: 10);
              GroundShapes.disc(out, h, x, z, 0.07, _c(argb, 1), lift: lift + 0.028, segments: 10);
            }
          }
          if (++n % 25 == 0) yield null;
        }
      } else {
        // In pieces: the edge of a great many reaches is too much for one step.
        for (var from = 0; from < rim.length; from += 100) {
          final piece = rim.sublist(from, from + 100 < rim.length ? from + 100 : rim.length);
          GroundShapes.edges(out, h, piece, a.enemy ? 0.17 : 0.11, _c(ReachStyle.darkArgb, a.enemy ? 1 : 0.5), lift: lift + 0.01);
          GroundShapes.edges(out, h, piece, a.enemy ? 0.07 : 0.055, _c(argb, 1), lift: lift + 0.018);
          yield null;
        }
      }
      yield null;
    }
    for (final p in capTiles(danger.keys)) {
      GroundShapes.tile(out, h, p.x, p.y, OverlayStyle.c(OverlayStyle.towerFire, 0.3), inset: 0.16, lift: 0.05);
      GroundShapes.tileOutline(out, h, p.x, p.y, 0.05, OverlayStyle.c(OverlayStyle.towerFire, 0.9), inset: 0.16, lift: 0.06);
      if (++n % 25 == 0) yield null;
    }
  }

  /// Three strokes across the tile [p], along one side of it (the map looks at
  /// the tiles corner first, so they show diagonal); they join up with the
  /// strokes of the next tile. One's own run one way, the enemy's the other.
  static void _hatch(ShapeBuffer out, HeightFn h, Position p, bool enemy, OverlayColor color, double lift) {
    for (final d in const [-1 / 3, 0.0, 1 / 3]) {
      final line = enemy
          ? [(p.x - 0.5, p.y + d), (p.x + 0.5, p.y + d)]
          : [(p.x + d, p.y - 0.5), (p.x + d, p.y + 0.5)];
      GroundShapes.ribbon(out, h, line, 0.045, color, lift: lift);
    }
  }

  /// A diamond as seen on the map: a square along the sides of the tiles.
  static void _diamond(ShapeBuffer out, HeightFn h, double x, double z, double r, OverlayColor color, double lift) {
    final base = out.begin(4);
    for (final (dx, dz) in const [(-1, -1), (-1, 1), (1, 1), (1, -1)]) {
      final wx = x + dx * r, wz = z + dz * r;
      out.vertex(wx, h(wx, wz) + lift, wz, color);
    }
    out.tri(base, base + 1, base + 2);
    out.tri(base, base + 2, base + 3);
  }
}
