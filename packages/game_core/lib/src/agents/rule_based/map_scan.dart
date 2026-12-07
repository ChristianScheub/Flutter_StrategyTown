import '../../models/buildings/wall.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/units/unit.dart';

/// Map queries for the AI. Movement in this game is a hop: a unit can go to
/// any walkable tile within its remaining action points (Manhattan distance),
/// water in between does not block, so "pathfinding" is choosing a good tile.
class MapScan {
  final GameState state;
  const MapScan(this.state);

  Tile tile(Position p) => state.map.getTile(p);

  /// Positions at exactly Manhattan distance [d] from [c].
  Iterable<Position> ring(Position c, int d) sync* {
    if (d == 0) {
      yield c;
      return;
    }
    for (var dx = -d; dx <= d; dx++) {
      final dy = d - dx.abs();
      yield Position(x: c.x + dx, y: c.y + dy);
      if (dy != 0) yield Position(x: c.x + dx, y: c.y - dy);
    }
  }

  /// The closest position to [from] (within [maxRadius]) whose tile passes [test].
  Position? nearest(Position from, int maxRadius, bool Function(Tile) test,
      {int minRadius = 0}) {
    for (var d = minRadius; d <= maxRadius; d++) {
      for (final p in ring(from, d)) {
        if (test(tile(p))) return p;
      }
    }
    return null;
  }

  bool hostileUnitAt(Position p, String me) =>
      state.units.any((u) => u.position == p && u.ownerID != me);

  /// Tiles [unit] cannot step onto: hostile units, hostile walls, and hostile
  /// buildings for units that cannot capture.
  bool blockedFor(Unit unit, Position p) {
    if (hostileUnitAt(p, unit.ownerID)) return true;
    for (final b in state.buildings) {
      if (b.position != p || b.ownerID == unit.ownerID) continue;
      if (b is Wall || !unit.isCombatUnit) return true;
    }
    return false;
  }

  /// The reachable tile that gets [unit] closest to [target], or null if no
  /// reachable tile is closer than where it stands. [reserve] action points
  /// are kept back (e.g. for building or attacking after the move).
  Position? stepToward(Unit unit, Position target, {int reserve = 0}) {
    final budget = unit.actionsLeft - reserve;
    if (budget <= 0) return null;
    final here = unit.position.manhattanDistance(target);
    Position? best;
    var bestD = here;
    var bestSteps = 1 << 30;
    for (var d = 1; d <= budget; d++) {
      for (final p in ring(unit.position, d)) {
        if (!tile(p).isWalkable || blockedFor(unit, p)) continue;
        final dist = p.manhattanDistance(target);
        if (dist < bestD || (dist == bestD && d < bestSteps && best != null)) {
          best = p;
          bestD = dist;
          bestSteps = d;
        }
      }
    }
    return best;
  }

  /// A tile within [range] of [target] that [unit] can reach while keeping
  /// [reserve] action points, or null. Prefers the one needing the fewest steps.
  Position? tileToAttackFrom(Unit unit, Position target, int range, {int reserve = 1}) {
    final budget = unit.actionsLeft - reserve;
    if (unit.position.manhattanDistance(target) <= range) return unit.position;
    for (var d = 1; d <= budget; d++) {
      for (final p in ring(unit.position, d)) {
        if (p.manhattanDistance(target) <= range &&
            tile(p).isWalkable &&
            !blockedFor(unit, p)) {
          return p;
        }
      }
    }
    return null;
  }
}
