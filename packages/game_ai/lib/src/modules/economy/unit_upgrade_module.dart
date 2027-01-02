import 'package:game_core/ai_support.dart';

import '../../perception/ai_view.dart';
import '../../planning/ai_plan.dart';
import '../../planning/ai_threat.dart';
import '../ai_module.dart';

/// Spend the surplus after recruitment. A galley keeps its ferry role.
base class UnitUpgradeModule extends AiModule {
  final AiPlan plan;
  final int reserveIron;

  UnitUpgradeModule(super.t, {this.reserveIron = 0}) : plan = t.plan;

  static double _strength(UnitSpec spec) => 1.5 * spec.attack + spec.defense + spec.health / 10;
  /// What the upgrade adds in strength. The old values are read from the unit: the table has none for a few old types.
  static double _gain(Unit u) {
    final now = u.combatCapability;
    final before = now == null ? 0 : 1.5 * now.attackValue + now.defenseValue + now.maxHealth / 10;
    return _strength(UnitSpecs.of(u.spec.successor!)) - before;
  }

  void run() {
    if (!plan.profile.arsenal.upgradesUnits || plan.phase == AiPhase.defend || plan.posture == Posture.defensive) return;
    final me = s.playerId;
    final state = s.state;
    final candidates = state.units.where((u) => u.ownerID == me && u.spec.successor != null &&
        u.spec.capacity <= UnitSpecs.of(u.spec.successor!).capacity &&
        UnitUpgradeRules.canUpgrade(state, me, u.id)).toList()
      ..sortSame((a, b) {
        final rank = VeteranRules.rankOf(b).index.compareTo(VeteranRules.rankOf(a).index);
        if (rank != 0) return rank;
        final gain = _gain(b).compareTo(_gain(a));
        return gain != 0 ? gain : a.id.compareTo(b.id);
      });
    var count = 0;
    for (final u in candidates) {
      final current = s.state;
      final v = AiView(current, me);
      final next = u.spec.successor!;
      final cost = UnitUpgradeRules.price(u.type, next);
      int left(ResourceType r) => v.amount(r) - (cost[r] ?? 0);
      if (!plan.canSpend(v, cost) || left(ResourceType.food) < 150 || left(ResourceType.wood) < 120 ||
          left(ResourceType.iron) < 80 || left(ResourceType.iron) < reserveIron) {
        continue;
      }
      final factor = ResearchRules.upkeepFactor(current, me);
      final net = UpkeepRules.netFood(current, me) + (u.spec.upkeep * factor).ceil() -
          (UnitSpecs.of(next).upkeep * factor).ceil();
      if (net < 0 && left(ResourceType.food) < -net * 25) continue;
      if (s.upgradeUnit(u.id) && ++count == 4) break;
    }
  }
}
