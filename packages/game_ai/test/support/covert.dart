// Helpers of the tests (`ai_covert_module_test.dart`) that use the computer players, for tests of more than one package.
import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart' show PlayerSession;
import 'package:game_core/testing/covert.dart' show me, other;

/// A plan in the attack phase against [target] (the fields that the module reads; the rest as the decision for the state gives it).
AiPlan planOf(PlayerSession session, ArsenalSkill skill, {AiPhase phase = AiPhase.attack, String? target = other}) {
  final profile = AiProfile.balanced.copyWith(arsenal: skill);
  final base = AiPlan.decide(AiView(session.state, me), AiMemory(), profile);
  return AiPlan(
    phase: phase,
    posture: base.posture,
    threat: base.threat,
    economyGate: base.economyGate,
    farmsTarget: base.farmsTarget,
    lumberTarget: base.lumberTarget,
    minesTarget: base.minesTarget,
    citiesTarget: base.citiesTarget,
    armyTarget: base.armyTarget,
    barracksTarget: base.barracksTarget,
    foodReserve: base.foodReserve,
    savingForBarracks: base.savingForBarracks,
    targetOwner: target,
    avoidTowers: base.avoidTowers,
    wantsResearch: true,
    profile: profile,
    wantsExpansion: base.wantsExpansion,
    breachId: base.breachId,
  );
}
