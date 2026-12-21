import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The attack preview (`AttackBreakdown`, which re-implements the damage formula to list its lines) and the
/// damage of the attack (`CombatSystem.attackDamage`) are two implementations (arsenal concept, 6.2.1 rule 5, C-10).
/// This test asserts that they agree for every pair of unit types, in four situations; the stealth strike, the
/// splash and the interception factor add their cases in the stages that bring them.

Position pos(int x, int y) => Position(x: x, y: y);

Set<String> techsUpToEra(int era) => {
      for (final t in TechTree.standard.technologies)
        if (t.era <= era) t.id,
    };

/// Every unit type that can be created and can strike (it has a combat capability).
Unit? make(UnitType type, Position at, String owner, {int xp = 0}) {
  if (type == UnitType.virtualTower) return null;
  final u = UnitFactory.createUnit(type, at, ownerID: owner);
  final cap = u.combatCapability;
  return cap == null || xp == 0 ? u : u.copyWith(combatCapability: cap.copyWith(xp: xp));
}

/// A game of two players at war: 'a' has [aTechs], 'b' has [bTechs]; [extra] buildings stand on the map.
GameState world({Set<String> aTechs = const {}, Set<String> bTechs = const {}, List<Building> extra = const []}) =>
    GameState.empty().withEveryoneAtWar().copyWith(
          playerManager: PlayerManager.withDefaultPlayersAndAI(),
          buildings: [
            Building.create(BuildingType.cityCenter, pos(40, 40), ownerID: 'a'),
            Building.create(BuildingType.cityCenter, pos(-40, -40), ownerID: 'b'),
            ...extra,
          ],
          research: {
            'a': PlayerResearch(completed: aTechs),
            'b': PlayerResearch(completed: bTechs),
          },
        );

void main() {
  final situations = <String, ({GameState Function() state, int attackerXp, int defenderXp})>{
    'bare': (state: () => world(), attackerXp: 0, defenderXp: 0),
    'research on both sides': (state: () => world(aTechs: techsUpToEra(3), bTechs: techsUpToEra(2)), attackerXp: 0, defenderXp: 0),
    'veteran and elite ranks': (state: () => world(aTechs: techsUpToEra(2)), attackerXp: 16, defenderXp: 40),
    'a garrisoned defender (a barracks of level 3 under it) and an era gap': (
      state: () => world(
            aTechs: techsUpToEra(4),
            bTechs: techsUpToEra(1),
            extra: [Barracks(id: 'garrison', position: pos(10, 10), level: 3, ownerID: 'b')],
          ),
      attackerXp: 0,
      defenderXp: 0,
    ),
  };

  group('the preview equals the damage', () {
    for (final entry in situations.entries) {
      test('for every pair of unit types: ${entry.key}', () {
        var pairs = 0;
        for (final a in UnitType.values) {
          for (final d in UnitType.values) {
            final attackerAt = pos(10, 10), defenderAt = entry.key.startsWith('a garrisoned') ? pos(10, 10) : pos(11, 10);
            final attacker = make(a, pos(10, 11), 'a', xp: entry.value.attackerXp);
            final defender = make(d, defenderAt, 'b', xp: entry.value.defenderXp);
            if (attacker == null || defender == null || attacker.combatCapability == null) continue;
            final state = entry.value.state().copyWith(units: [attacker, defender]);
            final damage = CombatSystem.attackDamage(state, attacker, defender);
            final preview = CombatSystem.breakdown(state, attacker, defender);
            expect(preview.damage, damage, reason: '${a.name} against ${d.name}');
            expect(damage, greaterThanOrEqualTo(1), reason: '${a.name} against ${d.name}');
            pairs++;
          }
        }
        // 31 types, minus the virtual tower as the unit that is attacked and minus the types without a capability as attackers.
        expect(pairs, greaterThan(15 * 30));
      });
    }

    test('the kind line of the preview is the matchup, and the line is there only when it differs from 1', () {
      final state = world().copyWith(units: []);
      for (final a in UnitType.values) {
        for (final d in UnitType.values) {
          final attacker = make(a, pos(10, 11), 'a'), defender = make(d, pos(11, 10), 'b');
          if (attacker == null || defender == null || attacker.combatCapability == null) continue;
          final preview = CombatSystem.breakdown(state.copyWith(units: [attacker, defender]), attacker, defender);
          final matchup = CounterTable.matchup(attacker.spec, defender.spec);
          final kind = preview.lines.where((l) => l.key == 'kind').toList();
          if (matchup == 1.0) {
            expect(kind, isEmpty, reason: '${a.name} against ${d.name}');
          } else {
            expect(kind, hasLength(1), reason: '${a.name} against ${d.name}');
            expect(kind.single.factor, matchup, reason: '${a.name} against ${d.name}');
          }
        }
      }
    });
  });
}
