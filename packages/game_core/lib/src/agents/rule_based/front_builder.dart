import '../../models/game/diplomacy.dart';
import '../../models/game/game_state.dart';
import '../../models/buildings/building.dart';
import '../../models/buildings/wall.dart';
import '../../models/map/position.dart';
import '../../models/map/tile_map.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';
import '../../rules/build_rules.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_threat.dart';
import 'ai_view.dart';
import 'build_helper.dart';
import 'map_scan.dart';

/// Commanders and architects: build barracks, towers and walls where they are
/// needed. Barracks go to the front city (short way for the soldiers, but not
/// at the very edge), towers between that city and the enemy, and walls only
/// where a what-if check shows they really block or lengthen the way in.
class FrontBuilder {
  final AgentSession s;
  final AiPlan plan;

  /// Architects the research side is using this turn.
  final Set<String> skip;

  FrontBuilder(this.s, this.plan, {this.skip = const {}});

  /// Builders do not work where enemy fighters are this close.
  static const _dangerRadius = 6;

  void run() {
    final v = AiView(s.state, s.playerId);
    if (v.myCities.isEmpty) return;
    _commanders(v);
    _architects(v);
  }

  Unit? _unit(String id) => GameState.unitById(s.state.units, id);

  bool _unsafe(AiView v, Position p) => v.visibleEnemyUnits.any((u) =>
      u.isCombatUnit && u.type != UnitType.commander &&
      u.position.manhattanDistance(p) <= _dangerRadius);

  // ---- commanders: barracks ---------------------------------------------------

  void _commanders(AiView v) {
    for (final c in v.unitsOf(UnitType.commander)) {
      final unit = _unit(c.id);
      if (unit == null || !unit.canAct) continue;
      final wanted = v.buildingCount(BuildingType.barracks) < plan.barracksTarget &&
          v.canAfford(baseBuildingCosts[BuildingType.barracks]!);
      if (!wanted || _unsafe(v, unit.position)) {
        _idle(unit, v);
        continue;
      }
      final city = _barracksCity(v, unit);
      final site = _site(unit, city, _enemyPoint(v, city), (t) => MapScan(s.state).canPlace(s.playerId, BuildingType.barracks, t.position, spareCityRoom: true), 2, 5, v);
      if (site != null) {
        BuildHelper.goAndBuild(s, unit, BuildingType.barracks, site);
      } else {
        _idle(unit, v);
      }
    }
  }

  /// The front city, unless it is too exposed (then the next one back).
  Building _barracksCity(AiView v, Unit unit) {
    final front = v.frontCity;
    if (front == null) return v.nearestCity(unit.position) ?? v.myCities.first;
    if (v.citySafety(front) >= 6) return front;
    final byDistance = [...v.myCities]..sort((a, b) => v.citySafety(b).compareTo(v.citySafety(a)));
    return byDistance.first;
  }

  // ---- architects: towers and walls ------------------------------------------

  void _architects(AiView v) {
    var watching = false;
    for (final a in v.unitsOf(UnitType.architect)) {
      final unit = _unit(a.id);
      if (unit == null || !unit.canAct || skip.contains(a.id)) continue;
      if (plan.posture == Posture.calm && v.turn < 60) {
        _idle(unit, v);
        continue;
      }
      final front = v.frontCity ?? v.nearestCity(unit.position) ?? v.myCities.first;
      if (_unsafe(v, unit.position)) {
        _idle(unit, v);
        continue;
      }
      final towerCost = baseBuildingCosts[BuildingType.defensiveTower]!;
      if (!watching && _watch(v, unit, front, towerCost)) {
        watching = true;
        continue;
      }
      final wallCost = baseBuildingCosts[BuildingType.wall]!;

      if (v.buildingCount(BuildingType.defensiveTower) < _wantTowers(v) &&
          plan.canSpend(v, towerCost)) {
        final site = _site(unit, front, _enemyPoint(v, front), (t) => MapScan(s.state).canPlace(s.playerId, BuildingType.barracks, t.position, spareCityRoom: true), 2, 4, v);
        if (site != null && !_unsafe(v, site)) {
          BuildHelper.goAndBuild(s, unit, BuildingType.defensiveTower, site);
          continue;
        }
      }
      // Walls: only with stone to spare, and only where they change the way in.
      if (plan.posture != Posture.calm &&
          v.amount(ResourceType.stone) >= wallCost[ResourceType.stone]! + 150 &&
          plan.canSpend(v, wallCost) &&
          v.buildingsNear(front.position, radius: 9, type: BuildingType.wall) < 14) {
        final site = _wallSite(v, front);
        if (site != null && !_unsafe(v, site)) {
          BuildHelper.goAndBuild(s, unit, BuildingType.wall, site);
          continue;
        }
      }
      _idle(unit, v);
    }
  }

