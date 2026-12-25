import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_spec.dart';
import '../../rules/research_rules.dart';
import '../../rules/unit_upgrade_rules.dart';
import '../../rules/upkeep_rules.dart';
import '../../rules/veteran_rules.dart';
import '../agent_session.dart';
import 'ai_plan.dart';
import 'ai_threat.dart';
import 'ai_view.dart';
import '../../models/same_sort.dart';

/// Spend the surplus after recruitment. A galley keeps its ferry role.
class UnitUpgradeModule {
  final AgentSession session;
  final AiPlan plan;
  final int reserveIron;

  const UnitUpgradeModule(this.session, this.plan, {this.reserveIron = 0});

  static double _strength(UnitSpec spec) => 1.5 * spec.attack + spec.defense + spec.health / 10;
  static double _gain(Unit u) => _strength(UnitSpecs.of(u.spec.successor!)) - _strength(u.spec);

  void run() {
    if (!plan.profile.arsenal.upgradesUnits || plan.phase == AiPhase.defend || plan.posture == Posture.defensive) return;
    final me = session.playerId;
    final state = session.state;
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
      final current = session.state;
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
      if (session.upgradeUnit(u.id) && ++count == 4) break;
    }
  }
}
