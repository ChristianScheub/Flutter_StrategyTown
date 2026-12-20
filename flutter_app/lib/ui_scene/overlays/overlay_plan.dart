import 'package:game_core/game_core.dart';

import 'ground_shapes.dart';

/// What one overlay layer draws, as plain data: equal plans draw the same, so a
/// layer rebuilds its mesh only when the plan changed. [build] is a generator;
/// each `yield` ends one small step (see `SliceJob`).
abstract class OverlayPlan {
  const OverlayPlan();

  Iterable<void> build(ShapeBuffer out, HeightFn height);
}

/// The most tiles one plan fills (a guard against huge zones); the rest is left out.
const int maxPlanTiles = 4000;

/// The first [maxPlanTiles] of [tiles].
List<Position> capTiles(Iterable<Position> tiles) {
  final out = <Position>[];
  for (final p in tiles) {
    if (out.length >= maxPlanTiles) break;
    out.add(p);
  }
  return out;
}

/// The side ([dx], [dy]) of tile ([x], [y]) as a segment (x0, z0, x1, z1) in world coordinates (a tile spans +-0.5 round its
/// centre), walked clockwise.
(double, double, double, double) edgeSegment(int x, int y, int dx, int dy) {
  final cx = x.toDouble(), cz = y.toDouble();
  return switch ((dx, dy)) {
    (0, -1) => (cx - 0.5, cz - 0.5, cx + 0.5, cz - 0.5),
    (1, 0) => (cx + 0.5, cz - 0.5, cx + 0.5, cz + 0.5),
    (0, 1) => (cx + 0.5, cz + 0.5, cx - 0.5, cz + 0.5),
    _ => (cx - 0.5, cz + 0.5, cx - 0.5, cz - 0.5),
  };
}

/// The edges (x0, z0, x1, z1) between a tile of [tiles] and a neighbour that is
/// not in the set, as world coordinates (a tile spans +-0.5 round its centre).
List<(double, double, double, double)> rimSegments(Set<Position> tiles) {
  final out = <(double, double, double, double)>[];
  for (final p in tiles) {
    for (final (dx, dy) in const [(0, -1), (1, 0), (0, 1), (-1, 0)]) {
      if (!tiles.contains(Position(x: p.x + dx, y: p.y + dy))) out.add(edgeSegment(p.x, p.y, dx, dy));
    }
  }
  return out;
}

/// The tiles within [r] steps of [c] (a diamond, as towers and events count).
Set<Position> diamondTiles(Position c, int r) => {
      for (var dx = -r; dx <= r; dx++)
        for (var dy = -(r - dx.abs()); dy <= r - dx.abs(); dy++) Position(x: c.x + dx, y: c.y + dy),
    };
