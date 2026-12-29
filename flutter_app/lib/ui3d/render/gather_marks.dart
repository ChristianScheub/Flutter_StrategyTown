import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../hud/hud_style.dart';
import '../input/tap_resolver.dart';
import 'scene.dart';
import 'troop_badge.dart';

/// The "+" and the tick over my units while a group is gathered: on a tile
/// with a "+" a tap adds its units, on one with a tick it takes them out again.
/// The tile itself is the thing to tap; the mark is a second, larger place to
/// hit it (48 dp round).
abstract final class GatherMarks {
  /// Radius of the drawn disc and of the place that takes a tap, on screen.
  static const double radius = 12;
  static const double touch = 24;

  /// The centre of the mark over the tile with the ground point [ground], both
  /// in base coordinates: just above the count of the units there.
  static Offset centre(Offset ground, double zoom) {
    final z = zoom <= 0 ? 1.0 : zoom;
    return ground.translate(0, -SceneLayout.unitHeight - 3 - (TroopBadge.screenHeight(z) + radius * 0.7) / z);
  }

  /// The same on a map that projects its own points: the mark's centre from
  /// the point on screen where the count of the units would stand.
  static Offset above(Offset count, double zoom) => count.translate(0, -TroopBadge.screenHeight(zoom) - radius * 0.7);

  /// The tile whose mark a tap hit, of [marks] (each the way from the tap to a
  /// mark on screen, and its tile): the nearest [within] reach, else null.
  static T? hit<T>(Iterable<(Offset, T)> marks, {double within = touch}) {
    T? best;
    var near = within;
    for (final (way, tile) in marks) {
      if (way.distance <= near) {
        near = way.distance;
        best = tile;
      }
    }
    return best;
  }

  /// How far from a mark's centre a tap still means it, when without the mark it would reach [under]; 0: not at all. A
  /// mark is drawn over the tile behind its own: a target there, a thing of someone else's and a ship of one's own (it
  /// boards) keep their tap, and over empty [ground] the marked units could go to only the drawn disc counts, so that the
  /// middle of that tile still takes them there. Everywhere else it is the whole [touch] round (48 dp).
  static double within(MapTap? under,
      {required Iterable<Position> marked,
      required Iterable<Position> targets,
      required List<Unit> units,
      required List<Building> buildings,
      required TileType Function(Position p) ground,
      List<Unit>? enemyUnits,
      List<Building>? enemyBuildings}) {
    final p = switch (under) {
      TapTile(:final position) || ChooseAt(:final position) => position,
      TapUnit(:final id) => units.where((u) => u.id == id).firstOrNull?.position,
      // (a building of one's own, or nothing: the mark lies on top of it)
      TapBuilding() || null => null,
    };
    // (on another tile with a mark: the mark on top wins)
    if (p == null || marked.contains(p)) return touch;
    if (targets.contains(p) ||
        (enemyUnits?.any((u) => u.position == p) ?? false) ||
        (enemyBuildings?.any((b) => b.position == p) ?? false) ||
        units.any((u) => u.position == p && u.isNaval)) {
      return 0;
    }
    if (units.any((u) => u.position == p) || buildings.any((b) => b.position == p)) return touch;
    final onLand = units.any((u) => u.isCombatUnit && !u.isNaval && marked.contains(u.position));
    final type = ground(p);
    final open = onLand ? type != TileType.water && type != TileType.mountain : type == TileType.water;
    return open ? radius + 2 : touch;
  }

  /// Draws the mark at [at] (base coordinates) at [zoom]: a gold ring with a
  /// plus, or a gold disc with a tick.
  static void paint(Canvas canvas, Offset at, double zoom, {required bool added}) {
    final k = 1 / (zoom <= 0 ? 1.0 : zoom);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(k);
    canvas.drawCircle(const Offset(0, 1), radius + 1.5, Paint()..color = const Color(0x80000000));
    canvas.drawCircle(Offset.zero, radius, Paint()..color = added ? HudStyle.gold : const Color(0xFF151C28));
    canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = added ? const Color(0xFF151C28) : HudStyle.gold);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = added ? const Color(0xFF151C28) : HudStyle.gold;
    if (added) {
      canvas.drawPath(
          Path()
            ..moveTo(-5.5, 0.5)
            ..lineTo(-1.5, 4.5)
            ..lineTo(6, -3.5),
          line);
    } else {
      canvas.drawLine(const Offset(-6, 0), const Offset(6, 0), line);
      canvas.drawLine(const Offset(0, -6), const Offset(0, 6), line);
    }
    canvas.restore();
  }
}
