import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('every type that has a unit is there, with exactly its units', () {
    for (final role in CombatRole.values) {
      final units = [for (final t in UnitCatalog.units) if (UnitSpecs.of(t).role == role) t];
      if (role == CombatRole.none || units.isEmpty) {
        expect(CounterCodex.of(role), isNull, reason: role.name);
      } else {
        expect(CounterCodex.of(role)!.units, units, reason: role.name);
      }
    }
  });

  test('land comes first, then sea, then air', () {
    final order = [for (final t in CounterCodex.types) t.domain.index];
    expect(order, [...order]..sort());
  });

  test('what the article states for two units is what the fight does', () {
    for (final a in CounterCodex.types) {
      for (final d in CounterCodex.types) {
        final stated = CounterCodex.line(a.role, d.role)?.factor ?? 1.0;
        for (final au in a.units) {
          for (final du in d.units) {
            final from = UnitSpecs.of(au), to = UnitSpecs.of(du);
            if (!CounterCodex.reaches(from, to)) continue;
            final real = CounterTable.matchup(from, to);
            if (real == stated) continue;
            // Only a factor of the unit's own may differ, and the tile names it.
            final own = a.extras.singleWhere((x) => x.units.contains(au) && x.against == to.domain);
            expect(real, closeTo((own.factor * stated).clamp(0, CounterTable.maxMatchup), 1e-9),
                reason: '${au.name} on ${du.name}');
          }
        }
      }
    }
  });

  test('every entry of the table stands at both of its types', () {
    for (final a in CombatRole.values) {
      for (final d in CombatRole.values) {
        final table = CounterTable.factor(a, d);
        if (table == 1) continue;
        final from = CounterCodex.of(a), to = CounterCodex.of(d);
        expect([from, to], everyElement(isNotNull), reason: '${a.name} ${d.name}');
        // An entry that never counts (aircraft the type cannot shoot at) is left out.
        if (!from!.units.any((x) => to!.units.any((y) => CounterCodex.reaches(UnitSpecs.of(x), UnitSpecs.of(y))))) {
          expect(CounterCodex.line(a, d), isNull, reason: '${a.name} ${d.name}');
          continue;
        }
        expect((table > 1 ? from.harder : from.softer).map((l) => l.role), contains(d), reason: a.name);
        if (table > 1) expect(to!.hitHarderBy.map((l) => l.role), contains(a), reason: d.name);
      }
    }
  });

  test('who hits harder includes the units that do so by their own factor', () {
    final bomber = CounterCodex.of(CombatRole.bomber)!;
    expect(bomber.hitHarderBy.where((l) => l.role == CombatRole.fighter).single.factor, CounterTable.maxMatchup);
    expect(bomber.hitHarderByUnits.expand((g) => g.units), containsAll([UnitType.mobileFlak, UnitType.samLauncher]));
  });

  test('the unit page and the panel say what the fight does', () {
    final sam = UnitCounterInfo.of(UnitSpecs.of(UnitType.samLauncher))!;
    expect(sam.strongAgainst.map((e) => e.role), isNot(contains(CombatRole.footman)));
    expect(sam.weakAgainst.map((e) => e.role), contains(CombatRole.footman));
    // A helicopter cannot shoot at fighters: no factor for it.
    final helicopter = UnitCounterInfo.of(UnitSpecs.of(UnitType.attackHelicopter))!;
    expect(helicopter.weakAgainst.map((e) => e.role), isNot(contains(CombatRole.fighter)));
  });

  test('the worked example is what combat really does', () {
    for (final strike in CounterCodex.example) {
      final a = UnitFactory.createUnit(strike.attacker, const Position(x: 0, y: 0), ownerID: 'player');
      final d = UnitFactory.createUnit(strike.defender, const Position(x: 1, y: 0), ownerID: 'ai_player');
      final state = GameState.empty().withEveryoneAtWar().copyWith(units: [a, d]);
      final after = CombatSystem.performAttack(state, a, d);
      final hurt = after.units.singleWhere((u) => u.id == d.id);
      expect(d.currentHealth - hurt.currentHealth, strike.damage);
      expect(strike.health, d.currentHealth);
      expect(strike.factor, CounterTable.matchup(a.spec, d.spec));
      expect((strike.raw * strike.factor).round(), strike.damage);
    }
    expect(CounterCodex.example.map((s) => (s.attacker, s.defender)),
        [(UnitType.pikeman, UnitType.archer), (UnitType.archer, UnitType.pikeman)]);
  });

  test('melee wins against shooters, but not against the machine gun', () {
    expect([for (final e in CounterCodex.meleeAgainstShooters) e.role],
        [CombatRole.pikeman, CombatRole.footman, CombatRole.cavalry]);
    expect([for (final t in CounterCodex.shootingDownFoot) t.role], [CombatRole.machineGun]);
    expect(CounterCodex.meleeSofterAgainst(CombatRole.machineGun),
        [CombatRole.footman, CombatRole.pikeman, CombatRole.cavalry]);
  });

  test('a factor against aircraft that cannot be shot at is not shown', () {
    expect(CounterCodex.line(CombatRole.helicopter, CombatRole.fighter), isNull);
    expect(CounterCodex.line(CombatRole.fighter, CombatRole.bomber), isNotNull);
  });

  test('the intro\'s two examples are a bonus and a penalty', () {
    final numbers = RuleCodex.numbers(RuleArticle.counterTypes);
    expect(numbers['more'] as double, greaterThan(1));
    expect(numbers['less'] as double, lessThan(1));
  });

  test('armed units without a type are named', () {
    expect(CounterCodex.untyped, contains(UnitType.commander));
    expect(CounterCodex.untyped, isNot(contains(UnitType.settler)));
  });
}
