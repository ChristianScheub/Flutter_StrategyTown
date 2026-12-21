import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/diplomacy_module.dart';
import 'package:test/test.dart';
import 'ai_cyber_module_test.dart' show world, me, planOf;

void main() {
  final ordinary = TechTree.standard.technologies.where((t) => t.era == 6 && t.tradable).map((t) => t.id).toSet();
  test('AGI reserves are derived, released on payment, and absent on Easy', () {
    final s = world(mine: ordinary, stock: 10000);
    final v = AiView(s, me);
    expect(AiPlan.agiReserve(v, AiDifficulty.easy.profile), isEmpty);
    expect(AiPlan.agiReserve(v, AiDifficulty.medium.profile), TechTree.standard.byId('agi_1')!.cost);
    final paid = s.copyWith(research: {me: PlayerResearch(completed: ordinary, active: const {'u': ActiveResearch('agi_1', 3)})});
    expect(AiPlan.agiReserve(AiView(paid, me), AiDifficulty.hard.profile), isEmpty);
    final second = world(mine: {...ordinary, 'agi_1'}, stock: 10000, theirs: const {'foe': {'agi_1'}});
    final view = AiView(second, me);
    final plan = planOf(second, AiDifficulty.hard);
    expect(AiPlan.agiReserve(view, plan.profile), TechTree.standard.byId('agi_2')!.cost);
    expect(plan.canSpend(view, const {ResourceType.wood: 20}), isFalse);
    expect(plan.canSpend(view, const {ResourceType.wood: 20}, against: 'foe'), isTrue);
    expect(AiPlan.agiReserve(AiView(second.copyWith(researchVictory: false), me), plan.profile), isEmpty);
  });

  test('a recent alliance is binding until AGI II starts, then Hard leaves and declares war', () {
    final base = world(peace: true, turn: 41);
    final allied = base.copyWith(diplomacy: base.diplomacy.withRelation(me, 'foe', const Relation(DiplomaticStatus.alliance, since: 40)));
    expect(DiplomacyRules.leaveAlliance(allied, me).error, ActionError.allianceLocked);
    final racing = allied.copyWith(research: {...allied.research,
      'foe': const PlayerResearch(completed: {'agi_1'}, active: {'u': ActiveResearch('agi_2', 4)})});
    expect(DiplomacyRules.leaveAlliance(racing, me).ok, isTrue);
    expect(DiplomacyRules.leaveAlliance(racing.copyWith(researchVictory: false), me).error, ActionError.allianceLocked);
    final session = AgentSession(racing, me);
    DiplomacyModule(session, AiMemory(), AiDifficulty.hard.profile).run();
    expect(DiplomacyRules.atWar(session.state, me, 'foe'), isTrue);
    final finished = racing.copyWith(research: {'foe': const PlayerResearch(completed: {'agi_1','agi_2'})});
    expect(finished.winnerIds, ['foe']);
  });
}
