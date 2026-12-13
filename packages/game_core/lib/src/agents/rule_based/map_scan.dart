import '../../models/buildings/wall.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/game_state.dart';
import '../../models/list_changes.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/units/unit.dart';
import '../../models/buildings/building.dart';
import '../../rules/build_rules.dart';
import '../../rules/city_area.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/path_finder.dart';
import 'ai_profile.dart';

/// Map queries for the AI. Movement in this game is a hop: a unit can go to
/// any walkable tile within its remaining action points (Manhattan distance),
/// water in between does not block, so "pathfinding" is choosing a good tile.
class MapScan {
  final GameState state;

  /// Tiles to keep out of (e.g. within reach of enemy towers). A unit never
  /// ends a step on such a tile, but may stay where it is.
  final bool Function(Position)? danger;
  const MapScan(this.state, {this.danger});

  bool _bad(Position p) => danger != null && danger!(p);

  /// The farthest point of [route] reachable with [budget] steps without
  /// entering a danger tile, or null if even the first step is dangerous.
  Position? _safeStep(List<Position> route, int budget) {
    var last = -1;
    for (var i = 0; i < route.length && i < budget; i++) {
      if (_bad(route[i])) break;
      last = i;
    }
    return last < 0 ? null : route[last];
  }

  Tile tile(Position p) => state.map.getTile(p);

