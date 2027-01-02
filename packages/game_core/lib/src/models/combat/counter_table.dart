import 'dart:math' as math;

import '../units/unit_spec.dart';
import 'combat_role.dart';

/// Damage factors between combat roles (attacker row, defender column): the one table that combat, the
/// attack preview and the computer players read through [matchup].
///
/// **The values are those of 6.3 of the arsenal concept** (`docs/concept/arsenal/ConceptArsenal.md`, "Counter table"; stage 1).
/// Where a role pair has no entry the factor is 1.0 and [matchup] is the domain factor of today
/// (`strongAgainst[domain] ?? 1.0`). The entries between two roles that existed before the concept are marked with a dagger
/// in the table of 6.3 and change fights that happen now (6.2.1 rule 9, Q-16). The `gas` row and the two entries against `gas`
/// (cavalry x1.4, armour x1.3) arrive with the role's units in stage 11.
class CounterTable {
  CounterTable._();

  /// The product of the domain factor and the role factor never exceeds this (a double counter such as a
  /// fighter against a bomber must not reach x3 or more). Today's largest domain factor is 2.5.
  static const double maxMatchup = 2.5;

  /// The entries that differ from 1.0: attacker role, defender role, factor of one strike (a proposal of 6.3: the tools
  /// of section 17 decide the final values). Named by role, so the declaration order of [CombatRole] carries no meaning;
  /// in the order of the table of 6.3 (attacker row by row). `infiltrator`, `missile` and `none` have no row.
  static const List<(CombatRole, CombatRole, double)> _entries = [
    // footman
    (CombatRole.gas, CombatRole.footman, 1.5),
    (CombatRole.gas, CombatRole.ranged, 1.4),
    (CombatRole.gas, CombatRole.pikeman, 1.4),
    (CombatRole.gas, CombatRole.cavalry, 1.3),
    (CombatRole.gas, CombatRole.machineGun, 1.4),
    (CombatRole.gas, CombatRole.armour, 0.3),
    (CombatRole.armour, CombatRole.gas, 1.3),
    (CombatRole.cavalry, CombatRole.gas, 1.4),
    (CombatRole.footman, CombatRole.siege, 1.3),
    (CombatRole.footman, CombatRole.antiArmour, 1.3),
    (CombatRole.footman, CombatRole.armour, 0.8),
    (CombatRole.footman, CombatRole.machineGun, 0.7),
    (CombatRole.footman, CombatRole.ranged, 1.6),
    // pikeman: holds off cavalry, and cuts down shooters it has reached
    (CombatRole.pikeman, CombatRole.ranged, 2.0),
    (CombatRole.pikeman, CombatRole.cavalry, 1.6),
    (CombatRole.pikeman, CombatRole.armour, 0.7),
    (CombatRole.pikeman, CombatRole.machineGun, 0.8),
    // ranged
    (CombatRole.ranged, CombatRole.pikeman, 1.3),
    (CombatRole.ranged, CombatRole.footman, 1.2),
    (CombatRole.ranged, CombatRole.cavalry, 0.9),
    (CombatRole.ranged, CombatRole.armour, 0.6),
    // cavalry
    (CombatRole.cavalry, CombatRole.ranged, 1.4),
    (CombatRole.cavalry, CombatRole.siege, 1.5),
    (CombatRole.cavalry, CombatRole.footman, 1.1),
    (CombatRole.cavalry, CombatRole.pikeman, 0.6),
    (CombatRole.cavalry, CombatRole.machineGun, 0.5),
    // siege
    (CombatRole.siege, CombatRole.pikeman, 1.2),
    (CombatRole.siege, CombatRole.machineGun, 1.3),
    (CombatRole.siege, CombatRole.armour, 0.6),
    (CombatRole.siege, CombatRole.cavalry, 0.7),
    // machineGun: shreds infantry, useless against armour (x1.2 against the pikeman, not the 1.3 of the first draft of 6.3: with
    // 1.3 the machine-gun team has a matchup of 1.3 against 12 of the 22 other armed types of stage 1, one over the half that
    // rule 7 of 6.2.1 allows, decision D-42)
    (CombatRole.machineGun, CombatRole.footman, 1.4),
    (CombatRole.machineGun, CombatRole.ranged, 1.3),
    (CombatRole.machineGun, CombatRole.cavalry, 1.4),
    (CombatRole.machineGun, CombatRole.pikeman, 1.2),
    (CombatRole.machineGun, CombatRole.antiArmour, 1.3),
    (CombatRole.machineGun, CombatRole.armour, 0.5),
    // armour
    (CombatRole.armour, CombatRole.machineGun, 1.3),
    (CombatRole.armour, CombatRole.footman, 1.3),
    (CombatRole.armour, CombatRole.ranged, 1.3),
    (CombatRole.armour, CombatRole.siege, 1.2),
    (CombatRole.armour, CombatRole.antiArmour, 0.7),
    // antiArmour
    (CombatRole.antiArmour, CombatRole.armour, 1.8),
    (CombatRole.antiArmour, CombatRole.footman, 0.8),
    (CombatRole.antiArmour, CombatRole.machineGun, 0.8),
    // helicopter
    (CombatRole.helicopter, CombatRole.armour, 1.6),
    (CombatRole.helicopter, CombatRole.footman, 1.2),
    (CombatRole.helicopter, CombatRole.machineGun, 1.2),
    (CombatRole.helicopter, CombatRole.fighter, 0.7),
    // fighter
    (CombatRole.fighter, CombatRole.bomber, 1.5),
    (CombatRole.fighter, CombatRole.helicopter, 1.4),
    (CombatRole.fighter, CombatRole.drone, 1.3),
    // bomber: the domain factor against ships stays
    (CombatRole.bomber, CombatRole.fighter, 0.7),
    // drone
    (CombatRole.drone, CombatRole.footman, 1.3),
    (CombatRole.drone, CombatRole.ranged, 1.2),
    (CombatRole.drone, CombatRole.armour, 0.7),
    (CombatRole.drone, CombatRole.fighter, 0.8),
    // warship
    (CombatRole.warship, CombatRole.escort, 1.1),
    (CombatRole.warship, CombatRole.submarine, 0.5),
    // escort: the submarine hunter
    (CombatRole.escort, CombatRole.submarine, 1.8),
    (CombatRole.escort, CombatRole.warship, 0.9),
    // submarine
    (CombatRole.submarine, CombatRole.warship, 1.6),
    (CombatRole.submarine, CombatRole.escort, 0.7),
  ];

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
