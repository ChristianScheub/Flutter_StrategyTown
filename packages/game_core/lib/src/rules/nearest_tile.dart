import '../models/map/position.dart';

/// The nearest tile to a place that passes a test: ring by ring (Manhattan distance 1, 2, ...), inside a ring the rows above first
/// (y from the top), the left tile before the right one. A deterministic search for "where does this unit go": the terrain
/// events use it for units on a tile that turned to water, and the rules for stranded units will.
abstract final class NearestTile {
  /// The first tile within [maxDistance] of [from] (not [from] itself) for which [accept] is true, or null.
  static Position? find(Position from, bool Function(int x, int y) accept, {int maxDistance = 30}) {
    for (var d = 1; d <= maxDistance; d++) {
      for (var dy = -d; dy <= d; dy++) {
        final rest = d - dy.abs();
        for (final dx in rest == 0 ? [0] : [-rest, rest]) {
          final x = from.x + dx, y = from.y + dy;
          if (accept(x, y)) return Position(x: x, y: y);
        }
      }
    }
    return null;
  }
}