  /// With fog of war a city sees [Vision.sight] tiles only: one tower on the
  /// way to the nearest known enemy, [watchReach] tiles out from the front
  /// city, sees an army coming long before it is at the gates. Not where the
  /// enemy is near anyway ([watchFrom]), and not twice.
  bool _watch(AiView v, Unit unit, Building front, Map<ResourceType, int> cost) {
    if (!s.state.fogOfWar || !AiExperiment.fogNew(s.playerId)) return false;
    final enemy = _enemyPoint(v, front);
    if (enemy == null) return false;
    final from = front.position;
    final d = from.manhattanDistance(enemy);
    if (d < watchFrom) return false;
    final t = watchReach / d;
    final spot = Position(
        x: from.x + ((enemy.x - from.x) * t).round(), y: from.y + ((enemy.y - from.y) * t).round());
    if (v.myBuildings.any((b) => b.position.manhattanDistance(spot) <= 6)) return false;
    if (!plan.canSpend(v, cost)) return false;
    final scan = MapScan(s.state);
    final site = scan.nearestReachable(unit, spot, 4,
        (tile) => scan.canPlace(s.playerId, BuildingType.defensiveTower, tile.position));
    if (site == null || _unsafe(v, site)) return false;
    BuildHelper.goAndBuild(s, unit, BuildingType.defensiveTower, site);
    return true;
  }

  static const int watchReach = 12;
  static const int watchFrom = 26;

  int _wantTowers(AiView v) {
    final cities = v.myCities.length;
    return switch (plan.posture) {
      Posture.calm => v.turn >= 60 ? 1 : 0,
      Posture.wary => 1 + cities ~/ 3,
      Posture.defensive => 2 + cities ~/ 2,
    };
  }

  /// A wall tile that, in a what-if copy of the game, blocks the enemy's way to
  /// the front city or makes it clearly longer. Null if no wall would help.
  Position? _wallSite(AiView v, Building front) {
    final owner = _nearestEnemyOwner(v, front);
    if (owner == null) return null;
    final from = v.nearestEnemyAssetTo(owner, front.position);
    if (from == null) return null;
    final probe = UnitFactory.createUnit(UnitType.soldierTroop, from, ownerID: owner);
    final world = s.state.copyWith(units: [probe]); // only the probe: units do not matter here
    final route = _route(world, owner, from, front.position,
        () => PathFinder.path(world, probe, front.position, maxNodes: 8000));
    if (route == null) return null; // already sealed off
    final band = route
        .where((p) {
          final d = p.manhattanDistance(front.position);
          return d >= 4 && d <= 7;
        })
        .toList();

    Position? best;
    var bestGain = 0;
    for (final p in band.take(10)) {
      final tile = world.map.getTile(p);
      if (tile.hasBuilding || !tile.isWalkable) continue;
      if (BuildRules.zoneError(world, s.playerId, BuildingType.wall, p) != null) continue;
      final wall = Wall.create(p, ownerID: s.playerId);
      final length = _detourLength(world, owner, from, front.position, p, s.playerId, () {
        final hypo = world.copyWith(
          map: world.map.withTile(tile.copyWith(hasBuilding: true)),
          buildings: [...world.buildings, wall],
        );
        return PathFinder.path(hypo, probe, front.position, maxNodes: 8000)?.length;
      });
      final gain = length == null ? 1000 : length - route.length;
      if (gain > bestGain) {
        bestGain = gain;
        best = p;
      }
    }
    return bestGain >= 4 ? best : null;
  }

