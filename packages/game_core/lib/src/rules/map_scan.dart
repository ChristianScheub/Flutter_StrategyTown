import '../models/same_entry.dart';
import 'movement_rules.dart';
import '../models/buildings/wall.dart';
import '../models/game/diplomacy.dart';
import '../models/game/game_state.dart';
import '../models/list_changes.dart';
import '../models/map/position.dart';
import '../models/map/tile.dart';
import '../models/units/unit.dart';
import '../models/buildings/building.dart';
import 'build_rules.dart';
import 'city_area.dart';
import 'combat_rules.dart';
import 'diplomacy_rules.dart';
import 'path_finder.dart';
import '../models/same_sort.dart';

/// Map queries for whoever steers units: the computer players and the autopilots. Movement in this game is a hop: a unit can go to
/// any walkable tile within its remaining action points (Manhattan distance),
/// water in between does not block, so "pathfinding" is choosing a good tile.
class MapScan {
  final GameState state;

  /// Tiles to keep out of (e.g. within reach of enemy towers). A unit never
  /// ends a step on such a tile, but may stay where it is.
  final bool Function(Position)? danger;
  const MapScan(this.state, {this.danger});

  bool _bad(Position p) => danger != null && danger!(p);

  /// The farthest point of [route] up to [end] (how far the unit walks) without
  /// entering a danger tile, or null if even the first step is dangerous.
  Position? _safeStep(List<Position> route, Position? end) {
    if (end == null) return null;
    var last = -1;
    for (var i = 0; i < route.length; i++) {
      if (_bad(route[i])) break;
      last = i;
      if (route[i] == end) break;
    }
    return last < 0 ? null : route[last];
  }

  Tile tile(Position p) => state.map.getTile(p);

  /// Whether [player] may put [type] on [p] as far as the tile and the city
  /// tiles go (see [BuildRules.zoneError]). With [spareCityRoom] an own city
  /// tile is only taken while its city keeps [cityRoomKept] free sites: walls,
  /// towers and barracks do not fill the room the city buildings need.
  ///
  /// A wall or tower may also stand on forest, wheat, stone and iron (see
  /// [Tile.canBuildDefenceOn]); that only counts with [onResources], so the
  /// ordinary sites of the AI keep to free land and do not cover the
  /// resources it works.
  bool canPlace(String player, BuildingType type, Position p,
      {bool spareCityRoom = false, bool onResources = false}) {
    if (!(onResources ? tile(p).canBuildOnFor(type) : tile(p).canBuildOn)) return false;
    if (BuildRules.zoneError(state, player, type, p) != null) return false;
    if (spareCityRoom) {
      final area = CityArea.of(state);
      final city = area.cityAt(p);
      if (city != null && city.ownerID == player && !_hasRoomToSpare(area, city.id)) return false;
    }
    return true;
  }

  /// Whether the city [cityId] has more than [cityRoomKept] free sites (as [CityArea.freeSitesOf] counts them), counted only
  /// until that is known and looked up in the index of the buildings by tile (no set of all buildings for each new list).
  bool _hasRoomToSpare(CityArea area, String cityId) {
    var free = 0;
    for (final p in area.coreOf(cityId)) {
      if (CombatRules.buildingAt(state, p) == null && tile(p).canBuildOn && ++free > cityRoomKept) return true;
    }
    return false;
  }

  /// Free sites a city keeps for its city buildings (see [canPlace]).
  static const int cityRoomKept = 4;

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
      _hostileTiles(state, me).contains((p.x + 16384) * 32768 + (p.y + 16384));

  /// The tiles with a unit at war with [me] on them. They depend on the units
  /// and the diplomacy only, so they are kept per player and taken over when a
  /// command only replaced units that are not at war with [me], or hostile
  /// ones on the same tile.
  static Set<int> _hostileTiles(GameState state, String me) {
    final units = state.units, diplomacy = state.diplomacy;
    final war = <String, bool>{};
    bool hostile(Unit u) => war[u.ownerID] ??= DiplomacyRules.atWar(state, me, u.ownerID);
    final last = _hostile[me]?.r;
    if (last != null && identical(last.$2, diplomacy)) {
      if (identical(last.$1, units)) return last.$3;
      final before = last.$1;
      var same = before.length == units.length;
      if (same) {
        var changed = 0;
        final hint = ListChanges.between(before, units);
        for (var k = 0, count = hint?.length ?? units.length; k < count; k++) {
          final i = hint == null ? k : hint[k];
          final a = before[i], b = units[i];
          if (sameEntry(a, b)) continue;
          final was = hostile(a), now = hostile(b);
          if (++changed > 8 || was != now || (was && a.position != b.position)) {
            same = false;
            break;
          }
        }
      }
      if (same) {
        _hostile[me] = _Hostile((units, diplomacy, last.$3));
        return last.$3;
      }
    }
    final tiles = <int>{
      for (final u in units)
        if (hostile(u)) (u.position.x + 16384) * 32768 + (u.position.y + 16384),
    };
    _hostile[me] = _Hostile((units, diplomacy, tiles));
    return tiles;
  }

  static final Map<String, _Hostile> _hostile = {};

  /// Tiles [unit] cannot step onto: hostile units, hostile walls, and hostile
  /// buildings for units that cannot capture.
  bool blockedFor(Unit unit, Position p) {
    if (hostileUnitAt(p, unit.ownerID)) return true;
    for (final b in state.buildings) {
      if (b.position != p || !DiplomacyRules.atWar(state, unit.ownerID, b.ownerID)) continue;
      if (b is Wall || CombatRules.fallsByDamage(b) || !unit.canCapture) return true;
    }
    return false;
  }

