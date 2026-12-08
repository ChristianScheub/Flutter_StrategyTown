import '../../models/combat/combat_system.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/research_rules.dart';
import 'ai_view.dart';

/// Battlefield arithmetic for the army (the improved Medium).
///
/// Combat in this game has no counter-attack: whoever strikes first deals all
/// the damage. So a unit that ends its move within reach of many enemies
/// without striking is simply lost, and a unit that can finish off a wounded
/// enemy removes all of that enemy's damage from the next round. This class
/// answers the two questions behind that: how much damage would a unit take
/// on a tile in the enemy's next turn, and how much does one attack do.
class Tactics {
  final GameState state;
  final String me;

  /// Enemy fighters (at war with me, not on board a transport).
  final List<Unit> enemies;

  Tactics(this.state, this.me)
      : enemies = [
          for (final u in state.units)
            if (u.isCombatUnit &&
                u.type != UnitType.virtualTower &&
                DiplomacyRules.atWar(state, me, u.ownerID) &&
                !state.isEmbarked(u.id))
              u,
        ];

  final Map<String, double> _attackBonus = {};
  final Map<String, double> _defenceBonus = {};

  /// How far [u] can strike in its next turn: walk, then attack.
  static int reachOf(Unit u) => u.maxActions - 1 + (u.combatCapability?.attackRange ?? 1);

  /// The damage [attacker] does to [defender] in one attack (the rules' formula).
  double damage(Unit attacker, Unit defender) {
    final cap = attacker.combatCapability;
    if (cap == null || !CombatSystem.canHit(attacker, defender)) return 0;
    final raw = cap.calculateDamage(defender);
    final a = 1 +
        _attackBonus.putIfAbsent('${attacker.ownerID}|${attacker.type.name}',
            () => ResearchRules.attackBonus(state, attacker.ownerID, attacker.type));
    final d = 1 +
        _defenceBonus.putIfAbsent('${defender.ownerID}|${defender.type.name}',
            () => ResearchRules.defenceBonus(state, defender.ownerID, defender.type));
    final kind = attacker.spec.strongAgainst[defender.spec.domain] ?? 1.0;
    return (raw * a * kind / d).roundToDouble().clamp(1, 999);
  }

  /// Whether [attacker] kills [defender] with one attack.
  bool kills(Unit attacker, Unit defender) => damage(attacker, defender) >= defender.currentHealth;

  /// Damage [unit] would take on [p] if every enemy that can reach the tile
  /// next turn struck it. [skip] leaves out enemies already dead this turn.
  double incoming(Unit unit, Position p, {Set<String> skip = const {}}) {
    var sum = 0.0;
    for (final e in enemies) {
      if (skip.contains(e.id)) continue;
      if (e.position.manhattanDistance(p) > reachOf(e)) continue;
      sum += damage(e, unit);
    }
    return sum;
  }

  /// Strength of the enemies that could strike [p] next turn.
  double enemyPowerAt(Position p, {Set<String> skip = const {}}) {
    var sum = 0.0;
    for (final e in enemies) {
      if (skip.contains(e.id)) continue;
      if (e.position.manhattanDistance(p) <= reachOf(e) + 1) sum += AiView.strengthOf(e);
    }
    return sum;
  }

  /// Strength of my own land and sea fighters within [radius] of [p].
  double myPowerNear(Position p, int radius) {
    var sum = 0.0;
    for (final u in state.units) {
      if (u.ownerID != me || !u.isCombatUnit || u.isAir || u.type == UnitType.commander) continue;
      if (u.position.manhattanDistance(p) <= radius) sum += AiView.strengthOf(u);
    }
    return sum;
  }

  /// How good it is for [attacker] to hit [target]: killing comes first (it
  /// removes the enemy's damage from the next round), then the share of the
  /// target's health the hit takes, weighted by how dangerous the target is.
  double attackValue(Unit attacker, Unit target) {
    final dmg = damage(attacker, target);
    if (dmg <= 0) return -1e9;
    final threat = target.isCombatUnit ? 1 + target.attackValue / 10 : 0.6;
    final hp = target.currentHealth.clamp(1, 1 << 30);
    if (dmg >= hp) return 20 + 4 * threat;
    return 10 * threat * dmg / hp;
  }
}
