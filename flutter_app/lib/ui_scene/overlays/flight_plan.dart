import 'package:flutter/foundation.dart' show listEquals;
import 'package:game_core/game_core.dart';

import '../../ui3d/render/air_bases_view.dart';
import 'ground_shapes.dart';
import 'overlay_plan.dart';
import 'overlay_style.dart';

/// The reach of the flight being picked, a thin line of dashes and dots round its tiles, and the areas of the patrols
/// (as on the classic map).
class FlightPlan extends OverlayPlan {
  final (Position, int)? reach;
  final List<(Position, bool)> patrols;

  const FlightPlan(this.reach, this.patrols);

  static FlightPlan? of((Position, int)? reach, List<(Position, bool)> patrols) =>
      reach == null && patrols.isEmpty ? null : FlightPlan(reach, patrols);

  @override
  bool operator ==(Object other) => other is FlightPlan && other.reach == reach && listEquals(other.patrols, patrols);

  @override
  int get hashCode => Object.hash(reach, Object.hashAll(patrols));

  @override
  Iterable<void> build(ShapeBuffer out, HeightFn h) sync* {
    for (final (centre, own) in patrols) {
      final color = (own ? AirBaseView.ownPatrol : AirBaseView.enemyPatrol).toARGB32();
      yield* _rim(out, h, centre, AirApproach.interceptRadius, color, const [(0.12, 0.38), (0.62, 0.88)]);
    }
    if (reach case (final centre, final radius)) {
      yield* _rim(out, h, centre, radius, 0xFFFFFFFF, const [(0.05, 0.55), (0.74, 0.84)]);
    }
  }

  static Iterable<void> _rim(
      ShapeBuffer out, HeightFn h, Position centre, int radius, int color, List<(double, double)> pieces) sync* {
    var done = 0;
    for (final (x, y, dx, dy) in AirBaseView.rim(centre, radius)) {
      final (x0, z0, x1, z1) = edgeSegment(x, y, dx, dy);
      (double, double) at(double t) => (x0 + (x1 - x0) * t, z0 + (z1 - z0) * t);
      for (final (from, to) in pieces) {
        GroundShapes.ribbon(out, h, [at(from - 0.02), at(to + 0.02)], 0.14, OverlayStyle.c(0xFF000000, 0.8), lift: 0.08);
        GroundShapes.ribbon(out, h, [at(from), at(to)], 0.07, OverlayStyle.c(color, 1), lift: 0.1);
      }
      if (++done % 8 == 0) yield null;
    }
  }
}
