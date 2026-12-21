import 'dart:math' as math;

import 'package:game_core/game_core.dart';

import 'counter_matrix_rows.dart';
import 'counter_matrix_stealth.dart';

/// The two passes of `tool/counter_matrix.dart` (arsenal concept 6.3, "Cross-checks" and "The reach pass"; PR 1.0).
///
/// Both fight a **stack of equal cost** of one unit type against a stack of another, with **alternating strikes**: the side
/// to move strikes with every living unit of its stack, once (an attack uses up all the actions of the unit, there is no
/// counter-attack, 6.2.1 rule 3), then the other side does. Both starting orders are played and averaged. A strike is
/// what `CombatSystem.attackDamage` gives with no research, no veteran rank, no garrison and no event: the attack less 5 %
/// per point of defence, times the matchup of the counter table, rounded, at least 1; it goes through the stack like
/// `CombatSystem.stackHits` (the lowest health first, the share of the shot that a fallen unit does not use passes on).
///
///  * the **engagement pass** ignores range and movement: both stacks are in reach of each other from the first round;
///  * the **reach pass** puts the stacks on a line at the distance `max(reachOf(A), reachOf(B)) + 1` and lets them walk and
///    strike by their actions, at the stride 1 or 2 of a land unit (6.2.11).
///
/// Both know the **stealth strike** (PR 2.0, `counter_matrix_stealth.dart`): a stealth stack that is not exposed strikes with the factor
/// 1.25 and is exposed for two rounds after every strike, so a stack that strikes in every round has the factor with its first strike
/// only (a round is one move of both sides). The reach pass adds **concealment**: an un-exposed stealth stack is struck only by a stack
/// that detects it at the distance (`max(1, base range - signature)`, adjacency always), and a stack walks towards a target that it
/// cannot see up to the distance at which it would.

/// The damage factor of one strike of [attacker] on [defender]: what the tool reads from the counter table.
typedef Matchup = double Function(UnitSpec attacker, UnitSpec defender);

/// The product of the domain factor and the role factor of [CounterTable], at most `CounterTable.maxMatchup`.
double tableMatchup(UnitSpec attacker, UnitSpec defender) => CounterTable.matchup(attacker, defender);

/// The budget of a stack, in the unit of [UnitRow.cost] (the sum of the amounts of the price): a stack holds
/// `round(budget / cost)` units, at least one, so that the costs of two stacks differ by the rounding of the smaller one only.
const int defaultBudget = 6000;

/// The most rounds (a round is one move of both sides) a fight is played before it counts as a stand-off.
const int maxRounds = 100;

/// The share of its starting health that a stack must keep for "wins with at least 60 % of its force left" (6.3, proposal).
const double forceToWin = 0.6;

/// Whether a unit of [attacker] can hit a unit of [defender]: aircraft are hit only by units that shoot at the sky
/// (`CombatSystem.canHit`).
bool canHit(UnitRow attacker, UnitRow defender) =>
    defender.domain != UnitDomain.air || UnitSpecs.of(attacker.type).hitsAir;

/// What one strike of [attacker] does to one unit of [defender] (`CombatSystem.attackDamage` with no bonus of any kind). [factor]
/// is the stealth strike (1: none), applied after the matchup as `CombatSystem.attackDamage` multiplies it in.
int strikeDamage(UnitRow attacker, UnitRow defender, [Matchup matchup = tableMatchup, double factor = 1.0]) {
  final raw = math.max(1, (attacker.attack * (1 - defender.defense * 0.05)).round());
  final scaled = raw * matchup(UnitSpecs.of(attacker.type), UnitSpecs.of(defender.type));
  return math.max(1, (factor == 1.0 ? scaled : scaled * factor).round());
}

/// How many units a stack of [row] has for [budget] (at least one).
int stackSize(UnitRow row, int budget) => math.max(1, (budget / row.cost).round());

/// A stack of units of one type: the health of every living unit.
class Stack {
  final UnitRow row;
  final List<int> health;

  /// The number of units and the sum of their health at the start.
  final int units;
  final int startHealth;

  /// A stealth stack is exposed while the round is below this number (0: never struck; the round of a strike plus [exposeRounds]
  /// after it, 6.2.2 rule 6).
  int exposedRound = 0;

  Stack(this.row, int count)
      : health = List<int>.generate(count, (_) => row.health),
        units = count,
        startHealth = count * row.health;

  int get alive => health.length;

