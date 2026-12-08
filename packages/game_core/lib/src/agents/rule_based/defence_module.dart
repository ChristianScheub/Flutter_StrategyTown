import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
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

/// Protects what matters (Medium): every city gets a tower of its own, and
/// the cities that are most exposed to a rival get more. An architect that the
/// research side does not need builds them, on the side of the city that faces
/// the enemy.
class DefenceModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  DefenceModule(this.s, this.mem, this.plan);

  static const _keep = {
    ResourceType.wood: 150,
    ResourceType.stone: 120,
    ResourceType.iron: 60,
    ResourceType.food: 100,
  };

  /// Towers a city should have within 4 tiles: one, two when a rival is near
  /// and the AI feels watched, three when it is under threat.
  int _wanted(AiView v, Building city) {
    var n = 1;
    if (plan.posture != Posture.calm && v.citySafety(city) < 24) n = 2;
    if (plan.posture == Posture.defensive && v.citySafety(city) < 14) n = 3;
    // A turtle (cautious dials) wants one more.
    if (mem.knobs.caution > 0.4) n++;
    return n;
  }

  int _towersNear(AiView v, Building city) => v.myBuildings
      .where((b) => b.type == BuildingType.defensiveTower && b.position.manhattanDistance(city.position) <= 4)
      .length;

  void run() {
    if (!plan.economyGate || s.state.turn < 30) return;
    final v = AiView(s.state, s.playerId);
    if (!ResearchRules.canBuild(s.state, s.playerId, BuildingType.defensiveTower)) return;
    final cost = ResearchRules.buildCost(s.state, s.playerId, BuildingType.defensiveTower);
    if (!cost.entries.every((e) => v.amount(e.key) - e.value >= (_keep[e.key] ?? 0))) return;
    // The city that lacks a tower most, the most exposed first.
    final lacking = [
      for (final c in v.myCities)
        if (_towersNear(v, c) < _wanted(v, c)) c,
    ]..sort((a, b) => v.citySafety(a).compareTo(v.citySafety(b)));
    if (lacking.isEmpty) return;
    final architect = v.unitsOf(UnitType.architect).where((a) => a.canAct && !mem.homeBusy.contains(a.id)).firstOrNull;
    if (architect == null) return;
    if (v.visibleEnemyUnits.any((u) =>
        u.isCombatUnit && u.position.manhattanDistance(architect.position) <= 6)) {
      return;
    }
    final city = lacking.first;
    final scan = MapScan(s.state);
    // A tile 2 to 3 tiles from the city, on the side of the nearest rival.
    final owner = plan.targetOwner;
    final from = owner == null ? null : v.attackTargetOf(owner, city.position);
    final tiles = <Position>[];
    for (var d = 2; d <= 3; d++) {
      for (final p in scan.ring(city.position, d)) {
        if (scan.tile(p).canBuildOn && !v.underTowerFire(p)) tiles.add(p);
      }
    }
    if (tiles.isEmpty) return;
    if (from != null) {
      tiles.sort((a, b) => a.manhattanDistance(from).compareTo(b.manhattanDistance(from)));
    }
    final site = tiles.first;
    mem.homeBusy.add(architect.id);
    BuildHelper.goAndBuild(s, architect, BuildingType.defensiveTower, site);
  }
}
