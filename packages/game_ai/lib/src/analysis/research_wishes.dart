import 'package:game_core/ai_support.dart';

import '../dials/ai_profile.dart';

/// What the arsenals of a level wish of its research and its buildings.
abstract final class ResearchWishes {
  /// What the research wants of [techId] (a technology that the list of `ResearchModule` leaves to the end, so a score bonus would not move it):
  /// [wishNone], [wishPlanned] (a place after the army, where the sea opens up: `submarines` and the two technologies that it needs, for a level
  /// that crosses covertly) or [wishSighted] (a place among the first of the later ages: those three and `sonar` for a level from `basic`
  /// while it remembers a stealth unit that it has seen).
  static int covert(ArsenalSkill skill, bool seen, String techId) {
    const line = {'submarines', 'naval_mines', 'steel_hulls'};
    const detectors = {
      'sonar',
      'radar',
      'aesa_radar',
      'sonar_networks',
      'counter_intelligence',
    };
    if (skill.wantsDetectors &&
        seen &&
        (line.contains(techId) || detectors.contains(techId))) {
      return wishSighted;
    }
    if (skill.crossesCovertly && line.contains(techId)) return wishPlanned;
    return wishNone;
  }

  static const int wishNone = 0, wishPlanned = 1, wishSighted = 2;

  /// Whether a player at [skill] wants a data centre now: it can hack in every respect but the building, and has none.
  static bool wantsDataCentre(GameState state, String me, ArsenalSkill skill) {
    if (!skill.hacks) return false;
    final done = state.researchOf(me).completed;
    if (!done.any(CyberRules.enablesHack)) return false;
    if (state.buildings.any((b) => b.ownerID == me && b.type == BuildingType.dataCentre)) return false;
    return ResearchRules.canBuild(state, me, BuildingType.dataCentre);
  }

  /// How far the research choice moves [techId] up the priority list of [ResearchModule] for a player at [skill] (a score bonus: a larger
  /// number is picked sooner). `cryptography` and `firewalls` jump the list once a rival that can be seen has `cyber_warfare`;
  /// `cyber_warfare` moves up from the third place after the economy for the levels that hack.
  static int cyberBonus(GameState state, String me, ArsenalSkill skill, String techId) {
    switch (techId) {
      case 'cryptography':
        return skill.guardsResearch && _rivalCanHack(state, me) ? 200 : 0;
      case 'firewalls':
        return skill.guardsResearch && _rivalCanHack(state, me) ? 100 : 0;
      case 'cyber_warfare':
        return skill.hacks ? 3 : 0;
    }
    return 0;
  }

  /// Whether a rival that [me] can see has completed a technology that enables the hack.
  static bool _rivalCanHack(GameState state, String me) {
    for (final id in EraRules.visibleRivals(state, me)) {
      for (final tech in state.researchOf(id).completed) {
        if (CyberRules.enablesHack(tech)) return true;
      }
    }
    return false;
  }
}
