import '../models/combat/combat_system.dart';
import '../models/game/game_state.dart';
import '../models/game/game_events.dart';
import '../models/list_changes.dart';
import '../models/units/unit.dart';

/// The rank of a fighting unit. It follows from its experience
/// ([VeteranRules.rankFor]) and is never stored.
enum UnitRank {
  recruit('Recruit'),
  veteran('Veteran'),
  elite('Elite');

  final String label;
  const UnitRank(this.label);

  /// The next rank (null for the highest one).
  UnitRank? get next =>
      index + 1 < UnitRank.values.length ? UnitRank.values[index + 1] : null;
}

/// The groups the army overview counts units in (the same lines the military
/// mastery of the research tree uses).
enum ArmyGroup {
  infantry('Infantry'),
  ranged('Ranged'),
  cavalry('Cavalry'),
  siege('Siege'),
  armour('Armour'),
  navy('Navy'),
  air('Air');

  final String label;
  const ArmyGroup(this.label);
}

/// How many units of a player stand on each rank (army overview).
class RankCounts {
  final int recruits;
  final int veterans;
  final int elites;

  const RankCounts([this.recruits = 0, this.veterans = 0, this.elites = 0]);

  int get total => recruits + veterans + elites;

  int of(UnitRank rank) => switch (rank) {
        UnitRank.recruit => recruits,
        UnitRank.veteran => veterans,
        UnitRank.elite => elites,
      };

  /// Share of the units on [rank] (0 without units).
  double share(UnitRank rank) => total == 0 ? 0 : of(rank) / total;

  RankCounts plus(UnitRank rank) => RankCounts(
        recruits + (rank == UnitRank.recruit ? 1 : 0),
        veterans + (rank == UnitRank.veteran ? 1 : 0),
        elites + (rank == UnitRank.elite ? 1 : 0),
      );

  @override
  bool operator ==(Object other) =>
      other is RankCounts &&
      other.recruits == recruits &&
      other.veterans == veterans &&
      other.elites == elites;

  @override
  int get hashCode => Object.hash(recruits, veterans, elites);

  @override
  String toString() => 'RankCounts($recruits/$veterans/$elites)';
}

/// The army of one player by rank, as a whole and by group.
class ArmyRanks {
  final RankCounts total;
  final Map<ArmyGroup, RankCounts> byGroup;

  const ArmyRanks(this.total, this.byGroup);
}

/// Veterans: fighting units earn experience in fights and rise from Recruit
/// to Veteran and Elite (docs/veterans.md). This is the one place with the
/// numbers; combat, the fight preview, the computer players and the army
/// overview all go through them.
///
/// Experience (XP) is a field of the unit's [CombatCapability]. Rules:
///  * A unit that attacks a combat-capable unit ([isCombatCapable]) gets
///    [hitXp] for the hit, and [killXp] more if the hit kills.
///  * Not for a target that could not hit the attacker back ([retaliates]:
///    ground units against aircraft they cannot shoot at), and never for
///    attacks on buildings and walls (they do not go through unit combat) or
///    on civilians (not combat-capable). A unit attacks once per round, so
///    nobody can hit the same unit twice in a round: the same pair cannot be
///    farmed beyond one hit a round.
///  * The defender of a hit it survives gets [guardXp], once per round, and
///    only while it has less than [guardLimit] XP: standing guard makes a
///    Veteran, never an Elite.
///  * Healing keeps XP, death loses it, research and upgrades copy it.
///  * Commanders have no rank (their role is the commander and the sword of
///    the events).
///
/// Bonuses, in the order they enter a fight (see [CombatSystem.breakdown]):
///  1. the defender's defence points: its own, plus garrison, era gap and
///     [defencePoints] of its rank; 5 % less damage per point, never more
///     than 80 % less ([GarrisonRules.maxReduction]);
///  2. the attacker's technology bonus (research and mastery, together at
///     most +150 %, [ResearchRules.attackBonus]) times the defender's
///     technology defence;
///  3. the attacker's rank, [attackFactor], a separate factor on top of 2;
///  4. the kind table, the magic sword.
class VeteranRules {
  VeteranRules._();

  // ---- ranks ---------------------------------------------------------------------

  /// XP a unit needs for each rank above Recruit.
  static const int veteranXp = 8;
  static const int eliteXp = 32;

  // ---- experience ------------------------------------------------------------------

  /// A hit on a combat-capable unit.
  static const int hitXp = 1;

  /// A kill of a combat-capable unit, on top of the hit.
  static const int killXp = 3;

  /// The defender of a hit it survives, once per round.
  static const int guardXp = 1;

  /// Guard XP only counts while the unit has less than this.
  static const int guardLimit = veteranXp;

  // ---- bonuses ---------------------------------------------------------------------

  /// Attack bonus of Veteran and Elite (a share of the attack).
  static const double veteranAttack = 0.08;
  static const double eliteAttack = 0.15;

  /// Defence points the Elite gets, in the 5 % per point rule (so the 80 %
  /// cap holds).
  static const int eliteDefencePoints = 1;

