import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The counter table of the arsenal concept (6.3, "Counter table"; stage 1, PR 1.1). Expectations are written by role name, never
/// by index (6.2.1 rule 2).

/// The table of 6.3, entry by entry (attacker role, defender role, factor), without the `gas` row of stage 11.
const expected = <(CombatRole, CombatRole, double)>[
  (CombatRole.footman, CombatRole.siege, 1.3),
  (CombatRole.footman, CombatRole.antiArmour, 1.3),
  (CombatRole.footman, CombatRole.armour, 0.8),
  (CombatRole.footman, CombatRole.machineGun, 0.7),
  (CombatRole.pikeman, CombatRole.cavalry, 1.6),
  (CombatRole.pikeman, CombatRole.armour, 0.7),
  (CombatRole.pikeman, CombatRole.machineGun, 0.8),
  (CombatRole.ranged, CombatRole.pikeman, 1.3),
  (CombatRole.ranged, CombatRole.footman, 1.2),
  (CombatRole.ranged, CombatRole.cavalry, 0.9),
  (CombatRole.ranged, CombatRole.armour, 0.6),
  (CombatRole.cavalry, CombatRole.ranged, 1.4),
  (CombatRole.cavalry, CombatRole.siege, 1.5),
  (CombatRole.cavalry, CombatRole.footman, 1.1),
  (CombatRole.cavalry, CombatRole.pikeman, 0.6),
  (CombatRole.cavalry, CombatRole.machineGun, 0.5),
  (CombatRole.siege, CombatRole.pikeman, 1.2),
  (CombatRole.siege, CombatRole.machineGun, 1.3),
  (CombatRole.siege, CombatRole.armour, 0.6),
  (CombatRole.siege, CombatRole.cavalry, 0.7),
  (CombatRole.machineGun, CombatRole.footman, 1.4),
  (CombatRole.machineGun, CombatRole.ranged, 1.3),
  (CombatRole.machineGun, CombatRole.cavalry, 1.4),
  (CombatRole.machineGun, CombatRole.pikeman, 1.3),
  (CombatRole.machineGun, CombatRole.antiArmour, 1.3),
  (CombatRole.machineGun, CombatRole.armour, 0.5),
  (CombatRole.armour, CombatRole.machineGun, 1.3),
  (CombatRole.armour, CombatRole.footman, 1.3),
  (CombatRole.armour, CombatRole.ranged, 1.3),
  (CombatRole.armour, CombatRole.siege, 1.2),
  (CombatRole.armour, CombatRole.antiArmour, 0.7),
  (CombatRole.antiArmour, CombatRole.armour, 1.8),
  (CombatRole.antiArmour, CombatRole.footman, 0.8),
  (CombatRole.antiArmour, CombatRole.machineGun, 0.8),
  (CombatRole.helicopter, CombatRole.armour, 1.6),
  (CombatRole.helicopter, CombatRole.footman, 1.2),
  (CombatRole.helicopter, CombatRole.machineGun, 1.2),
  (CombatRole.helicopter, CombatRole.fighter, 0.7),
  (CombatRole.fighter, CombatRole.bomber, 1.5),
  (CombatRole.fighter, CombatRole.helicopter, 1.4),
  (CombatRole.fighter, CombatRole.drone, 1.3),
  (CombatRole.bomber, CombatRole.fighter, 0.7),
  (CombatRole.drone, CombatRole.footman, 1.3),
  (CombatRole.drone, CombatRole.ranged, 1.2),
  (CombatRole.drone, CombatRole.armour, 0.7),
  (CombatRole.drone, CombatRole.fighter, 0.8),
  (CombatRole.warship, CombatRole.escort, 1.1),
  (CombatRole.warship, CombatRole.submarine, 0.5),
  (CombatRole.escort, CombatRole.submarine, 1.8),
  (CombatRole.escort, CombatRole.warship, 0.9),
  (CombatRole.submarine, CombatRole.warship, 1.6),
  (CombatRole.submarine, CombatRole.escort, 0.7),
];

/// The entries between two roles that have a unit type today (a dagger in 6.3): they change fights that happen now (Q-16).
const daggers = <(CombatRole, CombatRole)>{
  (CombatRole.footman, CombatRole.siege),
  (CombatRole.footman, CombatRole.armour),
  (CombatRole.ranged, CombatRole.footman),
  (CombatRole.ranged, CombatRole.cavalry),
  (CombatRole.ranged, CombatRole.armour),
  (CombatRole.cavalry, CombatRole.ranged),
  (CombatRole.cavalry, CombatRole.siege),
  (CombatRole.cavalry, CombatRole.footman),
  (CombatRole.siege, CombatRole.armour),
  (CombatRole.siege, CombatRole.cavalry),
  (CombatRole.armour, CombatRole.footman),
  (CombatRole.armour, CombatRole.ranged),
  (CombatRole.armour, CombatRole.siege),
  (CombatRole.fighter, CombatRole.bomber),
  (CombatRole.bomber, CombatRole.fighter),
};

