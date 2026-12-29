import 'dart:math' as math;

import '../../models/combat/combat_role.dart';
import '../../models/combat/counter_table.dart';
import '../../models/game_rng.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';
import '../../models/units/unit_spec.dart';
import '../../models/resource/resource.dart';
import 'ai_levels.dart';
import 'ai_profile.dart';
import 'ai_view.dart';
import '../../models/same_sort.dart';

/// Chooses which unit types a computer player trains (arsenal concept, 6.5 "Components", ADR-004).
///
/// The modules that choose a type (`TrainingModule`, `FleetModule`, `AirModule`) decide **how much** of each class they want, as
/// the knobs of the network and the plan say; the picker only orders the **candidates of one class** (the units the AI can train now:
/// research, building, resources), best first. The score of a candidate type `c` is
///
///     strength(c) * offence'(c) / exposure'(c) / cost(c) * diversity(c)
///
/// where `offence(c)` is how well `c` hits the visible enemy army (the mean matchup of `c` against its units, 0 against an aircraft
/// that `c` cannot shoot at) and `exposure(c)` how hard that army hits `c` (the mean matchup of its units against `c`), the two
/// blended with the neutral value 1.0 by the weight of the level (`ArsenalSkill.counterWeight`: 0, 0.5 or 1.0):
/// `offence' = (1 - w) + w * offence` and `exposure' = max(0.1, (1 - w) + w * exposure)` (the floor keeps the division defined when
/// nothing of the enemy can hit `c`); a level that plays to win drops `cost(c)` once its stores hold the dearest candidate
/// [richFactor] times over (then the number of recruits a round limits the army, not their price); `diversity(c) = 1 / (1 + 0.5 * ownShare(role(c)))` keeps the AI from building one role only.
/// The enemy mix is read by unit type rather than by role, so that the domain factors (flak against aircraft) count with the role
/// row. **At `ArsenalSkill.none` the input order is returned unchanged**, and nothing is drawn from [GameRng].
final class CounterPicker {
  CounterPicker._();

  /// How little of the exposure is ever used as a divisor (proposal of 6.5).
  static const double exposureFloor = 0.1;

  /// How much one share of the own army in a role cuts the score of a candidate of that role (proposal of 6.5).
  static const double diversityWeight = 0.5;

  /// Land candidates arrive strongest first. Preserve that order when
  /// there is no visible army to counter. The purchase still checks cost.
  static List<UnitType> rankLand(
    AiView view,
    AiProfile profile,
    List<UnitType> candidates, {
    required double Function(UnitType) strengthOf,
    required double Function(UnitType) costOf,
    EnemyMix Function()? enemy,
  }) {
    if (profile.arsenal == ArsenalSkill.none || candidates.length < 2) return List.of(candidates);
    final seen = enemy?.call() ?? EnemyMix(view.enemyArmy);
    if (seen.army.isEmpty) return List.of(candidates);
    final ranked = rank(view, profile, candidates, strengthOf: strengthOf, costOf: costOf, enemy: seen);
    // A cheap specialist should not fill every subsequent training slot.
    // Once its role covers the threats it counters, restore strength order.
    final pick = UnitSpecs.of(ranked.first);
    if (ranked.first != candidates.first) {
      final coverage = view.roleCount(pick.role);
      if (coverage > 0) {
        var threats = 0;
        for (final enemy in seen.army) {
          if (enemy.type == UnitType.commander || enemy.spec.role == CombatRole.none) continue;
          if (_hit(pick, enemy.spec) > 1 || (enemy.isAir && pick.hitsAir)) {
            if (++threats > coverage) return ranked;
          }
        }
        return List.of(candidates);
      }
    }
    return ranked;
  }

