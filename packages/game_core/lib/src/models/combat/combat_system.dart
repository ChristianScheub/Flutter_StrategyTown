import '../../rules/fog_of_war.dart';
import '../../rules/laser_defence_rules.dart';
import '../list_changes.dart';
import '../buildings/building.dart';
import '../map/position.dart';
import '../resource/resource.dart';
import '../units/civilian/unit_base_classes.dart';
import '../units/unit.dart';
import '../game/game_state.dart';
import '../../rules/air/air_ground.dart';
import '../../rules/combat_rules.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/era_rules.dart';
import '../../rules/event_rules.dart';
import '../../rules/garrison_rules.dart';
import '../../rules/research_rules.dart';
import '../../rules/stealth_rules.dart';
import '../../rules/strike_rules.dart';
import '../../rules/veteran_rules.dart';
import 'attack_breakdown.dart';
import 'counter_table.dart';
import '../../services/score_service.dart';
import '../same_sort.dart';

/// One unit hit by a shot at a stack: the damage it takes (at most its
/// health) and whether it falls.
class StackHit {
  final Unit unit;
  final int damage;
  final bool killed;
  const StackHit(this.unit, this.damage, this.killed);
}

/// Unit-versus-unit combat. Owner-agnostic: the defender is simply a unit in
/// [GameState.units] that belongs to someone else.
class CombatSystem {
  /// Resolves one attack of [attacker] on [defender] and returns the new state.
  /// [attacker] may be a virtual unit (e.g. a tower) that is not in the state.
  /// With [spentId], the units of that id end the attack without actions
  /// left (as a copy of the result with them spent would), in the same copy. [hidden] is asked by a flight (see
  /// [CombatRules.targetAt]).
  static GameState performAttack(GameState state, Unit attacker, Unit defender, {String? spentId, Set<String>? hidden}) {
    if (!_canAttack(state, attacker, defender)) return state;

    final isTower = attacker.type == UnitType.virtualTower;
    final GameState hit;
    if (AirGround.isParked(state, defender)) {
      hit = _strikeParked(state, attacker, defender, spentId: spentId, hidden: hidden);
    } else {
      final damage = attackDamage(state, attacker, defender);
      final after = damageUnit(state, defender, damage, attacker.ownerID, isTower: isTower, spentId: spentId);
      hit = VeteranRules.afterHit(after, attacker, defender, killed: damage >= defender.currentHealth, own: true);
    }
    return attacker.spec.splash > 0 ? _splash(hit, attacker, splashHits(state, attacker, defender)) : hit;
  }

  // ---- area attacks (arsenal concept 6.2.1 rule 10) -----------------------------------------------

  /// The share of its damage that a unit in the area of a [UnitSpec.splash] attack takes (proposal): the aimed target takes all of it.
  static const double splashShare = 0.5;

  /// The units that an area attack of [attacker] on [target] hits besides [target] itself, in the order of the unit list: every other
  /// unit within [UnitSpec.splash] tiles (Manhattan) of the target's tile that belongs to a player the attacker's owner is at war with.
  /// Own units, allied units, units of players at peace and units aboard a boat (the boat is hit, not they) are never in it, and neither
  /// is a unit that the attacker could not hit at all (an aircraft, for a unit that cannot shoot at the sky). Empty for a unit without
  /// a splash. Buildings are never hurt by an area attack.
  static List<Unit> splashTargets(GameState state, Unit attacker, Unit target) {
    final radius = attacker.spec.splash;
    if (radius <= 0) return const [];
    final at = target.position;
    final out = <Unit>[];
    for (final u in state.units) {
      if (u.id == target.id || u.position.manhattanDistance(at) > radius) continue;
      if (!DiplomacyRules.atWar(state, attacker.ownerID, u.ownerID) || !canHitIn(state, attacker, u) || state.isEmbarked(u.id)) continue;
      out.add(u);
    }
    return out;
  }

  /// What the area of one attack takes besides the aimed target: [splashTargets], each with [splashShare] of what
  /// [attackDamage] gives against that unit (the matchup, the technologies and the rank are those of the attacker against *that* unit),
  /// at least 1 and at most its health. The attack and the preview ([AttackBreakdown.splash]) call this one function.
  static List<StackHit> splashHits(GameState state, Unit attacker, Unit target) {
    final hits = <StackHit>[];
    for (final u in splashTargets(state, attacker, target)) {
      var dealt = (attackDamage(state, attacker, u) * splashShare).round();
      if (dealt < 1) dealt = 1;
      if (dealt > u.currentHealth) dealt = u.currentHealth;
      hits.add(StackHit(u, dealt, dealt >= u.currentHealth));
    }
    return hits;
  }

