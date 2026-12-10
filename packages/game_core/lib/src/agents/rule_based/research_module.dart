import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
import '../../models/research/technology.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_abilities.dart';
import '../../rules/build_rules.dart';
import '../../rules/path_finder.dart';
import '../../rules/research_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_threat.dart';
import 'ai_view.dart';
import 'build_helper.dart';
import 'map_scan.dart';

/// The research side of the AI: an architect builds the library, universities
/// and the bonus buildings in a safe city, and idle universities get a
/// technology from a fixed priority list. Only runs for levels that research.
class ResearchModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  ResearchModule(this.s, this.mem, this.plan);

  /// What the AI wants to learn, roughly in this order: the economy first,
  /// then arms and defence, then the later ages. From the sea it takes fishing
  /// and the warship, from the air flight, transport planes, paratroopers,
  /// fighters, bombers and anti-air (mines and the cruiser it does not research
  /// on purpose).
  static const priority = [
    'tools', 'writing', 'milling', 'sawmilling', 'quarrying', 'granaries',
    'bronze_weapons', 'archery', 'masonry', 'ironworking', 'medicine',
    'mathematics', 'watchtowers', 'horseback_riding', 'siege_engineering', 'mercenaries',
    'drill', 'steel_armour', 'composite_bows', 'trade', 'gunpowder', 'forestry',
    'shipbuilding', 'fishing', 'crop_rotation', 'deep_mining', 'standing_army',
    'cavalry_charge', 'artillery', 'supply_lines', 'siege_crews', 'cavalry_tactics',
    'fortification', 'engineering',
    // The sky and the sea open up as soon as the age allows.
    'flight', 'air_transport', 'paratroopers', 'electricity', 'radar', 'fighters',
    'bombers', 'anti_air',
    'rifled_weapons', 'sharpshooters', 'modern_logistics', 'heavy_ordnance',
    'combustion', 'cavalry_doctrine', 'armoured_warfare', 'modern_medicine',
    'navigation', 'naval_supremacy',
  ];

  /// Technologies that matter more when the AI feels threatened.
  static const _martial = {
    'bronze_weapons', 'archery', 'masonry', 'ironworking', 'watchtowers', 'drill',
    'steel_armour', 'composite_bows', 'gunpowder', 'fortification', 'standing_army',
  };

  /// Kept back when paying for research or buildings of the research side.
  static const _reserve = {
    ResourceType.wood: 120,
    ResourceType.stone: 80,
    ResourceType.iron: 40,
    ResourceType.food: 100,
  };

  void run() {
    if (!plan.wantsResearch) return;
    var v = AiView(s.state, s.playerId);
    if (v.myCities.isEmpty) return;
    if (_saveLibrary(v)) v = AiView(s.state, s.playerId);
    _buildHome(v);
    _research(AiView(s.state, s.playerId));
  }

  // ---- buildings --------------------------------------------------------------

  /// Next logic ('saveLibrary'): all research lives in the library and is
  /// lost at the end of the round in which it falls. An enemy that takes it
  /// early in a round leaves me my turn: an architect that can reach a free
  /// tile and build there at once puts up a new library before the round
  /// ends, as far from the enemy as it can. True if it was built.
  bool _saveLibrary(AiView v) {
    if (!plan.next || !AiExperiment.on('saveLibrary')) return false;
    if (v.buildingCount(BuildingType.library) > 0) return false;
    if (s.state.researchOf(s.playerId).completed.isEmpty) return false;
    if (!v.canAfford(ResearchRules.buildCost(s.state, s.playerId, BuildingType.library))) return false;
    final scan = MapScan(s.state);
    final enemies = v.visibleEnemyUnits.where((u) => u.isCombatUnit).toList();
    int danger(Position p) => enemies.isEmpty
        ? 0
        : -enemies.map((u) => u.position.manhattanDistance(p)).reduce((a, b) => a < b ? a : b);
    for (final builder in v.unitsOf(UnitType.architect).where((a) => a.canAct)) {
      if (builder is! BuilderUnit) continue;
      final reach = builder.actionsLeft - (builder as BuilderUnit).getBuildActionCost(BuildingType.library);
      if (reach < 0) continue;
      final sites = <Position>[
        for (var d = 0; d <= reach; d++)
          for (final p in scan.ring(builder.position, d))
            if (scan.tile(p).canBuildOn && !v.underTowerFire(p)) p,
      ]..sort((a, b) => danger(a).compareTo(danger(b)));
      for (final site in sites.take(8)) {
        if (site == builder.position) {
          if (s.build(builder.id, BuildingType.library)) return true;
          continue;
        }
        final route = PathFinder.path(s.state, builder, site);
        if (route == null || route.length > reach) continue;
        if (s.move(builder.id, site) && s.build(builder.id, BuildingType.library)) {
          mem.buildSites.remove(builder.id);
          mem.homeProject.remove(builder.id);
          return true;
        }
      }
    }
    return false;
  }

  /// The next building of the research side, or null when nothing is missing.
  BuildingType? _nextProject(AiView v) {
    if (v.buildingCount(BuildingType.library) == 0) return BuildingType.library;
    // Two universities first, then what the technologies unlock (harbour,
    // airfield, flak), and only then the rest of the universities.
    // The improved logic, with the market to pay for them, runs more universities.
    final universities = plan.advanced && AiExperiment.on('universities')
        ? (2 + v.myCities.length ~/ 2).clamp(2, 6)
        : (1 + v.myCities.length ~/ 2).clamp(1, 4);
    final earlyUniversities = universities < 2 ? universities : 2;
    if (v.buildingCount(BuildingType.university) < earlyUniversities) return BuildingType.university;
    final done = s.state.researchOf(s.playerId).completed;
    const bonus = [
      (BuildingType.mill, 'milling', BuildingType.farm, 4),
      (BuildingType.sawmill, 'sawmilling', BuildingType.lumberCamp, 2),
      (BuildingType.masonsLodge, 'quarrying', BuildingType.mine, 2),
    ];
    for (final (building, tech, source, needs) in bonus) {
      if (done.contains(tech) && v.buildingCount(building) < 2 && v.buildingCount(source) >= needs) {
        return building;
      }
    }
    // The market turns idle food into iron, stone and wood (improved logic).
    if (plan.advanced &&
        AiExperiment.on('trade') &&
        done.contains('trade') &&
        v.buildingCount(BuildingType.market) == 0) {
      return BuildingType.market;
    }
    // Sea and sky, once the technologies are there.
    if (done.contains('fishing') &&
        v.buildingCount(BuildingType.harbour) < (v.myCities.length >= 5 ? 2 : 1) &&
        v.turn >= mem.harbourRetryTurn) {
      return BuildingType.harbour;
    }
    // One airfield per few cities, and another when the aircraft cannot reach
    // the target from the ones it has (fuel range plus a drop of 4).
    final airfields = v.buildingCount(BuildingType.airfield);
    final goal = _airGoal(v, v.myCities.first.position);
    final tooFar = goal != null &&
        airfields > 0 &&
        v.myBuildings
            .where((b) => b.type == BuildingType.airfield)
            .every((b) => b.position.manhattanDistance(goal) > 14);
    if (done.contains('flight') &&
        airfields < (tooFar ? 3 : (1 + v.myCities.length ~/ 4).clamp(1, 3)) &&
        v.army.length >= 4) {
      return BuildingType.airfield;
    }
    if (done.contains('anti_air') &&
        v.enemyAirSeen &&
        v.buildingCount(BuildingType.flakTower) < v.myCities.length.clamp(1, 3)) {
      return BuildingType.flakTower;
    }
    if (v.buildingCount(BuildingType.university) < universities) return BuildingType.university;
    return null;
  }

  /// Where the AI wants to strike: the target of the player it attacks, or the
  /// nearest enemy asset.
  Position? _airGoal(AiView v, Position from) {
    final owner = plan.targetOwner;
    return owner == null ? null : v.attackTargetOf(owner, from);
  }

  /// A site for an airfield as near the target as my cities allow (so the
  /// fuel range and the paratroopers' jump reach it), outside tower fire.
  Position? _airfieldSite(AiView v, Unit builder, MapScan scan) {
    final goal = _airGoal(v, builder.position);
    final cities = [...v.myCities.where((c) => !v.underTowerFire(c.position))];
    if (cities.isEmpty) return null;
    if (goal == null) {
      final origin = v.frontCity ?? cities.first;
      return scan.nearestReachable(builder, origin.position, 8, (t) => t.canBuildOn, minRadius: 2);
    }
    cities.sort((a, b) => a.position.manhattanDistance(goal).compareTo(b.position.manhattanDistance(goal)));
    final city = cities.first.position;
    final tiles = <Position>[];
    for (var d = 2; d <= 8; d++) {
      for (final p in scan.ring(city, d)) {
        if (scan.tile(p).canBuildOn && !v.underTowerFire(p)) tiles.add(p);
      }
    }
    tiles.sort((a, b) => a.manhattanDistance(goal).compareTo(b.manhattanDistance(goal)));
    for (final p in tiles.take(6)) {
      if (p == builder.position || PathFinder.path(s.state, builder, p, maxNodes: 1500) != null) return p;
    }
    return null;
  }

  /// Where [type] should go: harbours on the coast, airfields at the front
  /// city, flak towers in the city with the fewest, the rest near a safe city.
  Position? _findSite(AiView v, Unit builder, BuildingType type, MapScan scan) {
    switch (type) {
      case BuildingType.harbour:
        final cities = v.economyCities(builder.position);
        if (cities.isEmpty) return null;
        final site = scan.nearestReachable(
            builder, cities.first.position, 14, (t) => t.canBuildOn && BuildRules.touchesWater(s.state, t.position));
        if (site == null) mem.harbourRetryTurn = v.turn + 20; // no coast near: look again later
        return site;
      case BuildingType.airfield:
        return _airfieldSite(v, builder, scan);
      case BuildingType.flakTower:
        final cities = v.citiesNeedingGrowth(builder.position, type: BuildingType.flakTower);
        return scan.nearestReachable(builder, cities.first.position, 5, (t) => t.canBuildOn, minRadius: 1);
      default:
        final cities = v.economyCities(builder.position);
        if (cities.isEmpty) return null;
        return scan.nearestReachable(builder, cities.first.position, 8, (t) => t.canBuildOn, minRadius: 2);
    }
  }

  bool _affordable(AiView v, Map<ResourceType, int> cost) =>
      cost.entries.every((e) => v.amount(e.key) - e.value >= (_reserve[e.key] ?? 0)) &&
      plan.canSpend(v, cost);

  void _buildHome(AiView v) {
    final type = _nextProject(v);
    if (type == null) return;
    final cost = ResearchRules.buildCost(s.state, s.playerId, type);
    // A project already under way (the architect is walking to its site).
    final architects = v.unitsOf(UnitType.architect).where((a) => a.canAct).toList();
    if (architects.isEmpty) return;
    final Unit builder = architects.firstWhere(
        (a) => mem.homeProject[a.id] == type, orElse: () => architects.first);
    final underway = mem.homeProject[builder.id] == type && mem.buildSites.containsKey(builder.id);
    // Improved logic: while it saves up, the architect already walks to the
    // site instead of being sent back and forth by the other modules.
    final walkAhead = plan.advanced && AiExperiment.on('architects') && !underway && !_affordable(v, cost);
    if (!underway && !walkAhead && !_affordable(v, cost)) return;
    if (!ResearchRules.canBuild(s.state, s.playerId, type)) return;
    if (v.visibleEnemyUnits.any((u) =>
        u.isCombatUnit && u.position.manhattanDistance(builder.position) <= 6)) {
      return; // not now
    }

    mem.homeBusy.add(builder.id);
    var site = mem.buildSites[builder.id];
    final scan = MapScan(s.state);
    if (!underway || site == null || !scan.tile(site).canBuildOn) {
      site = _findSite(v, builder, type, scan);
      if (site == null) return;
      mem.buildSites[builder.id] = site;
      mem.homeProject[builder.id] = type;
    }
    if (walkAhead) {
      final route = PathFinder.path(s.state, builder, site);
      if (route != null && route.length > 1) {
        // Up to the tile before the site: building there costs no step later.
        final steps = route.length - 1 < builder.actionsLeft ? route.length - 1 : builder.actionsLeft;
        if (steps > 0) s.move(builder.id, route[steps - 1]);
      }
      return;
    }
    if (BuildHelper.goAndBuild(s, builder, type, site)) {
      mem.buildSites.remove(builder.id);
      mem.homeProject.remove(builder.id);
    }
  }

  // ---- research ---------------------------------------------------------------

  void _research(AiView v) {
    final research = s.state.researchOf(s.playerId);
    final idle = v.myBuildings
        .where((b) => b.type == BuildingType.university && !research.active.containsKey(b.id))
        .toList();
    if (idle.isEmpty || v.buildingCount(BuildingType.library) == 0) return;
    for (final university in idle) {
      final tech = _pick(AiView(s.state, s.playerId));
      if (tech == null) return;
      s.startResearch(university.id, tech.id);
    }
  }

  /// The best technology to start now, or null.
  Technology? _pick(AiView v) {
    final available = ResearchRules.available(s.state, s.playerId);
    Technology? best;
    var bestScore = 1 << 30;
    for (final t in available) {
      var score = priority.indexOf(t.id);
      // What is not on the list comes last, the cheapest first: the universities
      // never sit idle once the wanted technologies are learned.
      if (score < 0) score = 1000 + t.cost.values.fold(0, (a, b) => a + b);
      if (plan.posture != Posture.calm && _martial.contains(t.id)) score -= 12;
      // The dials move whole branches up or down the order.
      final k = mem.knobs;
      if (t.branch == TechBranch.land || t.branch == TechBranch.defence) score -= (12 * k.martialResearch).round();
      if (t.branch == TechBranch.naval || t.branch == TechBranch.air) score -= (25 * k.navalAirResearch).round();
      if (score >= bestScore || !_affordable(v, t.cost)) continue;
      bestScore = score;
      best = t;
    }
    return best;
  }
}