  /// [candidates] ordered best first for [profile] (equal scores keep the input order), as a new list. With
  /// [ArsenalSkill.none] the list is the input order and nothing else happens.
  ///
  /// [strengthOf] and [costOf] default to the strength of the unit that the table makes and the food it costs; a module passes what it
  /// knows (its trainer's price, the strength it has already worked out).
  static List<UnitType> rank(
    AiView view,
    AiProfile profile,
    List<UnitType> candidates, {
    double Function(UnitType type)? strengthOf,
    double Function(UnitType type)? costOf,
    EnemyMix? enemy,
  }) {
    final out = List<UnitType>.of(candidates);
    if (profile.arsenal == ArsenalSkill.none || out.length < 2) return out;
    final w = profile.arsenal.counterWeight;
    final mix = enemy?.byType ?? _mix(view.enemyArmy);
    final own = _roleShares(view);
    final rich = profile.ambition >= AiLevels.playsToWin.threshold &&
        AiExperiment.on('richArmy') &&
        !AiExperiment.priceRanked.contains(view.me) &&
        _rich(view, candidates, costOf ?? _foodCost);
    final scores = <UnitType, double>{};
    for (final c in candidates) {
      scores[c] = score(
        c,
        enemy: mix,
        ownShare: own[UnitSpecs.of(c).role] ?? 0.0,
        weight: w,
        strength: (strengthOf ?? UnitFacts.strengthOf)(c),
        cost: rich ? 1 : (costOf ?? _foodCost)(c),
      );
    }
    final index = {for (var i = 0; i < candidates.length; i++) candidates[i]: i};
    out.sortSame((a, b) {
      final byScore = scores[b]!.compareTo(scores[a]!);
      return byScore != 0 ? byScore : index[a]!.compareTo(index[b]!);
    });
    return out;
  }

  /// The score of one candidate type against [enemy] (the visible army by type), see the class comment.
  static double score(
    UnitType c, {
    required Map<UnitType, int> enemy,
    required double ownShare,
    required double weight,
    required double strength,
    required double cost,
  }) {
    final spec = UnitSpecs.of(c);
    var offence = 1.0, exposure = 1.0;
    final n = enemy.values.fold(0, (a, b) => a + b);
    if (n > 0) {
      offence = 0;
      exposure = 0;
      enemy.forEach((type, count) {
        final other = UnitSpecs.of(type);
        offence += count * _hit(spec, other);
        exposure += count * _hit(other, spec);
      });
      offence /= n;
      exposure /= n;
    }
    final offenceBlend = (1 - weight) + weight * offence;
    final exposureBlend = math.max(exposureFloor, (1 - weight) + weight * exposure);
    return strength * offenceBlend / exposureBlend / math.max(1.0, cost) / (1 + diversityWeight * ownShare);
  }

  /// What one strike of [attacker] does to [defender] in units of its raw damage: the matchup, or nothing at all when the table does
  /// not let it hit (an aircraft is hit only by units that shoot at the sky). **For the score of a candidate only**: the comparisons of
  /// strength ([matchupPowerOf]) read the matchup itself.
  static double _hit(UnitSpec attacker, UnitSpec defender) =>
      defender.domain == UnitDomain.air && !attacker.hitsAir ? 0.0 : CounterTable.matchup(attacker, defender);

  /// The visible army by type (units without a role, the commander among them, carry no weight).
  static Map<UnitType, int> _mix(List<Unit> army) {
    final out = <UnitType, int>{};
    for (final u in army) {
      if (u.type == UnitType.commander || UnitSpecs.of(u.type).role == CombatRole.none) continue;
      out[u.type] = (out[u.type] ?? 0) + 1;
    }
    return out;
  }

  /// The share of each role among the own fighting units (all domains).
  static Map<CombatRole, double> _roleShares(AiView view) {
    final counts = <CombatRole, int>{};
    var total = 0;
    final units = view.myUnits;
    for (var i = 0; i < units.length; i++) {
      final u = units[i];
      if (!u.isCombatUnit || u.type == UnitType.commander) continue;
      final role = UnitSpecs.of(u.type).role;
      if (role == CombatRole.none) continue;
      counts[role] = (counts[role] ?? 0) + 1;
      total++;
    }
    return total == 0 ? const {} : {for (final e in counts.entries) e.key: e.value / total};
  }

  /// Stores that hold the dearest of [candidates] this many times over: the price no longer limits anything.
  static const richFactor = 40;