  /// Whether [player] may put [type] on [p] as far as the tile and the city
  /// tiles go (see [BuildRules.zoneError]). With [spareCityRoom] an own city
  /// tile is only taken while its city keeps [cityRoomKept] free sites: walls,
  /// towers and barracks do not fill the room the city buildings need.
  bool canPlace(String player, BuildingType type, Position p, {bool spareCityRoom = false}) {
    if (!tile(p).canBuildOn) return false;
    if (BuildRules.zoneError(state, player, type, p) != null) return false;
    if (spareCityRoom) {
      final area = CityArea.of(state);
      final city = area.cityAt(p);
      if (city != null && city.ownerID == player && area.freeSitesOf(state, city.id).length <= cityRoomKept) {
        return false;
      }
    }
    return true;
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
          if (identical(a, b)) continue;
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
      if (b is Wall || !unit.canCapture) return true;
    }
    return false;
  }

  /// A tile for [unit] to stop on this turn on its way to [target]: follows the
  /// shortest route as far as the action points allow ([reserve] points are
  /// kept back). If there is no complete route (e.g. the target is behind a
  /// lake), it falls back to the reachable tile closest to the target.
  /// Returns null if the unit cannot get any closer.
  Position? stepToward(Unit unit, Position target, {int reserve = 0}) {
    final budget = unit.actionsLeft - reserve;
    if (budget <= 0) return null;
    final route = PathFinder.path(state, unit, target) ?? farRoute(unit, target);
    if (route != null) {
      if (route.isEmpty) return null;
      if (danger != null) return _safeStep(route, budget);
      return route[(budget < route.length ? budget : route.length) - 1];
    }
    final reach = PathFinder.reachable(state, unit, budget);
    Position? best;
    var bestD = unit.position.manhattanDistance(target);
    reach.forEach((p, cost) {
      if (cost == 0 || _bad(p)) return;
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
  Position? stepToAttack(Unit unit, Position target, int range) {
    if (unit.position.manhattanDistance(target) <= range) return null;
    final direct = stepToward(unit, target);
    if (direct != null && PathFinder.path(state, unit, target) != null) return direct;
    final candidates = <Position>[];
    for (var d = 1; d <= range; d++) {
      for (final p in ring(target, d)) {
        if (tile(p).isWalkable && !_bad(p)) candidates.add(p);
      }
    }
    candidates.sort((a, b) => a.manhattanDistance(unit.position)
        .compareTo(b.manhattanDistance(unit.position)));
    List<Position>? best;
    for (final c in candidates.take(10)) {
      final route = PathFinder.path(state, unit, c, maxNodes: 3000);
      if (route != null && (best == null || route.length < best.length)) best = route;
    }
    // The target may not be entered: the long way leads to the nearest tile in range.
    if (best == null && candidates.isNotEmpty) best = farRoute(unit, candidates.first);
    if (best == null || best.isEmpty) return direct;
    final budget = unit.actionsLeft;
    if (danger != null) return _safeStep(best, budget);
    return best[(budget < best.length ? budget : best.length) - 1];
  }

  /// A tile within [range] of [target] that [unit] can reach while keeping
  /// [reserve] action points, or null. Prefers the cheapest to reach.
  Position? tileToAttackFrom(Unit unit, Position target, int range, {int reserve = 1}) {
    if (unit.position.manhattanDistance(target) <= range && !_bad(unit.position)) {
      return unit.position;
    }
    final budget = unit.actionsLeft - reserve;
    if (budget <= 0) return null;
    Position? best;
    var bestCost = 1 << 30;
    PathFinder.reachable(state, unit, budget).forEach((p, cost) {
      if (cost == 0 || cost >= bestCost || _bad(p)) return;
      if (p.manhattanDistance(target) <= range) {
        best = p;
        bestCost = cost;
      }
    });
    return best;
  }

  /// On trial ('fords'): long routes the usual search gives up on (a river
  /// with its ford far off, a long bay), kept per unit for some rounds, so
  /// the unit walks round instead of waiting on the bank. Each round only the
  /// stretch to a point some tiles ahead on the route is searched again.
  static final Map<String, (Position, int, List<Position>)> _farRoutes = {};
  static int _farRound = -1;

  /// Rounds a long route (or the finding that there is none) is kept.
  static const _farKeep = 10;

  /// The way of [unit] to [target] beyond the usual search, or null.
  List<Position>? farRoute(Unit unit, Position target) {
    if (!AiExperiment.trial(unit.ownerID, 'fords')) return null;
    if (unit.position.manhattanDistance(target) < 8) return null;
    if (state.turn < _farRound) _farRoutes.clear(); // a new game
    _farRound = state.turn;
    final known = _farRoutes[unit.id];
    if (known != null && known.$1.manhattanDistance(target) <= 3 && state.turn - known.$2 <= _farKeep) {
      final route = known.$3;
      if (route.isEmpty) return null;
      // Where the unit is on the route (or close beside it), and the stretch on.
      var at = -1;
      for (var i = route.length - 1; i >= 0; i--) {
        if (route[i].manhattanDistance(unit.position) <= 2) {
          at = i;
          break;
        }
      }
      if (at >= 0) {
        final ahead = at + 12 < route.length ? at + 12 : route.length - 1;
        final leg = PathFinder.path(state, unit, route[ahead]);
        if (leg != null && leg.isNotEmpty) return leg;
      }
    }
    final route = PathFinder.path(state, unit, target, maxNodes: 30000);
    _farRoutes[unit.id] = (target, state.turn, route ?? const []);
    return route;
  }

  /// Like [nearest] around [origin], but only returns tiles that [unit] can
  /// actually walk to (checks a few candidates, so this stays cheap).
  Position? nearestReachable(Unit unit, Position origin, int maxRadius,
      bool Function(Tile) test,
      {int minRadius = 0}) {
    var tested = 0;
    final map = state.map, cx = origin.x, cy = origin.y;
    // 1: found, -1: give up, 0: go on. The ring is walked in the order of
    // [ring] without its generator.
    int check(int x, int y) {
      if (!test(map.getTileAt(x, y))) return 0;
      final p = Position(x: x, y: y);
      if (p == unit.position ||
          PathFinder.path(state, unit, p, maxNodes: 1500) != null) {
        _found = p;
        return 1;
      }
      return ++tested >= 6 ? -1 : 0;
    }
    for (var d = minRadius; d <= maxRadius; d++) {
      if (d == 0) {
        final r = check(cx, cy);
        if (r != 0) return r > 0 ? _found : null;
        continue;
      }
      for (var dx = -d; dx <= d; dx++) {
        final dy = d - dx.abs();
        var r = check(cx + dx, cy + dy);
        if (r == 0 && dy != 0) r = check(cx + dx, cy - dy);
        if (r != 0) return r > 0 ? _found : null;
      }
    }
    return null;
  }

  static Position? _found;
}

/// See [MapScan._hostileTiles] (a plain class: a record of generic values
/// stored in a map had its types checked on every store).
final class _Hostile {
  final (List<Unit>, Diplomacy, Set<int>) r;
  _Hostile(this.r);
}