  // ---- rounding ---------------------------------------------------------------------------

  /// A gain of at least this much (before rounding) is never lost in the
  /// rounding of a small damage: it counts as one point.
  static const double minRoundedGain = 0.3;

  /// The damage of a hit as a whole number: [withRank] rounded, but a rank
  /// bonus that adds at least [minRoundedGain] over [withoutRank] is worth at
  /// least one point, so +8% is not swallowed when the damage is small.
  static int roundWithRank(double withoutRank, double withRank) {
    final plain = withoutRank.round();
    final ranked = withRank.round();
    if (ranked <= plain &&
        withRank - withoutRank >= minRoundedGain &&
        withoutRank >= 1) return plain + 1;
    return ranked;
  }

  // ---- the promotion record -----------------------------------------------------------

  /// How many promotions [GameEvents.promotions] keeps (the newest).
  static const int promotionLimit = 200;

  // ---- queries -----------------------------------------------------------------------

  static int xpOf(Unit unit) => unit.combatCapability?.xp ?? 0;

  static UnitRank rankFor(int xp) => xp >= eliteXp
      ? UnitRank.elite
      : (xp >= veteranXp ? UnitRank.veteran : UnitRank.recruit);

  static UnitRank rankOf(Unit unit) => rankFor(xpOf(unit));

  /// XP still missing for the next rank (null: Elite already).
  static int? xpToNext(Unit unit) {
    final xp = xpOf(unit);
    if (xp >= eliteXp) return null;
    return (xp >= veteranXp ? eliteXp : veteranXp) - xp;
  }

  /// The XP a rank starts at.
  static int xpFor(UnitRank rank) => switch (rank) {
        UnitRank.recruit => 0,
        UnitRank.veteran => veteranXp,
        UnitRank.elite => eliteXp,
      };

  /// The factor on the attack of a unit of [rank].
  static double attackFactorOfRank(UnitRank rank) => switch (rank) {
        UnitRank.recruit => 1.0,
        UnitRank.veteran => 1 + veteranAttack,
        UnitRank.elite => 1 + eliteAttack,
      };

  /// The extra defence points of a unit of [rank].
  static int defencePointsOfRank(UnitRank rank) =>
      rank == UnitRank.elite ? eliteDefencePoints : 0;

  /// The factor on [unit]'s attack from its rank (1.0 for a unit without one).
  static double attackFactor(Unit unit) {
    final xp = xpOf(unit);
    return xp < veteranXp ? 1.0 : attackFactorOfRank(rankFor(xp));
  }

  /// The defence points [unit] has from its rank.
  static int defencePoints(Unit unit) =>
      xpOf(unit) < eliteXp ? 0 : eliteDefencePoints;

  /// Whether [unit] is a unit that can fight (has an attack) and so may be
  /// worth experience when it is hit: not a civilian, not a scout or boat
  /// without an attack, not a building, not the tower's virtual unit.
  static bool isCombatCapable(Unit unit) =>
      unit.type != UnitType.virtualTower &&
      (unit.combatCapability?.attackValue ?? 0) > 0;

  /// Whether [unit] can earn experience at all (combat-capable, and not a
  /// commander).
  static bool canRank(Unit unit) =>
      isCombatCapable(unit) && unit.type != UnitType.commander;

  /// Whether [target] could hit [attacker] back: it must be combat-capable
  /// and its kind of attack must reach the attacker (aircraft can only be hit
  /// by units that shoot at the sky).
  static bool retaliates(Unit attacker, Unit target) =>
      isCombatCapable(target) && CombatSystem.canHit(target, attacker);

  /// The group of the army overview [type] belongs to (null: none).
  static ArmyGroup? groupOf(UnitType type) => switch (type) {
        UnitType.soldierTroop ||
        UnitType.mercenary ||
        UnitType.paratrooper ||
        UnitType.pikeman ||
        UnitType.specialForces ||
        UnitType.marines ||
        UnitType.legionary ||
        UnitType.partisan ||
        UnitType.motorizedInfantry =>
          ArmyGroup.infantry,
        UnitType.archer ||
        UnitType.musketeer ||
        UnitType.machineGunTeam ||
        UnitType.antiTankGun ||
        UnitType.mobileFlak =>
          ArmyGroup.ranged,
        UnitType.knight ||
        UnitType.rider ||
        UnitType.dragoon ||
        UnitType.warElephant =>
          ArmyGroup.cavalry,
        UnitType.ram ||
        UnitType.cannon ||
        UnitType.rocketLauncher ||
        UnitType.selfPropelledGun ||
        UnitType.catapult ||
        UnitType.howitzer ||
        UnitType.gasArtillery =>
          ArmyGroup.siege,
        UnitType.tank ||
        UnitType.tankDestroyer ||
        UnitType.heavyTank ||
        UnitType.lightTank ||
        UnitType.mechanizedInfantry ||
        UnitType.armouredCar =>
          ArmyGroup.armour,
        UnitType.warship ||
        UnitType.cruiser ||
        UnitType.galleon ||
        UnitType.flakCruiser ||
        UnitType.submarine ||
        UnitType.destroyer ||
        UnitType.nuclearSubmarine ||
        UnitType.carrier ||
        UnitType.galley =>
          ArmyGroup.navy,
        UnitType.fighter ||
        UnitType.bomber ||
        UnitType.patrolBomber ||
        UnitType.attackHelicopter ||
        UnitType.stealthFighter ||
        UnitType.stealthBomber ||
        UnitType.airship ||
        UnitType.jetFighter ||
        UnitType.jetBomber ||
        UnitType.heavyBomber ||
        UnitType.strikeFighter ||
        UnitType.aswHelicopter =>
          ArmyGroup.air,
        _ => null,
      };