  /// The share of the starting health that is left: 0 when the stack is gone, 1 when it was not hurt.
  double get force => health.fold(0, (a, b) => a + b) / startHealth;

  /// Whether the stack is exposed in [round]: it is a stealth stack that struck in the round before or in this one.
  bool exposedIn(int round) => row.stealth != null && round < exposedRound;

  /// The factor of the next volley of the stack in [round]: the stealth strike while it is not exposed, 1 for every other stack.
  double volleyFactor(int round) => row.stealth != null && !exposedIn(round) ? stealthStrikeFactor : 1.0;

  /// A volley of the stack in [round] has struck: a stealth stack is exposed for [exposeRounds] rounds from now.
  void struck(int round) {
    if (row.stealth != null) exposedRound = round + exposeRounds;
  }
}

/// One strike of one unit of [attacker] on [defender], as `CombatSystem.stackHits` resolves it. Returns whether it hit. [factor]
/// is the stealth strike of the volley.
bool strike(UnitRow attacker, Stack defender, [Matchup matchup = tableMatchup, double factor = 1.0]) {
  if (defender.alive == 0 || !canHit(attacker, defender.row)) return false;
  final full = strikeDamage(attacker, defender.row, matchup, factor);
  final order = [for (var i = 0; i < defender.alive; i++) i]
    ..sort((a, b) {
      final byHealth = defender.health[a].compareTo(defender.health[b]);
      return byHealth != 0 ? byHealth : a.compareTo(b);
    });
  var left = 1.0; // the share of the shot not used up yet
  var first = true;
  for (final i in order) {
    var dealt = first ? full : (full * left).round();
    if (dealt < 1) break;
    first = false;
    final before = defender.health[i];
    if (dealt > before) dealt = before;
    defender.health[i] = before - dealt;
    if (dealt < before) break;
    left -= before / full;
    if (left <= 0) break;
  }
  defender.health.removeWhere((h) => h <= 0);
  return true;
}

/// The outcome of one fight or of the average of both starting orders.
class Outcome {
  /// The share of the starting health each side keeps (0 for a side that is gone).
  final double forceA, forceB;

  /// The rounds played (the average of the two orders for a pair).
  final double rounds;

  /// The volleys of a side that the other side had not answered with a volley of its own in its last move (reach pass).
  final double unansweredA, unansweredB;

  const Outcome(this.forceA, this.forceB, this.rounds, [this.unansweredA = 0, this.unansweredB = 0]);

  /// A side wins when it keeps more of its force than the other.
  double get margin => forceA - forceB;

  /// [Outcome] seen from the other side.
  Outcome get swapped => Outcome(forceB, forceA, rounds, unansweredB, unansweredA);

  static Outcome mean(Outcome x, Outcome y) => Outcome((x.forceA + y.forceA) / 2, (x.forceB + y.forceB) / 2,
      (x.rounds + y.rounds) / 2, (x.unansweredA + y.unansweredA) / 2, (x.unansweredB + y.unansweredB) / 2);
}

/// One engagement of [countA] units of [a] against [countB] units of [b], [aFirst] says who strikes first. Neither side
/// moves: both are in reach of each other from the start (and next to each other, so a stealth stack is no secret here: the
/// engagement pass sees the stealth strike, the reach pass sees concealment). [rounds] limits the fight (a round is one move of
/// each side).
Outcome engagementFight(UnitRow a, int countA, UnitRow b, int countB,
    {required bool aFirst, Matchup matchup = tableMatchup, int rounds = maxRounds}) {
  final sa = Stack(a, countA), sb = Stack(b, countB);
  var turnA = aFirst, idle = 0, played = 0;
  for (var step = 0; step < rounds * 2 && sa.alive > 0 && sb.alive > 0; step++) {
    final mover = turnA ? sa : sb, other = turnA ? sb : sa;
    final round = step ~/ 2, factor = mover.volleyFactor(round);
    var hit = false;
    for (var i = 0, n = mover.alive; i < n; i++) {
      if (!strike(mover.row, other, matchup, factor)) break;
      hit = true;
    }
    if (hit) mover.struck(round);
    idle = hit ? 0 : idle + 1;
    if (idle >= 2) break; // neither can hurt the other: a stand-off
    if (!turnA) played++;
    turnA = !turnA;
  }
  return Outcome(sa.force, sb.force, played.toDouble());
}