  /// [state] after the area of an attack took [hits]; a stealth unit that survives is exposed (an area effect is not targeted, 6.2.2 rule 8).
  static GameState _splash(GameState state, Unit attacker, List<StackHit> hits) {
    if (hits.isEmpty) return state;
    var s = state;
    final alive = <String>[];
    for (final h in hits) {
      // The hit itself may have reached the unit already (what is left of it goes through the aircraft of an airfield).
      final unit = GameState.unitById(s.units, h.unit.id);
      if (unit == null) continue;
      final damage = h.damage < unit.currentHealth ? h.damage : unit.currentHealth;
      s = damageUnit(s, unit, damage, attacker.ownerID, isTower: false);
      if (damage < unit.currentHealth && unit.spec.stealth != null) alive.add(unit.id);
    }
    return StealthRules.expose(s, alive);
  }

  /// What one attack of [attacker] does to [defender]: at least 1, with no
  /// upper limit (only [Resource.maxAmount], against integer overflow).
  /// [airborne] says the defender is met in flight, wherever it stands in [state].
  static int attackDamage(GameState state, Unit attacker, Unit defender, {bool airborne = false}) {
    final parked = !airborne && AirGround.isParked(state, defender);
    final raw = parked ? attacker.combatCapability!.attackValue : rawDamage(state, attacker, defender);
    // Research: attackers hit harder, defenders take less. The table says
    // which kinds of target a unit is especially good (or bad) against.
    final attack = 1 + ResearchRules.attackBonus(state, attacker.ownerID, attacker.type);
    final defence = 1 + ResearchRules.defenceBonus(state, defender.ownerID, defender.type);
    final kind = parked ? CounterTable.maxMatchup : CounterTable.matchup(attacker.spec, defender.spec);
    // A stealth unit that is not exposed strikes harder (x1.25, 6.2.2 rule 9): flat, whether or not the target's side sees it, so the
    // preview leaks no detector. 1.0 for every other attacker (the product is then what it was).
    final stealth = StealthRules.strikeFactor(state, attacker);
    // The magic sword (events): doubles the attack around its bearer.
    final sword = EventRules.attackFactor(state, attacker);
    // Veterans: the attacker's rank is a factor of its own after the
    // technology bonus (VeteranRules); its defence points are in [rawDamage].
    final rank = VeteranRules.attackFactor(attacker);
    final laser = LaserDefenceRules.factorAgainstDrone(state, attacker, defender);
    final interception = StrikeRules.interceptionFactor(state, defender.position, attacker, defender.ownerID);
    return VeteranRules.roundWithRank(
        raw * attack * kind * stealth / defence * sword * interception * laser,
        raw * attack * rank * kind * stealth / defence * sword * interception * laser)
        .clamp(1, Resource.maxAmount);
  }

  /// The order a shot works through the units of one tile: fighters before
  /// workers, then the lowest health first (so the shot fells as many as it
  /// can), then the first in the list.
  static List<Unit> stackOrder(List<Unit> stack) {
    final indexed = [for (var i = 0; i < stack.length; i++) (i, stack[i])];
    indexed.sortSame((a, b) {
      final byKind = (b.$2.isCombatUnit ? 1 : 0).compareTo(a.$2.isCombatUnit ? 1 : 0);
      if (byKind != 0) return byKind;
      final byHealth = a.$2.currentHealth.compareTo(b.$2.currentHealth);
      return byHealth != 0 ? byHealth : a.$1.compareTo(b.$1);
    });
    return [for (final e in indexed) e.$2];
  }

  /// What one shot of [attacker] does to the units of a tile ([stack], in
  /// any order, all within its reach). The damage goes through them one after
  /// the other in [stackOrder], aircraft parked there after everything else:
  /// each unit takes the attack by its own defence; one that falls passes on
  /// the rest of the shot (the share of the attack left, by what the unit
  /// needed against what the shot would have done to it). The result lists the
  /// units hit, in that order.
  static List<StackHit> stackHits(GameState state, Unit attacker, List<Unit> stack) =>
      _through(state, attacker, _groundOrder(state, stack)).$1;

  static List<Unit> _groundOrder(GameState state, List<Unit> stack) {
    final parked = [for (final u in stack) if (u.isAir && AirGround.isParked(state, u)) u];
    if (parked.isEmpty) return stackOrder(stack);
    return [...stackOrder([for (final u in stack) if (!parked.contains(u)) u]), ...stackOrder(parked)];
  }

