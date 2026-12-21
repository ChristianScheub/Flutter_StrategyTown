import 'dart:math' as math;

import '../units/unit_spec.dart';
import 'combat_role.dart';

/// Damage factors between combat roles (attacker row, defender column): the one table that combat, the
/// attack preview and the computer players read through [matchup].
///
/// **Stage 0: the table has no entries.** Every [factor] is 1.0, so [matchup] equals the domain factor
/// of today (`strongAgainst[domain] ?? 1.0`) and no game changes; the values arrive in stage 1.
class CounterTable {
  CounterTable._();

  /// The product of the domain factor and the role factor never exceeds this (a double counter such as a
  /// fighter against a bomber must not reach x3 or more). Today's largest domain factor is 2.5.
  static const double maxMatchup = 2.5;

  /// The entries that differ from 1.0: attacker role, defender role, factor of one strike. Named by role,
  /// so the declaration order of [CombatRole] carries no meaning. Empty in stage 0.
  static const List<(CombatRole, CombatRole, double)> _entries = [];

  /// A flat list indexed by `attacker.index * roles + defender.index`, built once from [_entries].
  static final List<double> _matrix = _build();

  static List<double> _build() {
    final roles = CombatRole.values.length;
    final matrix = List<double>.filled(roles * roles, 1.0);
    for (final (attacker, defender, factor) in _entries) {
      matrix[attacker.index * roles + defender.index] = factor;
    }
    return List<double>.unmodifiable(matrix);
  }

  /// The factor of one strike of a unit of role [attacker] against a unit of role [defender] (1.0 where the
  /// table has no entry).
  static double factor(CombatRole attacker, CombatRole defender) =>
      _matrix[attacker.index * CombatRole.values.length + defender.index];

  /// What replaces `attacker.strongAgainst[defender.domain] ?? 1.0` in the damage rule, the attack preview and
  /// the two estimates of the computer players: the domain factor times the role factor, at most [maxMatchup].
  static double matchup(UnitSpec attacker, UnitSpec defender) {
    final domain = attacker.strongAgainst[defender.domain] ?? 1.0;
    return math.min(maxMatchup, domain * factor(attacker.role, defender.role));
  }

  /// The roles that [role] strikes harder than normal (a factor above 1), in the order of [CombatRole].
  static List<CombatRole> strongAgainstOf(CombatRole role) =>
      [for (final other in CombatRole.values) if (factor(role, other) > 1.0) other];

  /// The roles that strike [role] harder than normal (a factor above 1), in the order of [CombatRole].
  static List<CombatRole> counteredBy(CombatRole role) =>
      [for (final other in CombatRole.values) if (factor(other, role) > 1.0) other];
}
