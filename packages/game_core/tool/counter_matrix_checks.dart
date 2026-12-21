import 'package:game_core/game_core.dart';

import 'counter_matrix_passes.dart';
import 'counter_matrix_rows.dart';

/// The cross-checks of 6.3 over a pass of `tool/counter_matrix.dart` (PR 1.0): the fight of one pair is a function, so the
/// same checks run over the engagement pass, the reach pass at stride 1 and the reach pass at stride 2 (check (d)).

/// The fight of one cost-equal pair, [a] against [b] (the averages of both starting orders).
typedef Fight = Outcome Function(UnitRow a, UnitRow b);

/// A unit that beats another wins with this much more force left (in share of the starting health, 6.3 (b), proposal).
const double beatMargin = 0.25;

/// The factor from which an entry of the table is a **counter** (6.2.1 rule 7: "a unit type whose matchup against it is at
/// least 1.3"); a milder entry is a tilt that the report lists and does not gate.
const double counterFactor = 1.3;

/// The factor from which an entry is a **hard counter**, the one that check (a) gates: at equal strength a side with the factor
/// `f` keeps `sqrt(1 - 1/f^2)` of its force (42 % at 1.1, 64 % at 1.3, 70 % at 1.4, 78 % at 1.6, 83 % at 1.8), so "60 % left" is a
/// fair demand of a hard counter. A soft counter (1.3 to 1.5) is listed: it is decided by what a unit costs and what its body
/// is, not by the factor (the machine-gun team has the body of an archer, and at its price it loses to the infantry that the
/// table makes it strong against).
const double hardCounterFactor = 1.6;

/// Whether a pair is an engagement: each side can hit the other. A pair in which only one side can hit (a tank cannot hit a
/// fighter, a bomber cannot be hit by a land unit without a gun in the sky) is no fight: the counter is a unit that shoots
/// at the sky, which rule 7 (a) of 6.2.1 asks for, so check (b) counts engagements only.
bool isEngagement(UnitRow a, UnitRow b) => canHit(a, b) && canHit(b, a);

/// One pair of a counter relation: the counter side [counter] against the unit [target] it is strong against.
class PairCheck {
  final UnitRow counter, target;
  final Outcome outcome;

  const PairCheck(this.counter, this.target, this.outcome);

  /// The counter side wins with at least [forceToWin] of its force left.
  bool get holds => outcome.forceA >= forceToWin && outcome.margin > 0;
}

/// One entry of the counter table (the role [counter] is strong against the role [target], factor above 1) over the unit types
/// that exist: for every unit type of the target role, the best unit type of the counter role against it (a player who needs a
/// counter builds the one that counters best; a scout or a siege unit of the same role is no measure of the counter).
class RelationCheck {
  final CombatRole counter, target;
  final double factor;
  final List<PairCheck> pairs;

  const RelationCheck(this.counter, this.target, this.factor, this.pairs);

  /// The best pair against each unit type of the target role (the counter side that keeps the most), in the order of the types.
  List<PairCheck> get best {
    final byTarget = <UnitType, PairCheck>{};
    for (final p in pairs) {
      final known = byTarget[p.target.type];
      if (known == null || p.outcome.forceA > known.outcome.forceA) byTarget[p.target.type] = p;
    }
    return byTarget.values.toList();
  }

  /// The mean share of its force that the best counter keeps against a unit type of the target role.
  double get meanForce => best.isEmpty ? 1.0 : best.fold(0.0, (a, p) => a + p.outcome.forceA) / best.length;

  /// The targets against which the best counter wins with at least [forceToWin] of its force.
  int get holding => best.where((p) => p.holds).length;

  /// The pair in which the best counter keeps the least.
  PairCheck? get worst => best.isEmpty ? null : best.reduce((a, b) => a.outcome.forceA <= b.outcome.forceA ? a : b);

  /// Whether check (a) gates the entry: it is a hard counter (factor [hardCounterFactor] or more), not a soft counter or a tilt.
  bool get gated => factor >= hardCounterFactor;

  /// The kind of entry for the report: `hard`, `soft` (a counter of [counterFactor] or more) or `tilt`.
  String get kind => gated ? 'hard' : factor >= counterFactor ? 'soft' : 'tilt';

  /// Check (a): the best counter side keeps at least [forceToWin] of its force on average over the target types (a soft counter,
  /// a tilt, and a relation with no pair of unit types that exist, hold for the moment).
  bool get holds => !gated || pairs.isEmpty || meanForce >= forceToWin;
}