/// The engagement of two stacks of equal cost ([budget]), both starting orders averaged.
Outcome engagement(UnitRow a, UnitRow b, {int budget = defaultBudget, Matchup matchup = tableMatchup}) {
  final na = stackSize(a, budget), nb = stackSize(b, budget);
  return Outcome.mean(engagementFight(a, na, b, nb, aFirst: true, matchup: matchup),
      engagementFight(a, na, b, nb, aFirst: false, matchup: matchup));
}

// ---- the reach pass ---------------------------------------------------------------------------------------------------

/// The stride of [row] at the stride [stride] of the land units (6.2.11): a boat and an aircraft always have 1.
int strideOf(UnitRow row, int stride) => row.domain == UnitDomain.land ? stride : 1;

/// How far a unit strikes in one round: it walks `actions - 1` times its stride and strikes from its attack range
/// (6.2.11 rule 5).
int reachOf(UnitRow row, {int stride = 1}) => (row.actions - 1) * strideOf(row, stride) + row.range;

/// The distance at which the two stacks of the reach pass start: one more than the larger reach, so that nobody can
/// strike in its first move.
int startDistance(UnitRow a, UnitRow b, {int stride = 1}) =>
    math.max(reachOf(a, stride: stride), reachOf(b, stride: stride)) + 1;

/// The reach pass for [countA] units of [a] against [countB] units of [b] at [stride]: the stacks stand on a line at
/// [startDistance]; the side to move walks the tiles it needs (at most `actions - 1` times its stride) towards the other,
/// never closer than its attack range needs, and strikes when it is then within that range; otherwise it walks all its
/// actions. A side that struck does not move back. A unit that cannot hit the other (an aircraft without a gun in the sky)
/// only walks.
///
/// **Concealment** (PR 2.0, 6.2.2): while the other stack is a stealth stack that is not exposed, the side to move must be within
/// the distance at which its unit type detects it (`max(1, base range - signature)`, 1 without a detection range of the medium) as
/// well as within its attack range, so it walks to the nearer of the two; an exposed stealth stack is a target like any other.
/// [rounds] limits the fight (a round is one move of each side).
Outcome reachFight(UnitRow a, int countA, UnitRow b, int countB,
    {required bool aFirst, int stride = 1, Matchup matchup = tableMatchup, int rounds = maxRounds}) {
  final sa = Stack(a, countA), sb = Stack(b, countB);
  var distance = startDistance(a, b, stride: stride);
  var turnA = aFirst, lastVolleyA = false, lastVolleyB = false, played = 0;
  var unansweredA = 0, unansweredB = 0;
  // A stand-off from the start: neither side can hurt the other.
  if (!canHit(a, b) && !canHit(b, a)) return const Outcome(1, 1, 0);
  for (var step = 0; step < rounds * 2 && sa.alive > 0 && sb.alive > 0; step++) {
    final mover = turnA ? sa : sb, other = turnA ? sb : sa;
    final row = mover.row, round = step ~/ 2;
    final tiles = strideOf(row, stride);
    final free = (row.actions - 1) * tiles; // the tiles it may walk and still strike
    final concealed = other.row.stealth != null && !other.exposedIn(round);
    final strikeRange = concealed ? math.min(row.range, hunterRange(row, other.row)) : row.range;
    final need = math.max(0, distance - strikeRange);
    var volley = false;
    if (canHit(row, other.row) && need <= free) {
      distance -= need;
      final factor = mover.volleyFactor(round);
      for (var i = 0, n = mover.alive; i < n; i++) {
        if (!strike(row, other, matchup, factor)) break;
        volley = true;
      }
      if (volley) mover.struck(round);
    } else {
      distance = math.max(1, distance - row.actions * tiles);
    }
    if (volley && !(turnA ? lastVolleyB : lastVolleyA)) turnA ? unansweredA++ : unansweredB++;
    if (turnA) {
      lastVolleyA = volley;
    } else {
      lastVolleyB = volley;
      played++;
    }
    turnA = !turnA;
  }
  return Outcome(sa.force, sb.force, played.toDouble(), unansweredA.toDouble(), unansweredB.toDouble());
}

/// The reach pass of two stacks of equal cost, both starting orders averaged.
Outcome reach(UnitRow a, UnitRow b, {int budget = defaultBudget, int stride = 1, Matchup matchup = tableMatchup}) {
  final na = stackSize(a, budget), nb = stackSize(b, budget);
  return Outcome.mean(reachFight(a, na, b, nb, aFirst: true, stride: stride, matchup: matchup),
      reachFight(a, na, b, nb, aFirst: false, stride: stride, matchup: matchup));
}
