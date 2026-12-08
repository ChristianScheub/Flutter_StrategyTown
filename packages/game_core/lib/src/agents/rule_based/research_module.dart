import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
import '../../models/research/technology.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../rules/research_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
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
  /// then arms and defence, then the later ages. Naval and air technologies are
  /// not in the list (the AI does not use ships or aircraft yet).
  static const priority = [
    'tools', 'writing', 'milling', 'sawmilling', 'quarrying', 'granaries',
    'bronze_weapons', 'archery', 'masonry', 'ironworking', 'medicine',
    'mathematics', 'watchtowers', 'horseback_riding', 'siege_engineering', 'mercenaries',
    'drill', 'steel_armour', 'composite_bows', 'trade', 'gunpowder', 'forestry',
    'crop_rotation', 'deep_mining', 'standing_army', 'cavalry_charge', 'artillery',
    'supply_lines', 'siege_crews', 'cavalry_tactics', 'fortification', 'engineering',
    'electricity', 'rifled_weapons', 'sharpshooters', 'modern_logistics', 'heavy_ordnance',
    'combustion', 'cavalry_doctrine', 'armoured_warfare', 'modern_medicine',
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
    final v = AiView(s.state, s.playerId);
    if (v.myCities.isEmpty) return;
    _buildHome(v);
    _research(AiView(s.state, s.playerId));
  }

  // ---- buildings --------------------------------------------------------------

  /// The next building of the research side, or null when nothing is missing.
  BuildingType? _nextProject(AiView v) {
    if (v.buildingCount(BuildingType.library) == 0) return BuildingType.library;
    final universities = (1 + v.myCities.length ~/ 3).clamp(1, 3);
    if (v.buildingCount(BuildingType.university) < universities) return BuildingType.university;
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
    return null;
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
    if (!underway && !_affordable(v, cost)) return;
    if (!ResearchRules.canBuild(s.state, s.playerId, type)) return;
    if (v.visibleEnemyUnits.any((u) =>
        u.isCombatUnit && u.position.manhattanDistance(builder.position) <= 6)) {
      return; // not now
    }

    mem.homeBusy.add(builder.id);
    var site = mem.buildSites[builder.id];
    final scan = MapScan(s.state);
    if (!underway || site == null || !scan.tile(site).canBuildOn) {
      final cities = v.economyCities(builder.position);
      if (cities.isEmpty) return;
      site = scan.nearestReachable(builder, cities.first.position, 8, (t) => t.canBuildOn, minRadius: 2);
      if (site == null) return;
      mem.buildSites[builder.id] = site;
      mem.homeProject[builder.id] = type;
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
      if (score < 0) continue; // not something the AI uses
      if (plan.posture != Posture.calm && _martial.contains(t.id)) score -= 12;
      if (score >= bestScore || !_affordable(v, t.cost)) continue;
      bestScore = score;
      best = t;
    }
    return best;
  }
}