  /// A tile for [unit] to stop on this turn on its way to [target]: follows the
  /// shortest route as far as the action points allow ([reserve] points are
  /// kept back). If there is no complete route (e.g. the target is behind a
  /// lake), it falls back to the reachable tile closest to the target.
  /// Returns null if the unit cannot get any closer.
  Position? stepToward(Unit unit, Position target, {int reserve = 0, bool covert = false}) {
    // Half a point is enough to walk on (onto own land).
    if (unit.moveHalves <= 2 * reserve) return null;
    final budget = unit.actionsLeft - reserve;
    final route = PathFinder.path(state, unit, target, covert: covert);
    if (route != null) {
      if (route.isEmpty) return null;
      if (danger != null) return _safeStep(route, MovementRules.legEnd(state, unit, route, reserve: reserve));
      return MovementRules.legEnd(state, unit, route, reserve: reserve);
    }
    final reach = PathFinder.reachable(state, unit, budget, covert: covert);
    Position? best;
    var bestD = unit.position.manhattanDistance(target);
    reach.forEach((p, cost) {
      if (p == unit.position || _bad(p)) return;
      final d = p.manhattanDistance(target);
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    });
    return best;
  }

  /// The next step on the way to a tile from which [unit] can attack [target].
  /// Works when [target] itself cannot be entered (e.g. a city with defenders
  /// standing in it): it heads for the nearest reachable tile within [range].
  ///
  /// [noRoute], when given, is asked for the step when no route was found,
  /// and told the plain step toward the target, which is taken when it
  /// answers null.
  Position? stepToAttack(Unit unit, Position target, int range, {Position? Function(Position? plain)? noRoute}) {
    if (unit.position.manhattanDistance(target) <= range) return null;
    final direct = stepToward(unit, target);
    if (direct != null && PathFinder.path(state, unit, target) != null) return direct;
    final candidates = <Position>[];
    for (var d = 1; d <= range; d++) {
      for (final p in ring(target, d)) {
        if (tile(p).isWalkable && !_bad(p)) candidates.add(p);
      }
    }
    candidates.sortSame((a, b) => a.manhattanDistance(unit.position)
        .compareTo(b.manhattanDistance(unit.position)));
    List<Position>? best;
    for (final c in candidates.take(10)) {
      // A way to a tile is at least as long as the straight line to it, and the
      // candidates are in that order: from here on none is shorter than the best.
      if (best != null && unit.position.manhattanDistance(c) >= best.length) break;
      final route = PathFinder.path(state, unit, c, maxNodes: 3000);
      if (route != null && (best == null || route.length < best.length)) best = route;
    }
    if (best == null && noRoute != null) return noRoute(direct) ?? direct;
    if (best == null || best.isEmpty) return direct;
    if (danger != null) return _safeStep(best, MovementRules.legEnd(state, unit, best));
    return MovementRules.legEnd(state, unit, best);
  }

  /// A tile within [range] of [target] that [unit] can reach while keeping
  /// [reserve] action points, or null. Prefers the cheapest to reach.
  Position? tileToAttackFrom(Unit unit, Position target, int range, {int reserve = 1}) {
    if (unit.position.manhattanDistance(target) <= range && !_bad(unit.position)) {
      return unit.position;
    }
    if (unit.moveHalves <= 2 * reserve) return null;
    final budget = unit.actionsLeft - reserve;
    Position? best;
    var bestCost = 1 << 30;
    PathFinder.reachable(state, unit, budget).forEach((p, cost) {
      if (p == unit.position || cost >= bestCost || _bad(p)) return;
      if (p.manhattanDistance(target) <= range) {
        best = p;
        bestCost = cost;
      }
    });
    return best;
  }

  /// Like [nearest] around [origin], but only returns tiles that [unit] can
  /// actually walk to (checks a few candidates, so this stays cheap).
  Position? nearestReachable(Unit unit, Position origin, int maxRadius,
      bool Function(Tile) test,
      {int minRadius = 0}) {
    Position? found;
    eachReachable(unit, origin, maxRadius, test, (p) {
      found = p;
      return false;
    }, minRadius: minRadius);
    return found;
  }

  /// The tiles [nearestReachable] picks from, nearest first: [found] gets each tile that passes [test] and that [unit]
  /// can walk to, for as long as it answers true. The search ends after a few tiles in a row that are out of reach.
  void eachReachable(Unit unit, Position origin, int maxRadius,
      bool Function(Tile) test, bool Function(Position) found,
      {int minRadius = 0}) {
    var tested = 0;
    final map = state.map, cx = origin.x, cy = origin.y;
    // False: the search is over. The ring is walked in the order of [ring] without its generator.
    bool check(int x, int y) {
      if (!test(map.getTileAt(x, y))) return true;
      final p = Position(x: x, y: y);
      if (p == unit.position ||
          PathFinder.path(state, unit, p, maxNodes: 1500) != null) {
        tested = 0;
        return found(p);
      }
      return ++tested < 6;
    }
    for (var d = minRadius; d <= maxRadius; d++) {
      if (d == 0) {
        if (!check(cx, cy)) return;
        continue;
      }
      for (var dx = -d; dx <= d; dx++) {
        final dy = d - dx.abs();
        if (!check(cx + dx, cy + dy)) return;
        if (dy != 0 && !check(cx + dx, cy - dy)) return;
      }
    }
  }
}

/// See [MapScan._hostileTiles] (a plain class: a record of generic values
/// stored in a map had its types checked on every store).
final class _Hostile {
  final (List<Unit>, Diplomacy, Set<int>) r;
  _Hostile(this.r);
}