  /// The length of the way from [from] to [target] in the game [world] with a
  /// wall of [wallOwner] more at [wall] ([search] finds it). Architects of one player ask the
  /// same again and again while the buildings, the map and the diplomacy stay
  /// the same objects, so the answers are kept for those.
  static int? _detourLength(GameState world, String owner, Position from, Position target,
      Position wall, String wallOwner, int? Function() search) {
    final known = _known(world).detours;
    final key = (owner, from, target, wall, wallOwner);
    if (known.containsKey(key)) return known[key];
    return known[key] = search();
  }

  /// The way from [from] to [target] in the game [world] without a wall more
  /// ([search] finds it), kept like the detours.
  static List<Position>? _route(GameState world, String owner, Position from, Position target,
      List<Position>? Function() search) {
    final known = _known(world).routes;
    final key = (owner, from, target);
    if (known.containsKey(key)) return known[key];
    return known[key] = search();
  }

  static _Ways _known(GameState world) {
    final last = _detours;
    if (last != null &&
        identical(last.buildings, world.buildings) &&
        identical(last.map, world.map) &&
        identical(last.diplomacy, world.diplomacy)) {
      return last;
    }
    return _detours = _Ways(world.buildings, world.map, world.diplomacy);
  }

  static _Ways? _detours;

  // ---- helpers ---------------------------------------------------------------

  String? _nearestEnemyOwner(AiView v, Building city) {
    String? best;
    var bestD = 1 << 30;
    for (final o in v.enemyOwners) {
      final target = v.nearestEnemyAssetTo(o, city.position);
      if (target == null) continue;
      final d = city.position.manhattanDistance(target);
      if (d < bestD) {
        bestD = d;
        best = o;
      }
    }
    return best;
  }

  /// Where the enemy is, as seen from [city], or null if there is none.
  Position? _enemyPoint(AiView v, Building city) {
    final owner = _nearestEnemyOwner(v, city);
    return owner == null ? null : v.nearestEnemyAssetTo(owner, city.position);
  }

  /// The best buildable tile around [city]: closest to [toward] (the enemy side)
  /// if given, otherwise closest to the city; only tiles the builder can reach.
  Position? _site(Unit unit, Building city, Position? toward, bool Function(Tile) test,
      int minR, int maxR, AiView v) {
    final scan = MapScan(s.state);
    final candidates = <(int, Position)>[];
    for (var d = minR; d <= maxR; d++) {
      for (final p in scan.ring(city.position, d)) {
        if (!test(scan.tile(p)) || scan.hostileUnitAt(p, s.playerId)) continue;
        candidates.add((toward == null ? d : p.manhattanDistance(toward), p));
      }
    }
    candidates.sort((a, b) => a.$1.compareTo(b.$1));
    for (final c in candidates.take(6)) {
      if (PathFinder.path(s.state, unit, c.$2, maxNodes: 1500) != null) return c.$2;
    }
    // A crowded city: try the others.
    for (final other in v.myCities) {
      if (other.id == city.id) continue;
      final site = scan.nearestReachable(unit, other.position, 9, test, minRadius: 2);
      if (site != null) return site;
    }
    return null;
  }

  void _idle(Unit unit, AiView v) {
    // Stay in a safe city rather than at the front.
    final cities = v.economyCities(unit.position);
    if (cities.isEmpty) return;
    final home = cities.first;
    if (unit.position.manhattanDistance(home.position) > 3) {
      final step = MapScan(s.state).stepToward(unit, home.position);
      if (step != null) s.move(unit.id, step);
    }
  }
}

/// Ways worked out for one set of buildings, map and diplomacy.
class _Ways {
  final List<Building> buildings;
  final TileMap map;
  final Diplomacy diplomacy;
  final Map<(String, Position, Position, Position, String), int?> detours = {};
  final Map<(String, Position, Position), List<Position>?> routes = {};

  _Ways(this.buildings, this.map, this.diplomacy);
}
