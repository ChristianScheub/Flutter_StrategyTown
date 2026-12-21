
import 'package:game_core/src/models/map/position.dart';
import 'package:game_core/src/models/resource/resource.dart';
import 'package:game_core/src/models/units/capabilities/unit_capability.dart';
import 'package:game_core/src/models/units/unit.dart';

class CombatCapability extends UnitCapability {
  final int attackValue;
  final int defenseValue;
  final int maxHealth;
  final int currentHealth;
  final int attackRange;

  /// Experience earned in fights ([VeteranRules] says how and what it gives).
  /// It stays with the unit: healing and research copies keep it, a unit that
  /// dies takes it along.
  final int xp;

  /// The round in which the unit last got experience for being attacked
  /// (once per round at most, 0: never).
  final int guardRound;

  /// The round up to which (excluded) a stealth unit is exposed: it struck, was hit by a mine or an area effect, or bumped in the round
  /// before this number minus `StealthRules.exposeRounds` and since then (0: never; arsenal concept 6.2.2 rule 6). The unit is exposed
  /// while `state.turn < exposedRound`: every player sees it, and its next strike has no stealth factor.
  final int exposedRound;

  const CombatCapability({
    required this.attackValue,
    required this.defenseValue,
    required this.maxHealth,
    int? currentHealth,  // made optional
    this.attackRange = 1,
    this.xp = 0,
    this.guardRound = 0,
    this.exposedRound = 0,
  }) : this.currentHealth = currentHealth ?? maxHealth;  // defaults to maxHealth if not provided

  bool canAttackAt(Position unitPosition, Position targetPosition) {
    final distance = unitPosition.manhattanDistance(targetPosition);
    return distance <= attackRange;
  }

  int calculateDamage(Unit target) {
    // Base damage is the attack value
    int baseDamage = attackValue;
    
    // Check target's defense if it has combat capability
    if (target.combatCapability != null) {
      final targetDefense = target.defenseValue;
      // Defense reduces damage by percentage (each point of defense reduces damage by 5%)
      final damageReduction = targetDefense * 0.05;
      baseDamage = (baseDamage * (1 - damageReduction)).round();
    }
    
    // Ensure minimum damage of 1
    return baseDamage.clamp(1, Resource.maxAmount);
  }

  @override
  CombatCapability copyWith({
    int? attackValue,
    int? defenseValue,
    int? maxHealth,
    int? currentHealth,
    int? attackRange,
    int? xp,
    int? guardRound,
    int? exposedRound,
  }) {
    return CombatCapability(
      attackValue: attackValue ?? this.attackValue,
      defenseValue: defenseValue ?? this.defenseValue,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      attackRange: attackRange ?? this.attackRange,
      xp: xp ?? this.xp,
      guardRound: guardRound ?? this.guardRound,
      exposedRound: exposedRound ?? this.exposedRound,
    );
  }

  @override
  List<Object?> get props => [
        attackValue,
        defenseValue,
        maxHealth,
        currentHealth,
        attackRange,
        xp,
        guardRound,
        exposedRound,
      ];
}
