import '../units/unit.dart';
import '../game/game_state.dart';
import '../../services/score_service.dart';

/// Unit-versus-unit combat. Owner-agnostic: the defender is simply a unit in
/// [GameState.units] that belongs to someone else.
class CombatSystem {
  /// Resolves one attack of [attacker] on [defender] and returns the new state.
  /// [attacker] may be a virtual unit (e.g. a tower) that is not in the state.
  static GameState performAttack(GameState state, Unit attacker, Unit defender) {
    if (!_canAttack(attacker, defender)) return state;

    final isTower = attacker.type == UnitType.virtualTower;
    final killedBy = attacker.ownerID;

    // Units without combat capability (civilians) die from a single hit.
    if (defender.combatCapability == null) {
      final scored = ScoreService.handleUnitKill(state, defender, killedBy, isTowerKill: isTower);
      return scored.copyWith(
        units: scored.units.where((u) => u.id != defender.id).toList(),
      );
    }

    final damage = attacker.combatCapability!.calculateDamage(defender);
    final newHealth = defender.currentHealth - damage;

    if (newHealth <= 0) {
      final scored = ScoreService.handleUnitKill(state, defender, killedBy, isTowerKill: isTower);
      return scored.copyWith(
        units: scored.units.where((u) => u.id != defender.id).toList(),
      );
    }

    final updated = defender.copyWith(
      combatCapability: defender.combatCapability!.copyWith(currentHealth: newHealth),
    );
    return state.copyWith(
      units: state.units.map((u) => u.id == defender.id ? updated : u).toList(),
    );
  }

  static bool _canAttack(Unit attacker, Unit defender) {
    if (attacker.combatCapability == null) return false;
    if (attacker.ownerID == defender.ownerID) return false;
    if (!attacker.combatCapability!.canAttackAt(attacker.position, defender.position)) {
      return false;
    }
    return attacker.actionsLeft > 0;
  }
}
