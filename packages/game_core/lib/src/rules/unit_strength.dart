import '../models/game/game_state.dart';
import '../models/units/unit.dart';
import 'mastery_rules.dart';
import 'veteran_rules.dart';

/// How strong a single unit is, as one number. The diplomacy, the statistics and the computer players all measure with
/// it.
abstract final class UnitStrength {
  /// Attack, defence and health of [u] as they stand; 0 for a unit that cannot fight.
  static double strengthOf(Unit u) {
    final cap = u.combatCapability;
    if (cap == null) return 0;
    return cap.attackValue * 1.5 + cap.defenseValue + cap.currentHealth / 10;
  }

  /// [strengthOf] with the attack bonus its owner's mastery gives the unit's
  /// line in [state] and the rank of the unit (the health that mastery adds is
  /// in the unit's current health already). Equal to [strengthOf] for an owner without mastery.
  /// Technology bonuses are not in it, as before.
  static double powerOf(GameState state, Unit u) {
    final cap = u.combatCapability;
    if (cap == null) return 0;
    final f = MasteryRules.attackFactor(state, u.ownerID, u.type);
    // Veterans: the rank is a factor of its own next to the mastery (as in a
    // fight), and an Elite's defence point counts.
    if (cap.xp >= VeteranRules.veteranXp) {
      return cap.attackValue * f * VeteranRules.attackFactor(u) * 1.5 +
          cap.defenseValue +
          VeteranRules.defencePoints(u) +
          cap.currentHealth / 10;
    }
    if (f == 1.0) return cap.attackValue * 1.5 + cap.defenseValue + cap.currentHealth / 10;
    return cap.attackValue * f * 1.5 + cap.defenseValue + cap.currentHealth / 10;
  }
}