/// The entries of the counter table with a factor above 1: the counter role, the role it is strong against and the factor.
List<(CombatRole, CombatRole, double)> tableRelations() => [
      for (final counter in CombatRole.values)
        for (final target in CounterTable.strongAgainstOf(counter)) (counter, target, CounterTable.factor(counter, target)),
    ];

/// Check (a): every entry of the counter table ([relations], the table's own by default), over the pairs of the armed unit
/// types of [rows] in which the counter side can hit the target (the target need not be able to hit back: a fighter against a
/// bomber).
List<RelationCheck> relationChecks(List<UnitRow> rows, Fight fight, {List<(CombatRole, CombatRole, double)>? relations}) {
  final out = <RelationCheck>[];
  for (final (counter, target, factor) in relations ?? tableRelations()) {
    final pairs = <PairCheck>[];
    for (final a in rows.where((r) => r.role == counter)) {
      for (final b in rows.where((r) => r.role == target)) {
        if (canHit(a, b)) pairs.add(PairCheck(a, b, fight(a, b)));
      }
    }
    out.add(RelationCheck(counter, target, factor, pairs));
  }
  return out;
}

/// The most of the other armed types of its domain that a unit type may beat at equal cost: three quarters (a Proposed value of
/// this stage: the line units of the roster beat 8 to 13 of the 15 other land types, the specialists beat the roles that the table
/// makes them strong against, which is most of the land roster, so "half" of the first design cannot hold for a counter unit).
const double beatLimit = 0.75;

/// Whether [a] is a hard counter of the role of [b] (factor [hardCounterFactor] or more): check (a) gates that relation, so check (b)
/// does not count the type among those that [a] beats (D-49: a unit that the table makes the counter of a role is no dominator for
/// beating it; the submarine against the four types of the warship role, which hold the galleon, the strongest ship).
bool isHardCounterOf(UnitRow a, UnitRow b) => CounterTable.factor(a.role, b.role) >= hardCounterFactor;

/// Check (b) for one unit type: the other armed types of its domain that it beats at equal cost, the types of a role that it is a hard
/// counter of ([exempt]) left out (they are checked by (a)).
class BeatCount {
  final UnitRow unit;
  final List<UnitRow> beaten;

  /// The types of its domain that it beats and that are not counted, because it is a hard counter of their role.
  final List<UnitRow> exempt;

  /// The number of other armed types of the same domain.
  final int others;

  /// Whether the check gates this type: a type that the stage adds (the roster of today is printed, not gated, because stage 1
  /// changes no existing stat).
  final bool gated;

  const BeatCount(this.unit, this.beaten, this.others, {this.gated = true, this.exempt = const []});

  /// No unit type of the stage beats more than [beatLimit] of the other armed types of its domain.
  bool get holds => !gated || beaten.length <= others * beatLimit;
}

/// Check (b): for every type of [rows], the types of its own domain that it beats (engagements only, [beatMargin]). A land unit
/// does not fight a ship in the field and a ship does not fight an aircraft that it cannot hit, so the types of another domain are
/// neither beaten nor counted.
///
/// [added] names the types that the stage adds: only those are gated (everyone, when it is null).
List<BeatCount> beatCounts(List<UnitRow> rows, Fight fight, {Set<UnitType>? added}) => [
      for (final a in rows)
        BeatCount(
            a,
            [
              for (final b in rows)
                if (a != b && a.domain == b.domain && isEngagement(a, b) && !isHardCounterOf(a, b) && fight(a, b).margin >= beatMargin) b,
            ],
            rows.where((b) => b != a && b.domain == a.domain).length,
            gated: added == null || added.contains(a.type),
            exempt: [
              for (final b in rows)
                if (a != b && a.domain == b.domain && isEngagement(a, b) && isHardCounterOf(a, b) && fight(a, b).margin >= beatMargin) b,
            ]),
    ];

/// The pairs in which only the first can hit the second (no engagement): listed so that nobody takes them for a win.
List<(UnitRow, UnitRow)> oneSided(List<UnitRow> rows) => [
      for (final a in rows)
        for (final b in rows)
          if (a != b && canHit(a, b) && !canHit(b, a)) (a, b),
    ];

/// The result of the checks over one pass.
class PassChecks {
  final String name;
  final List<RelationCheck> relations;
  final List<BeatCount> beats;

  const PassChecks(this.name, this.relations, this.beats);

  bool get holdsA => relations.every((r) => r.holds);
  bool get holdsB => beats.every((b) => b.holds);
  bool get holds => holdsA && holdsB;
}

PassChecks passChecks(String name, List<UnitRow> rows, Fight fight, {Set<UnitType>? added}) =>
    PassChecks(name, relationChecks(rows, fight), beatCounts(rows, fight, added: added));
