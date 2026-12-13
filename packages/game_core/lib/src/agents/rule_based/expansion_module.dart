import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../rules/build_rules.dart';
import '../../rules/city_area.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_profile.dart';
import 'ai_view.dart';
import 'map_scan.dart';

/// Settlers: found the first city, then look for good new land and settle it.
class ExpansionModule {
  final AgentSession s;
  final AiMemory mem;

  ExpansionModule(this.s, this.mem);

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
      final unit = GameState.unitById(s.state.units, id);
      if (unit == null || !unit.canAct) continue;
      final v = AiView(s.state, s.playerId);
      if (v.myCities.isEmpty) {
        _foundFirstCity(unit);
      } else {
        _settle(unit, v);
      }
    }
  }

  void _foundFirstCity(Unit unit) {
    final scan = MapScan(s.state);
    if (scan.tile(unit.position).canBuildOn && _freeLand(unit.position)) {
      s.foundCity(unit.id);
      return;
    }
    final spot = scan.nearestReachable(unit, unit.position, 10,
        (t) => t.canBuildOn && _freeLand(t.position) && _farFromEnemyCities(t.position, AiView(s.state, s.playerId)));
    if (spot != null) {
      final step = scan.stepToward(unit, spot);
      if (step != null) s.move(unit.id, step);
    }
  }

  void _settle(Unit unit, AiView v) {
    final scan = MapScan(s.state);
    var target = mem.settleTargets[unit.id];
    if (target == null || !_siteOk(scan.tile(target), v)) {
      target = _bestSite(unit, v, scan);
      if (target == null) {
        mem.settleTargets.remove(unit.id);
        return;
      }
      mem.settleTargets[unit.id] = target;
    }
    if (unit.position == target) {
      if (s.foundCity(unit.id)) mem.settleTargets.remove(unit.id);
      return;
    }
    final step = scan.stepToward(unit, target);
    if (step != null) s.move(unit.id, step);
  }

  /// Whether [p] is no city's tile (a city is never founded on one) and keeps
  /// the distance the game asks between city centres (none unless chosen).
  bool _freeLand(Position p) => CityArea.of(s.state).ownerAt(p) == null && BuildRules.cityGapKept(s.state, p);

  bool _farFromEnemyCities(Position p, AiView v) =>
      v.enemyCities.every((c) => c.position.manhattanDistance(p) >= minDistToEnemyCity);

  bool _siteOk(Tile t, AiView v) {
    if (!t.canBuildOn || !_freeLand(t.position)) return false;
    for (final c in v.myCities) {
      if (c.position.manhattanDistance(t.position) < minDistToOwnCity) return false;
    }
    return _farFromEnemyCities(t.position, v);
  }

  /// The best new city site near my territory: rich in resources around it,
  /// not too far from the settler, and away from enemies.
  Position? _bestSite(Unit unit, AiView v, MapScan scan) {
    final home = v.nearestCity(unit.position);
    if (home == null) return null;
    final gap = _gapAware ? s.state.cityGap : 0;
    final apart = gap > minDistToOwnCity ? gap : minDistToOwnCity;
    // With a gap the rings start at it; on trial the search goes on outwards,
    // thinner the farther it goes: the map grows without end, so there is
    // always land further out.
    // On trial ('farSettle'): without a gap too, the search goes on outwards
    // when the land near home is taken, instead of the settler waiting.
    final rings = gap <= 0
        ? [
            (6, 14, 2),
            (15, 24, 2),
            if (AiExperiment.trial(s.playerId, 'farSettle')) ...[(25, 45, 3), (46, 80, 4)],
          ]
        : [
            (apart, gap + 10, 2),
            (gap + 11, gap + 24, 2),
            if (AiExperiment.trial(s.playerId, 'rings')) ...[(gap + 25, gap + 45, 3), (gap + 46, gap + 80, 4)],
          ];
    for (final radius in rings) {
      final scored = <(double, Position)>[];
      for (var d = radius.$1; d <= radius.$2; d += 1) {
        for (final p in scan.ring(home.position, d)) {
          if ((p.x + p.y) % radius.$3 != 0) continue; // sample every other (or third, fourth) tile
          if (!_siteOk(scan.tile(p), v)) continue;
          // Two settlers on the way (next logic) do not go for the same land.
          if (mem.settleTargets.entries.any((e) =>
              e.key != unit.id && e.value.manhattanDistance(p) < apart)) {
            continue;
          }
          scored.add((_score(p, unit, v, scan), p));
        }
      }
      scored.sort((a, b) => b.$1.compareTo(a.$1));
      // Only settle where the settler can actually walk: check the best few.
      for (final c in scored.take(6)) {
        if (PathFinder.path(s.state, unit, c.$2, maxNodes: radius.$2 > 24 + gap ? 12000 : 3000) != null) return c.$2;
      }
    }
    if (gap <= 0) return null;
    // With a wide gap the rings around the home city may hold no free land
    // the settler can reach: the nearest one it can walk to, then.
    return scan.nearestReachable(unit, unit.position, gap + 24, (t) =>
        _siteOk(t, v) &&
        !mem.settleTargets.entries.any((e) => e.key != unit.id && e.value.manhattanDistance(t.position) < apart));
  }

  /// On trial: what a water tile near a city site costs, and what open water
  /// within reach (a harbour) is worth.
  static const double coastWater = 0.1;
  static const double coastBonus = 4.0;

  /// With a city gap the game asks for, the search for land keeps to it (in
  /// rings that start at the gap, settlers on the way kept that far apart, and
  /// the nearest free land the settler can reach when the rings hold none).
  /// Measured against the search that ignored the gap (64 players, gap 12 and
  /// 16, 1000 rounds): wins 25 % against 20 %, out 8 % against 13 %, cities
  /// held 57 % against 43 %. Without a gap, nothing changes.
  bool get _gapAware => s.state.cityGap > 0;

  double _score(Position p, Unit unit, AiView v, MapScan scan) {
    var score = 0.0;
    final coastal = AiExperiment.trial(s.playerId, 'coast');
    var harbourSite = false;
    for (var dx = -3; dx <= 3; dx++) {
      for (var dy = -3; dy <= 3; dy++) {
        if (dx.abs() + dy.abs() > 3) continue;
        final t = scan.tile(Position(x: p.x + dx, y: p.y + dy));
        if (t.type == TileType.water) {
          // On trial: open water near the city is a harbour, fish and boats,
          // not land lost; only a little less to harvest.
          if (coastal) {
            score -= coastWater;
            if (!harbourSite && s.state.map.isOpenWater(p.x + dx, p.y + dy)) harbourSite = true;
            continue;
          }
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
    if (harbourSite) score += coastBonus;
    score -= 0.35 * unit.position.manhattanDistance(p);
    for (final e in v.enemyBuildings) {
      final d = e.position.manhattanDistance(p);
      if (d < 14) score -= (14 - d) * 0.5;
    }
    return score;
  }
}
