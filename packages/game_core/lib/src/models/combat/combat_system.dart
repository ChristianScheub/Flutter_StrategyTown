import '../list_changes.dart';
import '../units/civilian/unit_base_classes.dart';
import '../units/unit.dart';
import '../game/game_state.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/era_rules.dart';
import '../../rules/event_rules.dart';
import '../../rules/garrison_rules.dart';
import '../../rules/research_rules.dart';
import '../../rules/veteran_rules.dart';
import 'attack_breakdown.dart';
import '../../services/score_service.dart';

/// Unit-versus-unit combat. Owner-agnostic: the defender is simply a unit in
/// [GameState.units] that belongs to someone else.
class CombatSystem {
  /// Resolves one attack of [attacker] on [defender] and returns the new state.
  /// [attacker] may be a virtual unit (e.g. a tower) that is not in the state.
  /// With [spentId], the units of that id end the attack without actions
  /// left (as a copy of the result with them spent would), in the same copy.
  static GameState performAttack(GameState state, Unit attacker, Unit defender, {String? spentId}) {
    if (!_canAttack(state, attacker, defender)) return state;

    final isTower = attacker.type == UnitType.virtualTower;
    final raw = rawDamage(state, attacker, defender);
    // Research: attackers hit harder, defenders take less. The table says
    // which kinds of target a unit is especially good (or bad) against.
    final attack = 1 + ResearchRules.attackBonus(state, attacker.ownerID, attacker.type);
    final defence = 1 + ResearchRules.defenceBonus(state, defender.ownerID, defender.type);
    final kind = attacker.spec.strongAgainst[defender.spec.domain] ?? 1.0;
    // The magic sword (events): doubles the attack around its bearer.
    final sword = EventRules.attackFactor(state, attacker);
    // Veterans: the attacker's rank is a factor of its own after the
    // technology bonus (VeteranRules); its defence points are in [rawDamage].
    final rank = VeteranRules.attackFactor(attacker);
    final damage = VeteranRules.roundWithRank(raw * attack * kind / defence * sword, raw * attack * rank * kind / defence * sword)
        .clamp(1, 999);
    final after = damageUnit(state, defender, damage, attacker.ownerID, isTower: isTower, spentId: spentId);
    return VeteranRules.afterHit(after, attacker, defender, killed: damage >= defender.currentHealth);
  }

  /// Every contribution to one attack of [attacker] on [defender], in the
  /// order the rules apply them (the fight preview lists them). Its
  /// [AttackBreakdown.damage] is what [performAttack] does.
  static AttackBreakdown breakdown(GameState state, Unit attacker, Unit defender) =>
      AttackBreakdown.of(state, attacker, defender);

  /// The defence points [defender] has on top of its own against [attacker]:
  /// its garrison ([GarrisonRules.bonus]) and, on the land of its own cities,
  /// one for each era the attacker is ahead (at most 3, [EraRules.gapDefence]).
  static int extraDefence(GameState state, Unit attacker, Unit defender) =>
      GarrisonRules.bonus(state, defender) + EraRules.gapDefence(state, attacker.ownerID, defender.ownerID, defender.position);

  /// [extraDefence] and the defence point of the defender's rank.
  static int totalExtraDefence(GameState state, Unit attacker, Unit defender) =>
      extraDefence(state, attacker, defender) + VeteranRules.defencePoints(defender);

  /// [attacker]'s damage on [defender] before research and the kind table:
  /// its attack less 5 % per point of the defender's defence, garrison and
  /// era gap and rank included ([totalExtraDefence]), never below a fifth (and
  /// at least 1).
  static int rawDamage(GameState state, Unit attacker, Unit defender) {
    final bonus = totalExtraDefence(state, attacker, defender);
    if (bonus == 0) return attacker.combatCapability!.calculateDamage(defender);
    final attack = attacker.combatCapability!.attackValue;
    final reduction = ((defender.defenseValue + bonus) * 0.05).clamp(0.0, GarrisonRules.maxReduction);
    final d = (attack * (1 - reduction)).round();
    return d < 1 ? 1 : d;
  }

  /// [defender] takes [damage]; it is removed (and [killedBy] scores) at 0.
  static GameState damageUnit(GameState state, Unit defender, int damage, String killedBy,
      {bool isTower = true, String? spentId}) {
    final remaining = defender.currentHealth - damage;
    final canTakeDamage = defender.combatCapability != null || defender is CivilianUnit;

    if (remaining <= 0 || !canTakeDamage) {
      final scored = ScoreService.handleUnitKill(state, defender, killedBy, isTowerKill: isTower);
      final from = scored.units;
      final places = GameState.placesOf(from, defender.id);
      if (places.length == 1) {
        // The one entry taken out (as the filter below would), noted so the
        // id index of the new list follows from the old one.
        final at = places.first;
        final units = from.sublist(0, from.length - 1);
        for (var i = at; i < units.length; i++) {
          units[i] = from[i + 1];
        }
        GameState.noteRemoved(units, from, at);
        if (spentId != null) _spend(units, spentId);
        return scored.copyWith(units: units);
      }
      final units = scored.units.where((u) => u.id != defender.id).toList();
      if (spentId != null) _spend(units, spentId);
      return scored.copyWith(units: units);
    }

    final Unit hurt = defender.combatCapability != null
        ? defender.copyWith(
            combatCapability:
                defender.combatCapability!.copyWith(currentHealth: remaining))
        : (defender as CivilianUnit).copyWithBase(currentHealth: remaining);
    final units = state.units.sublist(0); // a copy (sublist copies in one go)
    final replaced = GameState.placesOf(state.units, defender.id);
    for (final i in replaced) {
      units[i] = hurt;
    }
    if (spentId == null) {
      ListChanges.replaced(units, state.units, replaced);
    } else {
      final spent = GameState.placesOf(state.units, spentId);
      for (final i in spent) {
        units[i] = units[i].copyWith(actionsLeft: 0);
      }
      ListChanges.replaced(units, state.units, ({...replaced, ...spent}.toList()..sort()));
    }
    return state.copyWith(units: units);
  }

  /// The units of [id] in [units] (a new list) without actions left.
  static void _spend(List<Unit> units, String id) {
    for (final i in GameState.placesOf(units, id)) {
      units[i] = units[i].copyWith(actionsLeft: 0);
    }
  }

  /// Whether the table lets [attacker] hit [defender]: aircraft can only be
  /// hit by units that can shoot at the sky.
  static bool canHit(Unit attacker, Unit defender) =>
      !defender.isAir || attacker.spec.hitsAir;

  static bool _canAttack(GameState state, Unit attacker, Unit defender) {
    if (attacker.combatCapability == null) return false;
    if (!DiplomacyRules.atWar(state, attacker.ownerID, defender.ownerID)) return false;
    if (!canHit(attacker, defender)) return false;
    if (!attacker.combatCapability!.canAttackAt(attacker.position, defender.position)) {
      return false;
    }
    return attacker.actionsLeft > 0;
  }
}