  static bool _rich(AiView view, List<UnitType> candidates, double Function(UnitType) costOf) {
    var dearest = 0.0;
    for (final c in candidates) {
      final cost = costOf(c);
      if (cost > dearest) dearest = cost;
    }
    final need = dearest * richFactor;
    return view.amount(ResourceType.food) >= need && view.amount(ResourceType.iron) >= need;
  }

  static double _foodCost(UnitType t) => UnitSpecs.of(t).foodCost.toDouble();

  /// The strength of [mine] against [theirs]: `powerOf` of each unit times how well its type hits the opposing mix, blended
  /// with 1.0 by [weight] (`ArsenalSkill.counterWeight`; 0 gives the plain sum, so a level without the dial compares as before).
  /// The strengths are those of `AiView.powerOf` (mastery and rank included) and are what the modules compare; the raw
  /// `strengthOf` and `powerOf` that the network sees are unchanged (C-04).
  ///
  /// The factor is the matchup of the table, **without the zero of the score** ([score] gives a unit that cannot shoot at aircraft an
  /// offence of 0 against them, which is what ranks the mobile flak first against a bomber): a comparison of strengths asks how much
  /// stronger one side is in the table's terms, and a land unit without a row against aircraft is a plain 1.0 against them, as it is at
  /// `ArsenalSkill.none`. With the zero, an enemy air force alone made "my strength" shrink to the towers and the city (weight 1) or
  /// to half (weight 0.5): the threat level rose and `fightersClose` turned on whenever an aircraft was in sight, and Medium pinned twice
  /// as many defenders against a bomber (review of stage 1, finding 1; D-71). What counters aircraft keeps its factor (the flak x2.5).
  static double matchupPower(AiView view, List<Unit> mine, List<Unit> theirs, {required double weight}) {
    final power = matchupPowerOf(view, theirs, weight: weight);
    var sum = 0.0;
    for (final u in mine) {
      sum += power(u);
    }
    return sum;
  }

  /// The strength of one unit against [theirs] (see [matchupPower], whose sum is made of these): the factor per unit type is worked
  /// out once per call of this method, so a loop over many units builds the opposing mix once.
  static double Function(Unit) matchupPowerOf(AiView view, List<Unit> theirs, {required double weight}) {
    double plain(Unit u) => AiView.powerOf(view.state, u);
    if (weight == 0 || theirs.isEmpty) return plain;
    final enemy = _mix(theirs);
    final n = enemy.values.fold(0, (a, b) => a + b);
    if (n == 0) return plain;
    final byType = <UnitType, double>{};
    return (u) {
      final avg = byType[u.type] ??= () {
        final spec = UnitSpecs.of(u.type);
        var total = 0.0;
        enemy.forEach((type, count) => total += count * CounterTable.matchup(spec, UnitSpecs.of(type)));
        return total / n;
      }();
      return plain(u) * ((1 - weight) + weight * avg);
    };
  }
}

/// What the picker reads of a unit type that the table does not hold (the strength of the unit that `UnitFactory.createUnit` makes: the
/// knight, the soldier troop and the archer are hand-written classes whose table row has an attack of 0). Worked out once per type;
/// making a unit draws an id, and a later question draws one too (without making it), so the ids of the units made after it are the same
/// whether the answer was known or not (the way `TrainingModule` keeps its own facts).
final class UnitFacts {
  UnitFacts._();

  static final List<double?> _strength = List.filled(UnitType.values.length, null);

  /// `AiView.strengthOf` of a fresh unit of [type].
  static double strengthOf(UnitType type) {
    final known = _strength[type.index];
    if (known != null) {
      GameRng.skipId();
      return known;
    }
    final unit = UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: '');
    return _strength[type.index] = AiView.strengthOf(unit);
  }
}

/// The enemy army in sight and how many of each type it holds (counted when
/// first asked), for a module that ranks against the same army many times.
final class EnemyMix {
  EnemyMix(this.army);

  final List<Unit> army;
  late final Map<UnitType, int> byType = CounterPicker._mix(army);
}
