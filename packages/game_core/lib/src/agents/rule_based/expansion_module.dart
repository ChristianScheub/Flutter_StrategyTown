import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../rules/build_rules.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_view.dart';
import '../../rules/map_scan.dart';
import 'unit_places.dart';
import '../../models/same_sort.dart';

/// Settlers: found the first city, then look for good new land and settle it.
class ExpansionModule {
  final AgentSession s;
  final AiMemory mem;

  /// Tiles to keep out of: no site is chosen there and no step ends there.
  /// Null (the computer players): no such care.
  final bool Function(Position)? danger;

  /// Told where a settler is going (the site it walks to or founds on).
  final void Function(String unitId, Position goal)? onGoal;

  /// Sites not to choose (null, the computer players: none). Unlike [danger] it does not touch the way.
  final bool Function(Position)? avoid;

  /// Whether the way to a chosen site is worth walking (null, the computer players: any way). With it, the nearest
  /// sites are searched too when none of the best ones passes.
  final bool Function(Unit unit, Position site, List<Position> route)? routeOk;

  ExpansionModule(this.s, this.mem, {this.danger, this.onGoal, this.avoid, this.routeOk});

  bool _avoided(Position p) => avoid != null && avoid!(p);

  bool _risky(Position p) => danger != null && danger!(p);

  /// A new city must be at least this far from my own cities ...
  static const minDistToOwnCity = 6;

  /// ... and from other players' cities.
  static const minDistToEnemyCity = 8;

  void run() {
    final ids = AiView(s.state, s.playerId)
        .unitsOf(UnitType.settler)
        .map((u) => u.id)
        .toList();
    for (final id in ids) {
      final unit = UnitPlaces.find(s.state.units, id);
      if (unit == null || !unit.canAct || s.state.isEmbarked(unit.id) || mem.settleHeld.contains(id)) continue;
      final v = AiView(s.state, s.playerId);
      if (v.myCities.isEmpty) {
        _foundFirstCity(unit);
      } else {
        _settle(unit, v);
      }
    }
  }

  void _foundFirstCity(Unit unit) {
    final scan = MapScan(s.state, danger: danger);
    if (_siteOk(unit.position) && !_risky(unit.position) && !_avoided(unit.position)) {
      onGoal?.call(unit.id, unit.position);
      s.foundCity(unit.id);
      return;
    }
    final spot = scan.nearestReachable(unit, unit.position, 10,
        (t) => _siteOk(t.position) && !_risky(t.position) && !_avoided(t.position) && _farFromEnemyCities(t.position, AiView(s.state, s.playerId)));
    if (spot != null) {
      onGoal?.call(unit.id, spot);
      final step = scan.stepToward(unit, spot);
      if (step != null) s.move(unit.id, step);
    }
  }

  void _settle(Unit unit, AiView v) {
    final scan = MapScan(s.state, danger: danger);
    var target = mem.settleTargets[unit.id];
    if (target == null || !siteOk(target, v)) {
      target = _bestSite(unit, v, scan);
      if (target == null) {
        mem.settlerFoundNoSite(s.state.turn);
        mem.settleTargets.remove(unit.id);
        return;
      }
      mem.settleTargets[unit.id] = target;
    }
    onGoal?.call(unit.id, target);
    if (unit.position == target) {
      if (s.foundCity(unit.id)) mem.settleTargets.remove(unit.id);
      return;
    }
    final step = scan.stepToward(unit, target);
    // The way is only closed by danger: the site stays, the settler waits.
    if (step == null && danger != null && MapScan(s.state).stepToward(unit, target) != null) return;
    if (step == null || !s.move(unit.id, step)) {
      // A new border may cut the route to a still-neutral settlement site.
      mem.settleTargets.remove(unit.id);
    }
  }

  /// Whether the game lets this player found a city on [p] (the rule's own site check: the tile, no city tile, the gap between
  /// city centres).
  bool _siteOk(Position p) => BuildRules.citySiteError(s.state, s.playerId, p) == null;

  bool _farFromEnemyCities(Position p, AiView v) =>
      v.enemyCities.every((c) => c.position.manhattanDistance(p) >= minDistToEnemyCity);

  /// Whether a city may be founded on [p] (also asked by the settling over water).
  bool siteOk(Position p, AiView v) {
    if (!_siteOk(p) || _risky(p) || _avoided(p)) return false;
    for (final c in v.myCities) {
      if (c.position.manhattanDistance(p) < minDistToOwnCity) return false;
    }
    return _farFromEnemyCities(p, v);
  }

