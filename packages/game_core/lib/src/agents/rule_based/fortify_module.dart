import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../rules/research_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_view.dart';
import 'build_helper.dart';
import 'map_scan.dart';

/// Walls itself in (the test opponent "turtle"): a closed ring of walls around
/// every city hall and around the library, the most exposed city first, and a
/// tower beside the library (built first). Units move one tile at a time (up, down, left,
/// right), so a ring of tiles at one Manhattan distance, which touch only
/// diagonally, is closed for walkers. Own walls do not block own units.
class FortifyModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  FortifyModule(this.s, this.mem, this.plan);

  static const _keep = {
    ResourceType.wood: 100,
    ResourceType.stone: 80,
    ResourceType.iron: 40,
    ResourceType.food: 80,
  };

  /// Architects that build walls in one turn at most.
  static const _builders = 2;

  void run() {
    if (!plan.economyGate || s.state.turn < 20) return;
    final v = AiView(s.state, s.playerId);
    if (!ResearchRules.canBuild(s.state, s.playerId, BuildingType.wall)) return;
    final cost = ResearchRules.buildCost(s.state, s.playerId, BuildingType.wall);
    if (!cost.entries.every((e) => v.amount(e.key) - e.value >= (_keep[e.key] ?? 0))) return;

    final scan = MapScan(s.state);
    // What to ring: the most exposed city hall first, then the library.
    final cities = [...v.myCities]..sort((a, b) => v.citySafety(a).compareTo(v.citySafety(b)));
    final libraries = v.myBuildings.where((b) => b.type == BuildingType.library).toList();
    final missing = <Position>[];
    void addRing(Building b, int d) {
      for (final p in scan.ring(b.position, d)) {
        if (scan.canPlace(s.playerId, BuildingType.wall, p, spareCityRoom: true) && !missing.contains(p)) missing.add(p);
      }
    }

    for (final c in cities) {
      addRing(c, 3);
    }
    for (final l in libraries) {
      addRing(l, 2);
    }
    // A tower beside the library comes first (once), then the rings.
    _towerBesideLibrary(v, scan, libraries);
    if (missing.isEmpty) return;

    final architects = v
        .unitsOf(UnitType.architect)
        .where((a) => a.canAct && !mem.homeBusy.contains(a.id))
        .take(_builders)
        .toList();
    for (final a in architects) {
      if (missing.isEmpty) break;
      if (v.visibleEnemyUnits.any((u) => u.isCombatUnit && u.position.manhattanDistance(a.position) <= 6)) {
        continue;
      }
      // The nearest gap in the rings.
      missing.sort((x, y) => x.manhattanDistance(a.position).compareTo(y.manhattanDistance(a.position)));
      final site = missing.removeAt(0);
      mem.homeBusy.add(a.id);
      BuildHelper.goAndBuild(s, a, BuildingType.wall, site);
    }
  }

  /// A tower beside the library, if there is none yet.
  void _towerBesideLibrary(AiView v, MapScan scan, List<Building> libraries) {
    if (libraries.isEmpty || !ResearchRules.canBuild(s.state, s.playerId, BuildingType.defensiveTower)) return;
    final library = libraries.first;
    final has = v.myBuildings.any((b) =>
        b.type == BuildingType.defensiveTower && b.position.manhattanDistance(library.position) <= 3);
    if (has) return;
    final cost = ResearchRules.buildCost(s.state, s.playerId, BuildingType.defensiveTower);
    if (!cost.entries.every((e) => v.amount(e.key) - e.value >= (_keep[e.key] ?? 0))) return;
    final architect = v.unitsOf(UnitType.architect).where((a) => a.canAct && !mem.homeBusy.contains(a.id)).firstOrNull;
    if (architect == null) return;
    for (var d = 1; d <= 2; d++) {
      for (final p in scan.ring(library.position, d)) {
        if (scan.canPlace(s.playerId, BuildingType.wall, p, spareCityRoom: true)) {
          mem.homeBusy.add(architect.id);
          BuildHelper.goAndBuild(s, architect, BuildingType.defensiveTower, p);
          return;
        }
      }
    }
  }
}
