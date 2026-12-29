import '../../rules/path_finder.dart';
import '../../rules/movement_rules.dart';
import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../rules/build_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import '../../models/resource/resources_collection.dart';
import '../../models/units/unit_abilities.dart';
import 'ai_view.dart';
import 'build_helper.dart';
import 'event_response.dart';
import '../../rules/map_scan.dart';
import 'unit_places.dart';

/// Farmers, lumberjacks and miners: build the economy's buildings (which
/// uses the worker up) and otherwise harvest resources from the map.
class EconomyModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  EconomyModule(this.s, this.mem, this.plan);

  static const _workerTypes = {UnitType.farmer, UnitType.lumberjack, UnitType.miner};

  static BuildingType buildingFor(UnitType t) => switch (t) {
        UnitType.farmer => BuildingType.farm,
        UnitType.lumberjack => BuildingType.lumberCamp,
        _ => BuildingType.mine,
      };

  int _target(BuildingType t) => switch (t) {
        BuildingType.farm => plan.farmsTarget,
        BuildingType.lumberCamp => plan.lumberTarget,
        _ => plan.minesTarget,
      };

  /// A worker of a player that plays to win leaves a resource alone once the
  /// buildings bring this many times what it could harvest this turn: by hand it
  /// would add under 1 %, and every walk and harvest is work for the game.
  static const handShare = 100;

  /// What the buildings bring a round, looked up once a turn when first asked.
  late final ResourcesCollection _income =
      s.state.collectResourcesForPlayer(s.playerId, ResourcesCollection.empty());

  bool _notWorthIt(Unit unit, ResourceType resource) =>
      plan.playsToWin &&
      AiExperiment.onFor('leaveHarvest', s.playerId) &&
      unit is HarvesterUnit &&
      _income.getAmount(resource) >=
          handShare * (unit as HarvesterUnit).getHarvestAmount(resource) * unit.actionsLeft;

  void run() {
    final ids = AiView(s.state, s.playerId)
        .myUnits
        .where((u) => _workerTypes.contains(u.type))
        .map((u) => u.id)
        .toList();
    for (final id in ids) {
      final unit = UnitPlaces.find(s.state.units, id);
      if (unit == null || !unit.canAct) continue;
      _work(unit);
    }
  }

  void _work(Unit unit) {
    final v = AiView(s.state, s.playerId);
    final type = buildingFor(unit.type);
    final cost = baseBuildingCosts[type] ?? const {};

    if (!mem.builders.contains(unit.id)) {
      final sameKind = v.unitsOf(unit.type).where((u) => mem.builders.contains(u.id)).length;
      if (v.buildingCount(type) + sameKind < _target(type) && plan.canSpend(v, cost)) {
        mem.builders.add(unit.id);
      }
    }

    if (mem.builders.contains(unit.id)) {
      if (!plan.canSpend(v, cost)) {
        mem.builders.remove(unit.id);
        mem.buildSites.remove(unit.id);
      } else if (_buildTurn(unit, type, v)) {
        return;
      }
    }

    if (!_harvestTurn(unit, v)) {
      // Nothing to harvest: put the worker to use building, even beyond the target.
      final extraAllowed = v.buildingCount(type) < _target(type) * 2;
      if (extraAllowed && plan.canSpend(v, cost) && !mem.builders.contains(unit.id)) {
        mem.builders.add(unit.id);
        _buildTurn(unit, type, v);
      }
    }
  }

  /// Returns true if the unit spent its turn on building (or walking to a site).
  bool _buildTurn(Unit unit, BuildingType type, AiView v) {
    var site = mem.buildSites[unit.id];
    final scan = MapScan(s.state);
    if (site == null || !_siteStillValid(scan.tile(site), type) || BuildRules.zoneError(s.state, s.playerId, type, site) != null) {
      site = _findSite(unit, type, v, scan);
      if (site == null) {
        mem.builders.remove(unit.id);
        mem.buildSites.remove(unit.id);
        return false;
      }
      mem.buildSites[unit.id] = site;
    }
    final built = BuildHelper.goAndBuild(s, unit, type, site);
    if (!built && unit.position != site && UnitPlaces.find(s.state.units, unit.id)?.position == unit.position) {
      // A new claim can isolate an otherwise valid target. Release it so
      // next turn searches the currently reachable side of the border.
      mem.buildSites.remove(unit.id);
    }
    return true;
  }

  bool _siteStillValid(Tile t, BuildingType type) => switch (type) {
        BuildingType.farm => t.canBuildFarm(),
        BuildingType.lumberCamp => t.canBuildLumberCamp(),
        _ => t.canBuildMine(),
      };

  Position? _findSite(Unit unit, BuildingType type, AiView v, MapScan scan) {
    if (v.myCities.isEmpty) return null;
    final taken = mem.buildSites.values.toSet();
    bool free(Tile t) =>
        !taken.contains(t.position) &&
        !scan.hostileUnitAt(t.position, s.playerId) &&
        BuildRules.zoneError(s.state, s.playerId, type, t.position) == null &&
        !EventResponse.floodSite(s.state, s.playerId, t.position);
    final mud = type == BuildingType.farm && EventResponse.mudFirst(s.state, s.playerId);
    final crater = type == BuildingType.mine && EventResponse.craterFirst(s.state, s.playerId);

    // Try the city that has the least of this building first, then the others,
    // so every city grows instead of only the capital.
    for (final city in v.economyCities(unit.position, type: type)) {
      // Events: the mud of a flood, the iron of a crater.
      final special = mud
          ? scan.nearestReachable(unit, city.position, 9,
              (t) => t.canBuildFarm() && EventResponse.mud(s.state, t) && free(t))
          : crater
              ? scan.nearestReachable(unit, city.position, 14, (t) => t.canBuildMine() && EventResponse.crater(t) && free(t))
              : null;
      if (special != null) return special;
      final Position? site;
      switch (type) {
        case BuildingType.farm:
          // Wheat is no building site of a city, so the fields next to the
          // centre count too.
          site = scan.nearestReachable(
              unit, city.position, 9, (t) => t.canBuildFarm() && free(t));
        case BuildingType.lumberCamp:
          site = scan.nearestReachable(
              unit, city.position, 14, (t) => t.canBuildLumberCamp() && free(t));
        default:
          final preferred = v.scarceMineral;
          site = scan.nearestReachable(unit, city.position, 14,
                  (t) => t.canBuildMine() && t.resourceType == preferred && free(t)) ??
              scan.nearestReachable(
                  unit, city.position, 14, (t) => t.canBuildMine() && free(t));
      }
      if (site != null) return site;
    }
    return null;
  }

  /// Walk to the nearest suitable resource tile and harvest. Returns true if
  /// the unit found something to do.
  bool _harvestTurn(Unit unit, AiView v) {
    final resource = switch (unit.type) {
      UnitType.farmer => ResourceType.food,
      UnitType.lumberjack => ResourceType.wood,
      _ => v.scarceMineral,
    };
    // Like a field that is not there: the worker may be put to building instead.
    if (_notWorthIt(unit, resource)) return false;
    final scan = MapScan(s.state);
    final target = scan.nearestReachable(
        unit,
        unit.position,
        12,
        (t) =>
            t.resourceType == resource &&
            t.resourceAmount > 0 &&
            t.isWalkable &&
            !scan.hostileUnitAt(t.position, s.playerId));
    if (target == null) return false;

    final dist = unit.position.manhattanDistance(target);
    if (dist > 0) {
      if (dist <= MovementRules.reachBudget(s.state, unit, reserve: 1) ||
          dist <= MovementRules.maxReach(s.state, unit, reserve: 1) &&
              PathFinder.reachable(s.state, unit, unit.actionsLeft - 1).containsKey(target)) {
        s.move(unit.id, target);
      } else {
        final step = scan.stepToward(unit, target);
        if (step != null) s.move(unit.id, step);
        return true;
      }
    }
    for (var i = 0; i < 6; i++) {
      if (!s.harvest(unit.id)) break;
    }
    return true;
  }
}