  /// The hits of one shot on [order], and the share of it left when every unit of [order] fell (else 0).
  static (List<StackHit>, double) _through(GameState state, Unit attacker, List<Unit> order) {
    final hits = <StackHit>[];
    var left = 1.0; // the share of the shot not used up yet
    var fallen = 0;
    for (final unit in order) {
      if (!_canAttack(state, attacker, unit)) {
        fallen++; // nothing this shot can stop at
        continue;
      }
      final full = attackDamage(state, attacker, unit);
      var dealt = hits.isEmpty ? full : (full * left).round();
      if (dealt < 1) break;
      if (dealt > unit.currentHealth) dealt = unit.currentHealth;
      final kills = dealt >= unit.currentHealth;
      hits.add(StackHit(unit, dealt, kills));
      if (!kills) break;
      fallen++;
      left -= unit.currentHealth / full;
      if (left <= 0) break;
    }
    return (hits, fallen == order.length && left > 0 ? left : 0);
  }

  /// [attacker] fires one shot at the tile of [stack] ([stackHits]). What is left of a shot after the aircraft parked on an
  /// airfield hits the airfield.
  static GameState performStackAttack(GameState state, Unit attacker, List<Unit> stack) {
    if (stack.isEmpty) return state;
    final order = _groundOrder(state, stack);
    final (hits, left) = _through(state, attacker, order);
    var s = state;
    final isTower = attacker.type == UnitType.virtualTower;
    for (final hit in hits) {
      s = damageUnit(s, hit.unit, hit.damage, attacker.ownerID, isTower: isTower);
      s = VeteranRules.afterHit(s, attacker, hit.unit, killed: hit.killed, own: true);
    }
    return AirGround.isParked(state, order.last) ? _overflow(s, attacker, order.last.position, left) : s;
  }

  /// One attack on the parked aircraft [aimed]: what is left when it falls goes on through the others parked there and
  /// then into the airfield.
  static GameState _strikeParked(GameState state, Unit attacker, Unit aimed, {String? spentId, Set<String>? hidden}) {
    // What the attacker's side does not see takes nothing of the rest (6.2.2 rule 8).
    final concealed = hidden ??
        (StealthRules.anyStealth(state.units)
            ? StealthRules.concealedFrom(state, Vision.sideOf(state, attacker.ownerID))
            : const <String>{});
    final others = [
      for (final u in state.units)
        if (u.id != aimed.id &&
            u.position == aimed.position &&
            u.ownerID == aimed.ownerID &&
            !concealed.contains(u.id) &&
            AirGround.isParked(state, u))
          u,
    ];
    final (hits, left) = _through(state, attacker, [aimed, ...stackOrder(others)]);
    var s = state;
    for (final hit in hits) {
      s = damageUnit(s, hit.unit, hit.damage, attacker.ownerID, isTower: false, spentId: spentId);
      s = VeteranRules.afterHit(s, attacker, hit.unit, killed: hit.killed, own: true);
    }
    return _overflow(s, attacker, aimed.position, left);
  }

  /// [state] after the share [left] of an attack of [attacker] reached the airfield at [at]. A melee unit and no share
  /// bring it below 1 health.
  static GameState _overflow(GameState state, Unit attacker, Position at, double left) {
    if (left <= 0) return state;
    for (final b in state.buildings) {
      if (b.type != BuildingType.airfield || b.position != at) continue;
      if (!DiplomacyRules.atWar(state, attacker.ownerID, b.ownerID)) continue;
      return CombatRules.airfieldHit(state, attacker, b, left);
    }
    return state;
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
        units[i] = units[i].spent();
      }
      ListChanges.replaced(units, state.units, ({...replaced, ...spent}.toList()..sort()));
    }
    return state.copyWith(units: units);
  }

  /// The units of [id] in [units] (a new list) without actions left.
  static void _spend(List<Unit> units, String id) {
    for (final i in GameState.placesOf(units, id)) {
      units[i] = units[i].spent();
    }
  }

  /// Whether the table lets [attacker] hit [defender]: aircraft can only be
  /// hit by units that can shoot at the sky.
  static bool canHit(Unit attacker, Unit defender) =>
      !defender.spec.expendable && (!defender.isAir || attacker.spec.hitsAir);

  /// [canHit] as things stand: an aircraft parked on an airfield is a target for every attacker.
  static bool canHitIn(GameState state, Unit attacker, Unit defender) =>
      canHit(attacker, defender) || defender.isAir && AirGround.isParked(state, defender);

  static bool _canAttack(GameState state, Unit attacker, Unit defender) {
    if (attacker.combatCapability == null) return false;
    if (!DiplomacyRules.atWar(state, attacker.ownerID, defender.ownerID)) return false;
    if (!canHitIn(state, attacker, defender)) return false;
    if (!attacker.combatCapability!.canAttackAt(attacker.position, defender.position)) {
      return false;
    }
    return attacker.actionsLeft > 0;
  }
}
