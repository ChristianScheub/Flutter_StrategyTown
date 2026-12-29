import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/research/mastery.dart';
import '../../models/units/unit.dart';
import '../territory_rules.dart';

/// How far an aircraft reaches and which way it flies. The path is the shortest one around land that is closed to the
/// aircraft's owner; an aircraft with a stealth may fly over all of it. Distances are in tiles, side by side.
class AirFlight {
  AirFlight._();

  /// The most tiles the air mastery adds to a radius.
  static const int maxMasteryBonus = 5;

  /// The radius of [unit]: that of its type and one more for every two levels of its owner's air mastery.
  static int radiusOf(GameState state, Unit unit) {
    if (unit.spec.radius == 0) return 0;
    final bonus = state.researchOf(unit.ownerID).levelOf(MasteryLine.air) ~/ 2;
    return unit.spec.radius + (bonus < maxMasteryBonus ? bonus : maxMasteryBonus);
  }

  /// The tiles [unit] flies over from [from] to [to], both included, or null when there is no way of at most [maxSteps]
  /// steps. The player does not choose it: of the shortest ways it is the one closest to the straight line.
  static List<Position>? path(GameState state, Unit unit, Position from, Position to, int maxSteps) {
    if (from.manhattanDistance(to) > maxSteps) return null;
    bool open(Position p) =>
        unit.spec.stealth != null || !TerritoryRules.isClosedAt(state, unit.ownerID, p);
    if (!open(to)) return null;
    final straight = _straight(from, to);
    if (straight.skip(1).every(open)) return straight;
    return _around(from, to, maxSteps, open);
  }

  /// The staircase along the straight line, which is one of the shortest ways.
  static List<Position> _straight(Position from, Position to) {
    final out = [from];
    var at = from;
    while (at != to) {
      final horizontal = Position(x: at.x + (to.x - at.x).sign, y: at.y);
      final vertical = Position(x: at.x, y: at.y + (to.y - at.y).sign);
      if (at.x == to.x) {
        at = vertical;
      } else if (at.y == to.y) {
        at = horizontal;
      } else {
        at = _offLine(from, to, vertical) < _offLine(from, to, horizontal) ? vertical : horizontal;
      }
      out.add(at);
    }
    return out;
  }

  /// How far [p] is off the line from [from] to [to] (twice the area of the triangle).
  static int _offLine(Position from, Position to, Position p) =>
      ((to.x - from.x) * (p.y - from.y) - (to.y - from.y) * (p.x - from.x)).abs();

  static const List<(int, int)> _steps = [(1, 0), (0, 1), (-1, 0), (0, -1)];

  static List<Position>? _around(
      Position from, Position to, int maxSteps, bool Function(Position) open) {
    // Distances to the target, worked out backwards until the start has one.
    final left = <Position, int>{to: 0};
    var ring = [to];
    for (var d = 1; d <= maxSteps && !left.containsKey(from); d++) {
      final next = <Position>[];
      for (final p in ring) {
        for (final (dx, dy) in _steps) {
          final q = Position(x: p.x + dx, y: p.y + dy);
          if (left.containsKey(q) || q.manhattanDistance(from) > maxSteps - d) continue;
          if (q != from && !open(q)) continue;
          left[q] = d;
          next.add(q);
        }
      }
      if (next.isEmpty) break;
      ring = next;
    }
    final total = left[from];
    if (total == null) return null;
    final out = [from];
    var at = from;
    for (var d = total - 1; d >= 0; d--) {
      Position? best;
      for (final (dx, dy) in _steps) {
        final q = Position(x: at.x + dx, y: at.y + dy);
        if (left[q] != d) continue;
        if (best == null || _offLine(from, to, q) < _offLine(from, to, best)) best = q;
      }
      at = best!;
      out.add(at);
    }
    return out;
  }
}
