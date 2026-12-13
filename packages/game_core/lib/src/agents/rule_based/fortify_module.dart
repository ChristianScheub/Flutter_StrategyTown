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

/// Walls itself in (a turtle): around every city hall an inner ring of walls
/// (distance 3), towers between the rings (distance 4, a few tiles apart) and
/// an outer ring (distance 6), the most exposed city first; a ring around the
/// library and a tower beside it come too. Units move one tile at a time (up,
/// down, left, right), so a ring of tiles at one Manhattan distance, which touch
/// only diagonally, is closed for walkers. Own walls do not block own units.
/// What is built is held back by [_keep], so the economy is not starved.
class FortifyModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  FortifyModule(this.s, this.mem, this.plan);

  static const reserve = {
    ResourceType.wood: 100,
    ResourceType.stone: 80,
    ResourceType.iron: 40,
    ResourceType.food: 80,
  };

  /// Architects that build walls in one turn at most.
  static const _builders = 2;

  /// Distances from a city hall of the inner ring, the towers and the outer ring.
  static const innerRing = 3, towerRing = 4, outerRing = 6;

  /// Every how many tiles of the tower ring a tower stands.
  static const towerGap = 3;

  bool _affordable(AiView v, BuildingType type) {
    if (!ResearchRules.canBuild(s.state, s.playerId, type)) return false;
    final cost = ResearchRules.buildCost(s.state, s.playerId, type);
    return cost.entries.every((e) => v.amount(e.key) - e.value >= (reserve[e.key] ?? 0));
  }

  void run() {
    if (!plan.economyGate || s.state.turn < 20) return;
    final v = AiView(s.state, s.playerId);
    final wall = _affordable(v, BuildingType.wall);
    final tower = _affordable(v, BuildingType.defensiveTower);
    if (!wall && !tower) return;

    final scan = MapScan(s.state);
    // What to ring: the most exposed city hall first, then the library.
    final cities = [...v.myCities]..sort((a, b) => v.citySafety(a).compareTo(v.citySafety(b)));
    final libraries = v.myBuildings.where((b) => b.type == BuildingType.library).toList();
    final missing = <(BuildingType, Position)>[];
    void add(BuildingType t, Iterable<Position> ps) {
      for (final p in ps) {
        if (scan.canPlace(s.playerId, t, p, spareCityRoom: true) && !missing.any((m) => m.$2 == p)) missing.add((t, p));
      }
    }

    // A city is finished stage by stage: inner ring, towers, outer ring.
    for (final c in cities) {
      if (wall) add(BuildingType.wall, scan.ring(c.position, innerRing));
      if (missing.isNotEmpty) break;
      if (tower) {
        add(BuildingType.defensiveTower, [
          for (final (i, p) in scan.ring(c.position, towerRing).indexed)
            if (i % towerGap == 0) p
        ]);
      }
      if (missing.isNotEmpty) break;
      if (wall) add(BuildingType.wall, scan.ring(c.position, outerRing));
      if (missing.isNotEmpty) break;
    }
    if (missing.isEmpty && wall) {
      for (final l in libraries) {
        add(BuildingType.wall, scan.ring(l.position, 2));
      }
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
      missing.sort((x, y) => x.$2.manhattanDistance(a.position).compareTo(y.$2.manhattanDistance(a.position)));
      final site = missing.removeAt(0);
      mem.homeBusy.add(a.id);
      BuildHelper.goAndBuild(s, a, site.$1, site.$2);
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
    if (!cost.entries.every((e) => v.amount(e.key) - e.value >= (reserve[e.key] ?? 0))) return;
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
