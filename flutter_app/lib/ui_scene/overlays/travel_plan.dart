import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:game_core/game_core.dart';

import '../../services/auto_harvest/auto_travel_service.dart' show TravelRoute;
import '../../widgets/explore_marks.dart' show ExploreMark;
import 'ground_shapes.dart';
import 'overlay_plan.dart';
import 'overlay_style.dart';

/// The planned way of one travelling unit: the points it walks along (its own
/// tile first) and which of them are the ends of a turn (the last is the goal).
class RouteLine {
  final List<Position> points;
  final List<int> stops;
  const RouteLine(this.points, this.stops);

  @override
  bool operator ==(Object other) => other is RouteLine && listEquals(other.points, points) && listEquals(other.stops, stops);

  @override
  int get hashCode => Object.hash(Object.hashAll(points), Object.hashAll(stops));
}

/// Travel on the map: a flag on every destination, the planned way of each
/// travelling unit (a line with a dot at the end of each turn) and, for exploring
/// units, a dashed line to a flag on their goal. Turn numbers are not drawn.
class TravelPlan extends OverlayPlan {
  final Set<Position> flags;
  final List<RouteLine> routes;
  final List<(Position, Position)> explores;

  const TravelPlan({this.flags = const {}, this.routes = const [], this.explores = const []});

  bool get isEmpty => flags.isEmpty && routes.isEmpty && explores.isEmpty;

  /// The plan for the given inputs (null: nothing to draw). A route whose unit is
  /// not among [units] is left out, as on the classic map.
  static TravelPlan? from({
    required Iterable<Position> destinations,
    required Iterable<TravelRoute> routes,
    required Iterable<Unit> units,
    required Iterable<ExploreMark> exploreMarks,
    List<Position> path = const [],
  }) {
    final lines = <RouteLine>[];
    for (final r in routes) {
      final unit = units.where((u) => u.id == r.unitId).firstOrNull;
      if (unit == null || r.tiles.isEmpty) continue;
      lines.add(RouteLine([unit.position, ...r.tiles], [for (final e in r.turnEnds) e + 1]));
    }
    // The way from a building to its rally point: a line without turn stops.
    if (path.length > 1) lines.add(RouteLine(path, const []));
    final plan = TravelPlan(
      flags: destinations.toSet(),
      routes: lines,
      explores: [for (final m in exploreMarks) (m.from, m.target)],
    );
    return plan.isEmpty ? null : plan;
  }

  @override
  bool operator ==(Object other) =>
      other is TravelPlan &&
      setEquals(other.flags, flags) &&
      listEquals(other.routes, routes) &&
      listEquals(other.explores, explores);

  @override
  int get hashCode => Object.hash(Object.hashAll(flags), Object.hashAll(routes), Object.hashAll(explores));

  static List<(double, double)> _xz(Iterable<Position> p) => [for (final q in p) (q.x.toDouble(), q.y.toDouble())];

  @override
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    final shadow = OverlayStyle.c(OverlayStyle.shadow, 0.45);
    final gold = OverlayStyle.c(OverlayStyle.routeLine, 0.95);
    for (final r in routes) {
      final pts = _xz(r.points);
      GroundShapes.ribbon(out, h, pts, 0.17, shadow, lift: 0.03);
      yield null;
      GroundShapes.ribbon(out, h, pts, 0.09, gold, lift: 0.045);
      yield null;
      for (var i = 0; i < r.stops.length; i++) {
        final last = i == r.stops.length - 1;
        final p = r.points[r.stops[i].clamp(0, r.points.length - 1)];
        GroundShapes.disc(out, h, p.x.toDouble(), p.y.toDouble(), last ? 0.24 : 0.17, shadow.withAlpha(0.75), lift: 0.06);
        GroundShapes.disc(out, h, p.x.toDouble(), p.y.toDouble(), last ? 0.18 : 0.12, gold, lift: 0.07);
        yield null;
      }
    }
    final cyan = OverlayStyle.c(OverlayStyle.exploreLine, 0.95);
    for (final (from, to) in explores) {
      final pts = _xz([from, to]);
      GroundShapes.dashed(out, h, pts, 0.15, shadow, lift: 0.03);
      GroundShapes.dashed(out, h, pts, 0.08, cyan, lift: 0.045);
      GroundShapes.flag(out, h, to.x.toDouble(), to.y.toDouble(), cyan);
      yield null;
    }
    final cloth = OverlayStyle.c(OverlayStyle.flagCloth, 1);
    for (final p in flags) {
      GroundShapes.flag(out, h, p.x.toDouble(), p.y.toDouble(), cloth);
      yield null;
    }
  }
}