  /// The ranks of the army of [playerId] (every unit that can have a rank),
  /// as a whole and by group.
  static ArmyRanks armyRanks(GameState state, String playerId) {
    var total = const RankCounts();
    final groups = <ArmyGroup, RankCounts>{};
    for (final u in state.units) {
      if (u.ownerID != playerId || !canRank(u)) continue;
      final rank = rankOf(u);
      total = total.plus(rank);
      final g = groupOf(u.type);
      if (g != null) groups[g] = (groups[g] ?? const RankCounts()).plus(rank);
    }
    return ArmyRanks(total, groups);
  }

  /// The promotions of round [round] (newest last).
  static List<Promotion> promotionsOf(GameState state, int round) => [
        for (final p in state.events.promotions)
          if (p.round == round) p
      ];

  // ---- troops --------------------------------------------------------------------------

  /// XP of one unit made of several ([xp], [weight] each, e.g. their health):
  /// the weighted average rounded down, so a few green recruits dilute a
  /// veteran and nobody gains rank by merging. (Nothing in the game merges
  /// units today; this is the rule for the day something does.)
  static int mergedXp(List<(int xp, int weight)> parts) {
    var sum = 0, weights = 0;
    for (final (xp, w) in parts) {
      sum += xp * w;
      weights += w;
    }
    return weights == 0 ? 0 : sum ~/ weights;
  }

  /// XP of each part when a unit is split: every part keeps it (a split unit
  /// does not lose its training, and merging again dilutes nothing).
  static int splitXp(int xp) => xp;

  // ---- earning experience --------------------------------------------------------------

  /// Gives out experience after [attacker] hit [defender] (the state before
  /// the hit, [after] the state after it). [killed]: the hit removed it.
  ///
  /// With [own], [after] was made by the hit just now and nobody else has seen
  /// its units: its list takes the experience in place instead of a copy.
  static GameState afterHit(GameState after, Unit attacker, Unit defender,
      {required bool killed, bool own = false}) {
    final virtual = attacker.type == UnitType.virtualTower;
    var attackerGain = 0;
    if (!virtual && canRank(attacker) && retaliates(attacker, defender)) {
      attackerGain = hitXp + (killed ? killXp : 0);
    }
    var guard = false;
    final dcap = defender.combatCapability;
    if (!killed &&
        dcap != null &&
        canRank(defender) &&
        dcap.xp < guardLimit &&
        dcap.guardRound != after.turn) {
      guard = true;
    }
    if (attackerGain == 0 && !guard) return after;

    final units = own ? after.units : after.units.sublist(0);
    final places = <int>[];
    final promoted = <Promotion>[];
    if (attackerGain > 0) {
      for (final i in GameState.placesOf(after.units, attacker.id)) {
        final u = after.units[i];
        final cap = u.combatCapability;
        if (cap == null) continue;
        final xp = cap.xp + attackerGain;
        units[i] = u.copyWith(combatCapability: cap.copyWith(xp: xp));
        places.add(i);
        _noteRank(promoted, after, u, cap.xp, xp);
      }
    }
    if (guard) {
      for (final i in GameState.placesOf(after.units, defender.id)) {
        final u = units[i];
        final cap = u.combatCapability;
        if (cap == null) continue;
        final xp = cap.xp + guardXp;
        units[i] = u.copyWith(
            combatCapability: cap.copyWith(xp: xp, guardRound: after.turn));
        places.add(i);
        _noteRank(promoted, after, u, cap.xp, xp);
      }
    }
    if (places.isEmpty) return after;
    places.sort();
    if (own) {
      ListChanges.replacedMore(units, places);
      return promoted.isEmpty
          ? after
          : after.copyWith(events: after.events.withPromotions(promoted));
    }
    ListChanges.replaced(units, after.units, places);
    final next = after.copyWith(units: units);
    return promoted.isEmpty
        ? next
        : next.copyWith(events: next.events.withPromotions(promoted));
  }

  static void _noteRank(
      List<Promotion> out, GameState state, Unit u, int before, int now) {
    final from = rankFor(before), to = rankFor(now);
    if (from == to) return;
    out.add(Promotion(
      round: state.turn,
      unitId: u.id,
      unitType: u.type,
      owner: u.ownerID,
      rank: to,
      x: u.position.x,
      y: u.position.y,
    ));
  }
}
