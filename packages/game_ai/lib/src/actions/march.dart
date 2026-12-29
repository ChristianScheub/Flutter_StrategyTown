import 'dart:math' as math;

import 'package:game_core/ai_support.dart';
import '../perception/ai_view.dart';

/// Gets a unit towards a place whatever is in the way: it breaches a wall, takes passages and sails to water it can fire
/// from. The unit takes the farthest step along its way that the game accepts.
///
/// [look] says which state it judges: what it sees there decides where it goes. A side of the script looks at the real
/// state; whoever must not see hidden units hands in the session's.
final class March {
  const March({required this.look});

  final GameState Function(PlayerSession session) look;

  /// How many targets, nearest first, a unit looks for a way to.
  static const int tries = 4;

  /// Sails [boat] as far as this turn reaches towards the one of [goals] with the shortest way over open water. Water
  /// that cannot be reached (a pond, a blockade) is passed over; where none can be, the boat comes as close as the water
  /// lets it, near enough to attack what bars the way.
  void _sail(PlayerSession session, Unit boat, Set<Position> goals) {
    if (goals.isEmpty || goals.contains(boat.position)) return;
    final state = look(session);
    final held = _held(state, boat);
    int short(Position p) => goals.map(p.manhattanDistance).reduce(math.min);
    // One flood over the water from the boat, nearest first, until a goal is met.
    final seen = <Position>{boat.position};
    final queue = <Position>[boat.position];
    var closest = boat.position;
    var gap = short(closest);
    for (var i = 0; i < queue.length && i < _flood; i++) {
      final from = queue[i];
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final next = Position(x: from.x + dx, y: from.y + dy);
        if (seen.contains(next) || held.contains(next) || !_fits(state, boat, next)) continue;
        seen.add(next);
        queue.add(next);
        if (goals.contains(next) && _towards(session, boat, next)) return;
        final left = short(next);
        // (the first of equals in the order of the flood, the same in every run)
        if (left < gap) (closest, gap) = (next, left);
      }
    }
    if (closest != boat.position) _towards(session, boat, closest);
  }

  /// Moves [boat] as far along its way to [goal] as this turn reaches; false where there is no way.
  bool _towards(PlayerSession session, Unit boat, Position goal) {
    final path = PathFinder.path(look(session), boat, goal);
    if (path == null) return false;
    for (var step = path.length - 1; step >= 0; step--) {
      if (session.move(boat.id, path[step])) break;
    }
    return true;
  }

  /// How many water tiles a boat looks over for its way.
  static const int _flood = 4000;

  /// Gets the unit [id] towards the nearest enemy it can hit: the next one, or a breach in the wall, when there is no
  /// way; a ship makes for water it can shoot one from. Returns where the wall stands it makes for to break through, or
  /// null when its way is open (or it has none).
  Position? toEnemy(PlayerSession session, String id) {
    final unit = _unit(session, id);
    if (unit == null || !unit.canAct) return null;
    final state = look(session);
    // Nobody marches after what it cannot hit: troops under a parked plane would stand there for good.
    final targets = enemyPositions(state, session.playerId, hunter: unit).toList()
      ..sortSame((a, b) => nearerTile(unit.position, a, b));
    var way = _wayToNearest(state, session.playerId, unit, targets);
    // All of the nearest lie out at sea: troops go for the nearest they can walk up to.
    if (way == null && !unit.isNaval) {
      way = _wayToNearest(state, session.playerId, unit, targets.where((t) => _byLand(state, t)));
    }
    if (way == null) {
      // All of the nearest lie inland: a ship makes for water it can shoot one of them from, however far down the list.
      if (unit.isNaval && unit.canMove) _sail(session, unit, _firingWater(state, unit, targets));
      return null;
    }
    final (path, wall) = way;
    // As far along the way as this turn reaches.
    for (var i = path.length - 1; i >= 0; i--) {
      if (session.move(id, path[i])) break;
    }
    return wall;
  }

  /// The way towards the nearest of [targets] that can be reached, and the wall it leads to where only a breach gets
  /// there; past a plugged ford the next one is taken.
  (List<Position>, Position?)? _wayToNearest(GameState state, String me, Unit unit, Iterable<Position> targets) {
    for (final goal in targets.take(tries)) {
      final path = _wayTo(state, unit, goal);
      if (path != null) return (path, null);
      final wall = AiView(state, me).findBreach(unit, goal);
      if (wall == null) continue;
      final breach = _wayTo(state, unit, wall.position);
      if (breach != null) return (breach, wall.position);
    }
    return null;
  }

  /// Whether troops can stand on [target] or right beside it.
  bool _byLand(GameState state, Position target) => [
        for (final (dx, dy) in const [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]) Position(x: target.x + dx, y: target.y + dy),
      ].any((p) => state.map.isValidPosition(p) && state.map.getTile(p).isWalkable);

  /// The water tiles from which [boat] reaches one of [targets] with its guns. Buildings it cannot damage do not count.
  Set<Position> _firingWater(GameState state, Unit boat, List<Position> targets) {
    final guns = boat.combatCapability!;
    final reach = guns.attackRange;
    final spared = {
      for (final b in state.buildings)
        if (b is! Wall && !CombatRules.fallsByDamage(b) && !boat.isSiege) b.position,
    }..removeAll([for (final u in state.units) u.position]);
    return {
      for (final t in targets)
        if (!spared.contains(t))
          for (var y = t.y - reach; y <= t.y + reach; y++)
            for (var x = t.x - reach; x <= t.x + reach; x++)
              if (guns.canAttackAt(Position(x: x, y: y), t) && _fits(state, boat, Position(x: x, y: y)))
                Position(x: x, y: y),
    };
  }

  /// Moves [id] as far as this turn reaches towards [area]: its tile nearest to [near] (to the unit when null) that has
  /// a way there. Where there is none and [breach] is asked for, returns where the wall in the way stands.
  Position? into(PlayerSession session, String id, Area area, {Position? near, bool breach = false}) {
    final unit = _unit(session, id);
    if (unit == null || !unit.canMove) return null;
    final state = look(session);
    final from = near ?? unit.position;
    final goals = [
      for (var y = area.top; y <= area.bottom; y++)
        for (var x = area.left; x <= area.right; x++)
          if (_fits(state, unit, Position(x: x, y: y))) Position(x: x, y: y),
    ]..sortSame((a, b) => nearerTile(from, a, b));
    if (goals.contains(unit.position) && near == null) return null;
    final held = _held(state, unit);
    List<Position>? path;
    for (final goal in goals.where((g) => !held.contains(g)).take(tries)) {
      if (goal == unit.position) return null;
      path = PathFinder.path(state, unit, goal);
      if (path != null) break;
    }
    // All of it is held: march up to it.
    if (path == null && goals.isNotEmpty && held.contains(goals.first)) path = _wayTo(state, unit, goals.first);
    if (path == null) {
      if (!breach || goals.isEmpty) return null;
      return AiView(state, session.playerId).findBreach(unit, goals.first)?.position;
    }
    final reachable = PathFinder.moveCosts(state, unit);
    for (var i = path.length - 1; i >= 0; i--) {
      if (reachable.containsKey(path[i]) && session.move(id, path[i])) return null;
    }
    return null;
  }

  /// The tiles [unit] cannot enter because an enemy stands or has built there.
  Set<Position> _held(GameState state, Unit unit) {
    bool enemy(String owner) => owner != unit.ownerID && DiplomacyRules.atWar(state, unit.ownerID, owner);
    return {
      for (final u in state.units)
        if (enemy(u.ownerID)) u.position,
      for (final b in state.buildings)
        if (enemy(b.ownerID) && (!unit.canCapture || b is Wall || CombatRules.fallsByDamage(b))) b.position,
    };
  }

  Unit? _unit(PlayerSession session, String id) {
    for (final u in look(session).units) {
      if (u.id == id) return u;
    }
    return null;
  }
}

