import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../tool/counter_matrix_passes.dart';
import '../tool/counter_matrix_rows.dart';

/// The tank destroyer (arsenal concept, D-33, stage 1; checklist 1): 24/8/150, range 2, 4 actions, the mobile anti-armour specialist
/// beside the slow anti-tank gun. It beats a cost-equal tank engagement and loses to infantry by the counter table.
UnitRow row(UnitType t) => unitRows(only: {t.name}).single;

void main() {
  group('the tank destroyer', () {
    test('has the numbers of 6.3: 24 / 8 / 150, range 2, 4 actions, role anti-armour, in the armour line', () {
      final u = UnitFactory.createUnit(UnitType.tankDestroyer, const Position(x: 0, y: 0), ownerID: 'a');
      final cap = u.combatCapability!;
      expect((cap.attackValue, cap.defenseValue, cap.maxHealth, cap.attackRange, u.maxActions), (24, 8, 150, 2, 4));
      expect(UnitSpecs.of(UnitType.tankDestroyer).role, CombatRole.antiArmour);
      expect(MasteryRules.lineOf(UnitType.tankDestroyer), MasteryLine.armour);
    });

    test('beats a cost-equal tank engagement, in both starting orders (the engagement and the reach pass)', () {
      final td = row(UnitType.tankDestroyer), tank = row(UnitType.tank);
      final engagement = engagementFight(td, stackSize(td, defaultBudget), tank, stackSize(tank, defaultBudget), aFirst: false);
      expect(engagement.forceA, greaterThan(engagement.forceB), reason: 'even when the tank strikes first');
      expect(engagement.forceA, greaterThanOrEqualTo(forceToWin));
      for (final stride in [1, 2]) {
        final r = reach(td, tank, stride: stride);
        expect(r.forceA, greaterThanOrEqualTo(forceToWin), reason: 'reach, stride $stride');
        expect(r.forceB, lessThan(r.forceA), reason: 'reach, stride $stride');
      }
    });

    test('loses to infantry by the counter table: the footman role is x1.3 against it, it is x0.8 against the footman', () {
      expect(CounterTable.factor(CombatRole.footman, CombatRole.antiArmour), 1.3);
      expect(CounterTable.factor(CombatRole.antiArmour, CombatRole.footman), 0.8);
      final td = row(UnitType.tankDestroyer);
      for (final infantry in [UnitType.soldierTroop, UnitType.mercenary]) {
        final r = engagement(td, row(infantry));
        expect(r.margin, lessThan(0), reason: 'a cost-equal stack of ${infantry.name} beats it');
      }
    });

    test('the x1.8 is the table\'s: a tank takes round(24 x 0.6) x 1.8 from it, an armour-only domain factor does not exist', () {
      final td = row(UnitType.tankDestroyer), tank = row(UnitType.tank);
      expect(strikeDamage(td, tank), (((24 * (1 - 12 * 0.05)).round()) * 1.8).round());
      expect(strikeDamage(td, tank, (a, d) => 1.0), (24 * (1 - 12 * 0.05)).round());
    });
  });
}