Unit make(UnitType type) => UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: 'a');

/// Armed, as 6.2.1 rule 7 defines it (the created unit has an attack above 0, except the commander and the virtual tower).
bool armed(UnitType type) =>
    type != UnitType.commander && type != UnitType.virtualTower && (make(type).combatCapability?.attackValue ?? 0) > 0;

double legacy(UnitType a, UnitType d) => UnitSpecs.of(a).strongAgainst[UnitSpecs.of(d).domain] ?? 1.0;

void main() {
  group('CounterTable (stage 1)', () {
    test('holds the entries of the table of 6.3, by role name, and no other', () {
      for (final (a, d, factor) in expected) {
        expect(CounterTable.factor(a, d), factor, reason: '${a.name} against ${d.name}');
      }
      var others = 0;
      final listed = {for (final (a, d, _) in expected) (a, d)};
      for (final a in CombatRole.values) {
        for (final d in CombatRole.values) {
          if (!listed.contains((a, d))) {
            expect(CounterTable.factor(a, d), 1.0, reason: '${a.name} against ${d.name} has no entry');
            others++;
          }
        }
      }
      expect(expected, hasLength(52));
      expect(listed, hasLength(expected.length), reason: 'no pair is listed twice');
      expect(others + expected.length, 19 * 19);
    });

    test('the gas row waits for stage 11 and infiltrator, missile and none have no row', () {
      for (final r in CombatRole.values) {
        expect(CounterTable.factor(CombatRole.gas, r), 1.0, reason: 'gas against ${r.name}');
        expect(CounterTable.factor(r, CombatRole.gas), 1.0, reason: '${r.name} against gas');
      }
      for (final r in [CombatRole.infiltrator, CombatRole.missile, CombatRole.none]) {
        for (final other in CombatRole.values) {
          expect(CounterTable.factor(r, other), 1.0, reason: '${r.name} against ${other.name}');
          expect(CounterTable.factor(other, r), 1.0, reason: '${other.name} against ${r.name}');
        }
      }
    });

    test('every factor is positive and within the cap, and no role has an entry against itself', () {
      for (final (a, d, f) in expected) {
        expect(f, greaterThan(0), reason: '${a.name} against ${d.name}');
        expect(f, lessThanOrEqualTo(CounterTable.maxMatchup), reason: '${a.name} against ${d.name}');
        expect(a, isNot(d));
      }
    });

    test('the derived lists are symmetric: B is countered by A exactly when A is strong against B', () {
      for (final a in CombatRole.values) {
        for (final b in CombatRole.values) {
          expect(CounterTable.strongAgainstOf(a).contains(b), CounterTable.factor(a, b) > 1.0, reason: '${a.name} strong against ${b.name}');
          expect(CounterTable.counteredBy(b).contains(a), CounterTable.strongAgainstOf(a).contains(b), reason: '${a.name} / ${b.name}');
        }
      }
      expect(CounterTable.counteredBy(CombatRole.cavalry), [CombatRole.pikeman, CombatRole.machineGun]);
      expect(CounterTable.strongAgainstOf(CombatRole.antiArmour), [CombatRole.armour]);
      expect(CounterTable.counteredBy(CombatRole.armour), [CombatRole.antiArmour, CombatRole.helicopter]);
    });

    test('every role of the first design that fights has a role that is strong against it', () {
      // The fighter is countered by flak, a domain factor of 2.0 to 2.5 (6.3), not by a role.
      const withoutCounter = {CombatRole.infiltrator, CombatRole.missile, CombatRole.none, CombatRole.gas, CombatRole.fighter};
      for (final r in CombatRole.values) {
        if (withoutCounter.contains(r)) continue;
        expect(CounterTable.counteredBy(r), isNotEmpty, reason: '${r.name} has a counter');
      }
    });
  });

  group('matchup', () {
    test('for every pair of unit types it is the domain factor times the role factor of the table, at most 2.5', () {
      var pairs = 0;
      for (final a in UnitType.values) {
        for (final d in UnitType.values) {
          final attacker = UnitSpecs.of(a), defender = UnitSpecs.of(d);
          final product = (attacker.strongAgainst[defender.domain] ?? 1.0) * CounterTable.factor(attacker.role, defender.role);
          expect(CounterTable.matchup(attacker, defender), product > 2.5 ? 2.5 : product, reason: '${a.name} against ${d.name}');
          pairs++;
        }
      }
      expect(pairs, UnitType.values.length * UnitType.values.length);
    });

    test('a pair of the 31 unit types of today gives today\'s factor unless the two roles are one of the 15 dagger entries', () {
      var changed = 0;
      for (final a in UnitType.values.take(31)) {
        for (final d in UnitType.values.take(31)) {
          final attacker = UnitSpecs.of(a), defender = UnitSpecs.of(d);
          if (daggers.contains((attacker.role, defender.role))) {
            expect(CounterTable.matchup(attacker, defender), isNot(legacy(a, d)), reason: '${a.name} against ${d.name} is a dagger');
            changed++;
          } else {
            expect(CounterTable.matchup(attacker, defender), legacy(a, d), reason: '${a.name} against ${d.name}');
          }
        }
      }
      expect(changed, greaterThan(0));
    });

    test('the daggers are exactly the entries between two roles that a unit type of today has', () {
      final today = {for (final t in UnitType.values.take(31)) UnitSpecs.of(t).role};
      final entries = {for (final (a, d, _) in expected) if (today.contains(a) && today.contains(d)) (a, d)};
      expect(daggers, entries);
      expect(daggers, hasLength(15));
    });

    test('the cap cuts a fighter against a bomber (x2.0 air, x1.5 role) to 2.5, and a domain factor alone stays as it is', () {
      expect(CounterTable.matchup(UnitSpecs.of(UnitType.fighter), UnitSpecs.of(UnitType.bomber)), 2.5);
      expect(CounterTable.matchup(UnitSpecs.of(UnitType.flakCruiser), UnitSpecs.of(UnitType.fighter)), 2.5);
      expect(CounterTable.matchup(UnitSpecs.of(UnitType.patrolBomber), UnitSpecs.of(UnitType.warship)), 2.5);
      expect(CounterTable.matchup(UnitSpecs.of(UnitType.bomber), UnitSpecs.of(UnitType.warship)), 1.5);
    });

    test('the product is capped at maxMatchup', () {
      const strong = UnitSpec(name: 'strong', emoji: 'x', color: 0, foodCost: 0, strongAgainst: {UnitDomain.air: 3.0});
      expect(CounterTable.maxMatchup, 2.5);
      expect(CounterTable.matchup(strong, UnitSpecs.of(UnitType.fighter)), 2.5);
      expect(CounterTable.matchup(strong, UnitSpecs.of(UnitType.tank)), 1.0, reason: 'another domain, no factor');
    });
  });

  group('no dominator (6.2.1 rule 7), over the unit types', () {
    final types = [for (final t in UnitType.values) if (armed(t)) t];

    /// Types whose counter arrives with a later pull request of stage 1 (the pikeman and the machine-gun team against the cavalry, the
    /// anti-tank gun, the tank destroyer and the attack helicopter against the tank): this set only shrinks and is empty when
    /// stage 1 is complete.
    const waitingForStage1 = <UnitType>{UnitType.knight, UnitType.rider, UnitType.dragoon, UnitType.tank};

    test('(b) no unit type has a matchup of at least 1.3 against more than half of the other armed unit types', () {
      for (final a in types) {
        final strongAgainst = [for (final d in types) if (d != a && CounterTable.matchup(UnitSpecs.of(a), UnitSpecs.of(d)) >= 1.3) d];
        expect(strongAgainst.length * 2, lessThanOrEqualTo(types.length - 1), reason: '${a.name}: ${strongAgainst.map((t) => t.name)}');
      }
    });

    test('(a) every armed type of a role that is not exempt has a counter: a unit type whose matchup against it is at least 1.3', () {
      const exemptRoles = {CombatRole.infiltrator, CombatRole.missile, CombatRole.none};
      final withoutCounter = <UnitType>{};
      for (final d in types) {
        if (exemptRoles.contains(UnitSpecs.of(d).role)) continue;
        if (!types.any((a) => a != d && CounterTable.matchup(UnitSpecs.of(a), UnitSpecs.of(d)) >= 1.3)) withoutCounter.add(d);
      }
      expect(withoutCounter, waitingForStage1, reason: 'a type without a counter');
    });
  });
}
