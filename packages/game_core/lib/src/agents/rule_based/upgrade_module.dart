import '../../commands/game_command.dart';
import '../../models/buildings/building.dart';
import '../../models/buildings/wall.dart';
import '../../models/resource/resource.dart';
import '../../rules/research_rules.dart';
import '../agent_session.dart';
import 'ai_plan.dart';
import 'ai_threat.dart';
import 'ai_view.dart';

/// Upgrades for a player that plays strategically (Medium): every producing
/// building is judged by how fast its upgrade pays back, and upgraded as far as
/// that is a good deal, far beyond level 3 (from level 7 on an upgrade pays
/// itself back in 2 rounds, from level 10 in 5). Towers, barracks and fortresses
/// are upgraded when the situation asks for it, and damaged walls are repaired.
class UpgradeModule {
  final AgentSession s;
  final AiPlan plan;

  UpgradeModule(this.s, this.plan);

  /// What a unit of each resource is worth when weighing cost against gain.
  static const _worth = {
    ResourceType.food: 1.0,
    ResourceType.wood: 1.0,
    ResourceType.stone: 1.4,
    ResourceType.iron: 2.5,
  };

  /// What stays in the store after an upgrade (soldiers and the next round need it).
  static const _keep = {
    ResourceType.wood: 120,
    ResourceType.stone: 80,
    ResourceType.iron: 40,
    ResourceType.food: 100,
  };

  /// Upgrades per round at most.
  static const _perTurn = 8;

  /// An upgrade must pay back within this many rounds (early levels are dearer).
  static const _maxPayback = 30.0;

  static double _value(Map<ResourceType, int> m) =>
      m.entries.fold(0.0, (sum, e) => sum + e.value * (_worth[e.key] ?? 1.0));

  void run() {
    _economy();
    _defence();
    _repairWalls();
  }

  // ---- economy -------------------------------------------------------------------

  void _economy() {
    final v = AiView(s.state, s.playerId);
    final candidates = <(double, Building)>[];
    for (final b in v.myBuildings) {
      final gain = b.yieldGainOfNextUpgrade();
      if (gain.isEmpty) continue;
      final cost = ResearchRules.upgradeCost(s.state, s.playerId, b);
      final payback = _value(cost) / _value(gain).clamp(1, double.infinity);
      if (payback <= _maxPayback) candidates.add((payback, b));
    }
    candidates.sort((a, b) => a.$1.compareTo(b.$1));
    var done = 0;
    for (final (payback, b) in candidates) {
      if (done >= _perTurn) break;
      final fresh = AiView(s.state, s.playerId);
      final current = s.state.buildings.where((x) => x.id == b.id).firstOrNull;
      if (current == null) continue;
      final cost = ResearchRules.upgradeCost(s.state, s.playerId, current);
      final leaves = cost.entries.every((e) => fresh.amount(e.key) - e.value >= (_keep[e.key] ?? 0));
      if (!leaves) continue;
      // A quick payback is worth more than the soldier it costs; slow ones wait for the barracks.
      if (payback > 6 && !plan.canSpend(fresh, cost)) continue;
      if (s.upgrade(current.id)) done++;
    }
  }

  // ---- defence ---------------------------------------------------------------------------

  void _defence() {
    final v = AiView(s.state, s.playerId);
    final wary = plan.posture != Posture.calm || v.visibleEnemyUnits.any((u) => u.isCombatUnit);
    if (!wary) return;
    final candidates = v.myBuildings
        .where((b) =>
            (b.type == BuildingType.defensiveTower ||
                b.type == BuildingType.fortress ||
                b.type == BuildingType.barracks) &&
            b.level < (plan.posture == Posture.defensive ? 8 : 5))
        .toList()
      ..sort((a, b) => a.level.compareTo(b.level));
    var done = 0;
    for (final b in candidates) {
      if (done >= 2) break;
      final fresh = AiView(s.state, s.playerId);
      final cost = ResearchRules.upgradeCost(s.state, s.playerId, b);
      // Towers are bought with a good margin: soldiers and the economy come first.
      final leaves = cost.entries.every((e) => fresh.amount(e.key) - 2 * e.value >= (_keep[e.key] ?? 0));
      if (leaves && plan.canSpend(fresh, cost) && s.upgrade(b.id)) done++;
    }
  }

  void _repairWalls() {
    var repaired = 0;
    for (final b in AiView(s.state, s.playerId).myBuildings) {
      if (repaired >= 3) break;
      if (b is! Wall || b.currentHealth >= b.maxHealth * 0.7) continue;
      final cost = b.getRepairCost();
      final v = AiView(s.state, s.playerId);
      if (!cost.entries.every((e) => v.amount(e.key) - e.value >= (_keep[e.key] ?? 0))) continue;
      if (s.issue(RepairWall(s.playerId, b.id)).ok) repaired++;
    }
  }
}