/// Whether [unit] could stand on [p] at all: water for a ship, open ground for everybody else.
bool _fits(GameState state, Unit unit, Position p) {
  if (!state.map.isValidPosition(p)) return false;
  final tile = state.map.getTile(p);
  return unit.isNaval ? tile.type == TileType.water : tile.isWalkable;
}

/// Nearest to [from] first; of two as near, the one higher up, then further left.
int nearerTile(Position from, Position a, Position b) {
  final d = from.manhattanDistance(a).compareTo(from.manhattanDistance(b));
  if (d != 0) return d;
  return a.y != b.y ? a.y.compareTo(b.y) : a.x.compareTo(b.x);
}

/// The way onto [goal] or, when it cannot be entered (a wall, a city), to the nearest tile beside it.
List<Position>? _wayTo(GameState state, Unit unit, Position goal) {
  final direct = PathFinder.path(state, unit, goal);
  if (direct != null) return direct;
  List<Position>? best;
  for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
    final beside = Position(x: goal.x + dx, y: goal.y + dy);
    if (beside == unit.position) return const [];
    final way = PathFinder.path(state, unit, beside);
    if (way != null && (best == null || way.length < best.length)) best = way;
  }
  return best;
}

/// Where the enemies' units and buildings stand (walls are no target of their own); with a [hunter], only the units it
/// can hit.
Iterable<Position> enemyPositions(GameState state, String me, {Unit? hunter}) sync* {
  bool enemy(String owner) => owner != me && DiplomacyRules.atWar(state, me, owner);
  for (final Building b in state.buildings) {
    if (b is! Wall && enemy(b.ownerID)) yield b.position;
  }
  for (final u in state.units) {
    if (enemy(u.ownerID) && !state.isEmbarked(u.id) && (hunter == null || CombatSystem.canHit(hunter, u))) yield u.position;
  }
}
