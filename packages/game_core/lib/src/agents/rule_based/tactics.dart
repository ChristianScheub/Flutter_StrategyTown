import '../../models/combat/combat_system.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/path_finder.dart';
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
  /// next turn struck it. [among] narrows the enemies looked at.
  double incoming(Unit unit, Position p, {List<Unit>? among}) {
    var sum = 0.0;
    for (final e in among ?? enemies) {
      if (e.position.manhattanDistance(p) > reachOf(e)) continue;
      sum += damage(e, unit);
    }
    return sum;
  }

  /// Strength of the enemies that could strike [p] next turn.
  double enemyPowerAt(Position p, {List<Unit>? among}) {
    var sum = 0.0;
    for (final e in among ?? enemies) {
      if (e.position.manhattanDistance(p) <= reachOf(e) + 1) sum += AiView.strengthOf(e);
    }
    return sum;
  }

  /// The enemies within [radius] of [p] (to keep the per-tile questions cheap).
  List<Unit> near(Position p, int radius) =>
      [for (final e in enemies) if (e.position.manhattanDistance(p) <= radius) e];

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

  /// Share of its health a unit may expect to lose on a tile it walks to
  /// without striking, before the advance waits for the rest of the army.
  static const double safeShare = 0.35;

  /// My force near a tile must be this much stronger than the enemies that
  /// can strike it before a unit walks into their reach anyway.
  static const double pushRatio = 1.5;

  /// Where [unit] should stop on its way, given that [step] is where the plain
  /// advance would take it. Keeps the step if it is safe enough or if my army
  /// around it is clearly stronger than the enemies that can reach it (then
  /// the trade is worth it). Otherwise it waits at the edge of the enemy's
  /// reach: the reachable tile nearest to [goal] where it is safe, so the
  /// army gathers and strikes together instead of arriving one by one.
  /// Returns null to stay where it is.
  Position? safeAdvance(Unit unit, Position step, Position goal) {
    final local = near(step, 14);
    if (local.isEmpty) return step;
    final hp = unit.currentHealth.toDouble();
    if (incoming(unit, step, among: local) < safeShare * hp) return step;
    if (myPowerNear(step, 5) >= pushRatio * enemyPowerAt(step, among: local)) return step;
    final here = unit.position;
    final hereIncoming = incoming(unit, here, among: local);
    Position? best;
    var bestD = here.manhattanDistance(goal);
    var bestIncoming = hereIncoming;
    PathFinder.reachable(state, unit, unit.actionsLeft).forEach((p, cost) {
      if (cost == 0) return;
      final inc = incoming(unit, p, among: local);
      final d = p.manhattanDistance(goal);
      if (inc < safeShare * hp) {
        // Safe: the nearest to the goal (or, standing in danger, any safe tile).
        if (d < bestD || (hereIncoming >= safeShare * hp && bestIncoming >= safeShare * hp)) {
          best = p;
          bestD = d;
          bestIncoming = inc;
        }
      } else if (hereIncoming >= safeShare * hp && inc < bestIncoming) {
        // In danger where it stands and nothing is safe: the least bad tile.
        best = p;
        bestIncoming = inc;
      }
    });
    return best;
  }

  /// The tile from which [unit] strikes [target] (within [range]), keeping
  /// [reserve] action points for the attack: among the reachable tiles in
  /// range, the one where the enemy's answer next turn hurts least (ties: the
  /// cheaper to reach). A ranged unit so fires from as far back as it can.
  /// [danger] tiles (e.g. under tower fire) are left out. Null if none.
  Position? standFor(Unit unit, Position target, int range,
      {int reserve = 1, bool Function(Position)? danger}) {
    bool bad(Position p) => danger != null && danger(p);
    final local = near(target, 16);
    Position? best;
    var bestScore = double.infinity;
    void consider(Position p, int cost) {
      if (p.manhattanDistance(target) > range || bad(p)) return;
      final score = incoming(unit, p, among: local) + 0.01 * cost;
      if (score < bestScore) {
        bestScore = score;
        best = p;
      }
    }

    consider(unit.position, 0);
    final budget = unit.actionsLeft - reserve;
    if (budget > 0) {
      PathFinder.reachable(state, unit, budget).forEach((p, cost) {
        if (cost > 0) consider(p, cost);
      });
    }
    return best;
  }

  /// Where [unit], which has not struck this turn, should step to get out of
  /// the enemy's reach: null when it is safe where it stands, or when my force
  /// around it is clearly stronger (then it holds the line). Otherwise the
  /// reachable tile with the least expected damage (ties: nearest to [home]).
  Position? evade(Unit unit, Position? home) {
    final local = near(unit.position, 14);
    if (local.isEmpty) return null;
    final hp = unit.currentHealth.toDouble();
    final here = incoming(unit, unit.position, among: local);
    if (here < safeShare * hp) return null;
    if (myPowerNear(unit.position, 5) >= pushRatio * enemyPowerAt(unit.position, among: local)) return null;
    Position? best;
    var bestScore = here;
    PathFinder.reachable(state, unit, unit.actionsLeft).forEach((p, cost) {
      if (cost == 0) return;
      final score = incoming(unit, p, among: local) + (home == null ? 0 : 0.05 * p.manhattanDistance(home));
      if (score < bestScore) {
        bestScore = score;
        best = p;
      }
    });
    return best;
  }
}