  /// The best new city site near my territory: rich in resources around it,
  /// not too far from the settler, and away from enemies.
  Position? _bestSite(Unit unit, AiView v, MapScan scan) {
    final home = v.nearestCity(unit.position);
    if (home == null) return null;
    final gap = _gapAware ? s.state.cityGap : 0;
    final apart = gap > minDistToOwnCity ? gap : minDistToOwnCity;
    // With a gap the rings start at it. (A search going on outwards, up to
    // the gap plus 80, was measured on the new maps against this one: no clear
    // win, gap 12 and 16, radius 22 and 40, 1000 rounds.)
    for (final radius in gap > 0 ? [(apart, gap + 10), (gap + 11, gap + 24)] : const [(6, 14), (15, 24)]) {
      final scored = <(double, Position)>[];
      for (var d = radius.$1; d <= radius.$2; d += 1) {
        for (final p in scan.ring(home.position, d)) {
          if ((p.x + p.y) % 2 != 0) continue; // sample every other tile
          if (!siteOk(p, v)) continue;
          // Two settlers on the way (next logic) do not go for the same land.
          if (mem.settleTargets.entries.any((e) =>
              e.key != unit.id && e.value.manhattanDistance(p) < apart)) {
            continue;
          }
          scored.add((_score(p, unit, v, scan), p));
        }
      }
      scored.sortSame((a, b) => b.$1.compareTo(a.$1));
      // Only settle where the settler can actually walk: check the best few.
      for (final c in scored.take(6)) {
        final route = PathFinder.path(s.state, unit, c.$2, maxNodes: 3000);
        if (route != null && (routeOk == null || routeOk!(unit, c.$2, route))) return c.$2;
      }
    }
    if (routeOk != null) return _nearestWorthIt(unit, v, scan, apart, gap > 0 ? gap + 24 : 30);
    if (gap <= 0) return null;
    // With a wide gap the rings around the home city may hold no free land
    // the settler can reach: the nearest one it can walk to, then.
    return scan.nearestReachable(unit, unit.position, gap + 24, (t) =>
        siteOk(t.position, v) &&
        !mem.settleTargets.entries.any((e) => e.key != unit.id && e.value.manhattanDistance(t.position) < apart));
  }

  /// The nearest site round the settler with a way [routeOk] takes (at most [_worthTries] ways are searched).
  Position? _nearestWorthIt(Unit unit, AiView v, MapScan scan, int apart, int reach) {
    var tried = 0;
    for (var d = 0; d <= reach; d++) {
      for (final p in scan.ring(unit.position, d)) {
        if (!siteOk(p, v) || mem.settleTargets.entries.any((e) => e.key != unit.id && e.value.manhattanDistance(p) < apart)) {
          continue;
        }
        if (p == unit.position) return p;
        final route = PathFinder.path(s.state, unit, p, maxNodes: 3000);
        if (route != null && routeOk!(unit, p, route)) return p;
        if (++tried >= _worthTries) return null;
      }
    }
    return null;
  }

  static const _worthTries = 40;

  /// With a city gap the game asks for, the search for land keeps to it (in
  /// rings that start at the gap, settlers on the way kept that far apart, and
  /// the nearest free land the settler can reach when the rings hold none).
  /// Measured against the search that ignored the gap (64 players, gap 12 and
  /// 16, 1000 rounds): wins 25 % against 20 %, out 8 % against 13 %, cities
  /// held 57 % against 43 %. Without a gap, nothing changes.
  bool get _gapAware => s.state.cityGap > 0;

  double _score(Position p, Unit unit, AiView v, MapScan scan) {
    var score = 0.0;
    for (var dx = -3; dx <= 3; dx++) {
      for (var dy = -3; dy <= 3; dy++) {
        if (dx.abs() + dy.abs() > 3) continue;
        final t = scan.tile(Position(x: p.x + dx, y: p.y + dy));
        if (t.type == TileType.water) {
          // Water costs land to harvest. (Open water valued as a harbour site
          // instead was measured on the new maps: no clear win.)
          score -= 0.3;
        } else if (t.resourceType == ResourceType.stone || t.resourceType == ResourceType.iron) {
          score += 1.5;
        } else if (t.resourceType == ResourceType.wood || t.resourceType == ResourceType.food) {
          score += 1.0;
        } else if (t.type == TileType.grass) {
          score += 0.2;
        }
      }
    }
    score -= 0.35 * unit.position.manhattanDistance(p);
    for (final e in v.enemyBuildings) {
      final d = e.position.manhattanDistance(p);
      if (d < 14) score -= (14 - d) * 0.5;
    }
    return score;
  }
}
