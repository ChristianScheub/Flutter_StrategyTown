import 'package:game_core/ai_support.dart';

import '../../actions/build_helper.dart';
import '../../analysis/event_outlook.dart';
import '../../analysis/work_sites.dart';
import '../../dials/ai_profile.dart';
import '../../perception/ai_view.dart';
import '../../perception/unit_places.dart';
import '../../planning/ai_plan.dart';
import '../ai_module.dart';

/// Farmers, lumberjacks and miners: build the economy's buildings (which
/// uses the worker up) and otherwise harvest resources from the map.
base class EconomyModule extends AiModule {
  final AiPlan plan;

  EconomyModule(super.t) : plan = t.plan;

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

  /// What the buildings bring a round, looked up once a turn when first asked.
  late final ResourcesCollection _income =
      s.state.collectResourcesForPlayer(s.playerId, ResourcesCollection.empty());

  /// By hand it would add under 1 %, and every walk and harvest is work for the game (see [WorkSites.handShare]).
  bool _notWorthIt(Unit unit, ResourceType resource) =>
      plan.playsToWin &&
      AiExperiment.onFor('leaveHarvest', s.playerId) &&
      unit is HarvesterUnit &&
      WorkSites.leftToBuildings(
          _income, resource, (unit as HarvesterUnit).getHarvestAmount(resource) * unit.actionsLeft);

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

    if (_harvestTurn(unit, _nearResource(unit, unit.position, _resources(unit, v).first))) return;
    // Nothing to harvest: put the worker to use building, even beyond the target.
    final extraAllowed = v.buildingCount(type) < _target(type) * 2;
    if (extraAllowed && plan.canSpend(v, cost) && !mem.builders.contains(unit.id)) {
      mem.builders.add(unit.id);
      if (_buildTurn(unit, type, v)) return;
    }
    // A lumberjack or miner with no site either walks to work elsewhere.
    if (unit.type != UnitType.farmer) _harvestTurn(unit, _workElsewhere(unit, v));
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
    bool free(Tile t) => !taken.contains(t.position) && WorkSites.canBuild(scan, s.playerId, type, t);
    final mud = type == BuildingType.farm && EventOutlook.mudFirst(s.state, s.playerId);
    final crater = type == BuildingType.mine && EventOutlook.craterFirst(s.state, s.playerId);

    // Try the city that has the least of this building first, then the others,
    // so every city grows instead of only the capital.
    for (final city in v.economyCities(unit.position, type: type)) {
      // Events: the mud of a flood, the iron of a crater.
      final special = mud
          ? scan.nearestReachable(unit, city.position, 9,
              (t) => EventOutlook.mud(s.state, t) && free(t))
          : crater
              ? scan.nearestReachable(unit, city.position, 14, (t) => EventOutlook.crater(t) && free(t))
              : null;
      if (special != null) return special;
      final Position? site;
      switch (type) {
        case BuildingType.farm:
          // Wheat is no building site of a city, so the fields next to the
          // centre count too.
          site = scan.nearestReachable(unit, city.position, WorkSites.fieldRadius, free);
        case BuildingType.lumberCamp:
          site = scan.nearestReachable(unit, city.position, WorkSites.siteRadius, free);
        default:
          final preferred = v.scarceMineral;
          site = scan.nearestReachable(
                  unit, city.position, WorkSites.siteRadius, (t) => t.resourceType == preferred && free(t)) ??
              scan.nearestReachable(unit, city.position, WorkSites.siteRadius, free);
      }
      if (site != null) return site;
    }
    return null;
  }

  /// What [unit] harvests, what it takes first at the front.
  List<ResourceType> _resources(Unit unit, AiView v) => switch (unit.type) {
        UnitType.farmer => const [ResourceType.food],
        UnitType.lumberjack => const [ResourceType.wood],
        _ => v.scarceMineral == ResourceType.iron
            ? const [ResourceType.iron, ResourceType.stone]
            : const [ResourceType.stone, ResourceType.iron],
      };

  /// The nearest tile round [at] where [unit] finds [resource], unless that is not worth it. With [onlyOwnOrFree] the
  /// land of other players is passed over.
  Position? _nearResource(Unit unit, Position at, ResourceType resource, {bool onlyOwnOrFree = false}) {
    // Like a field that is not there: the worker may be put to building instead.
    if (_notWorthIt(unit, resource)) return null;
    final scan = MapScan(s.state);
    return scan.nearestReachable(
        unit,
        at,
        WorkSites.harvestRadius,
        (t) =>
            WorkSites.canHarvest(scan, s.playerId, t, resource) &&
            (!onlyOwnOrFree || WorkSites.ownOrFree(s.state, s.playerId, t)));
  }

  /// Work that is not at hand: the other mineral near by, and only without any a resource round one of the cities. A
  /// worker does not leave a deposit beside it for one far off, and of those it takes the nearest, so that it does not
  /// turn back on the way when another mineral is the short one.
  Position? _workElsewhere(Unit unit, AiView v) {
    final resources = _resources(unit, v);
    for (final resource in resources.skip(1)) {
      final near = _nearResource(unit, unit.position, resource);
      if (near != null) return near;
    }
    Position? best;
    var bestFar = 1 << 30;
    for (final city in v.economyCities(unit.position)) {
      for (final resource in resources) {
        final there = _nearResource(unit, city.position, resource, onlyOwnOrFree: true);
        if (there == null) continue;
        final far = unit.position.manhattanDistance(there);
        if (far < bestFar || far == bestFar && (there.y < best!.y || there.y == best.y && there.x < best.x)) {
          best = there;
          bestFar = far;
        }
      }
    }
    return best;
  }

  /// Walk to [target] and harvest there. Returns false without one.
  bool _harvestTurn(Unit unit, Position? target) {
    if (target == null) return false;
    final scan = MapScan(s.state);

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
