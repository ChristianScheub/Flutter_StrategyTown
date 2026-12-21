import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  group('CounterTable in stage 0 (no entries)', () {
    test('matchup equals the factor of today, strongAgainst[domain] ?? 1.0, for every pair of the 31 unit types', () {
      var pairs = 0;
      for (final a in UnitType.values) {
        for (final d in UnitType.values) {
          final attacker = UnitSpecs.of(a), defender = UnitSpecs.of(d);
          expect(CounterTable.matchup(attacker, defender), attacker.strongAgainst[defender.domain] ?? 1.0,
              reason: '${a.name} against ${d.name}');
          pairs++;
        }
      }
      expect(pairs, 31 * 31);
    });

    test('every role factor is 1.0', () {
      for (final a in CombatRole.values) {
        for (final d in CombatRole.values) {
          expect(CounterTable.factor(a, d), 1.0, reason: '${a.name} against ${d.name}');
        }
        expect(CounterTable.strongAgainstOf(a), isEmpty, reason: a.name);
        expect(CounterTable.counteredBy(a), isEmpty, reason: a.name);
      }
    });

    test('the largest domain factor of today (2.5) is not cut by the cap', () {
      final largest = UnitType.values
          .expand((t) => UnitSpecs.of(t).strongAgainst.values)
          .reduce((a, b) => a > b ? a : b);
      expect(largest, CounterTable.maxMatchup);
      expect(CounterTable.matchup(UnitSpecs.of(UnitType.flakCruiser), UnitSpecs.of(UnitType.fighter)), 2.5);
      expect(CounterTable.matchup(UnitSpecs.of(UnitType.patrolBomber), UnitSpecs.of(UnitType.warship)), 2.5);
    });

    test('the product is capped at maxMatchup', () {
      const strong = UnitSpec(
          name: 'strong', emoji: 'x', color: 0, foodCost: 0, strongAgainst: {UnitDomain.air: 3.0});
      expect(CounterTable.maxMatchup, 2.5);
      expect(CounterTable.matchup(strong, UnitSpecs.of(UnitType.fighter)), 2.5);
      expect(CounterTable.matchup(strong, UnitSpecs.of(UnitType.tank)), 1.0, reason: 'another domain, no factor');
    });
  });
}
