import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'rocket_launcher_test.dart' show world, unit, pos, healthOf;

void main() {
  setUp(() => GameRng.seed(1));
  for (final deep in [false, true]) {
    test('gas affects only enemies and records one incident per barrage, deep=$deep', () {
      final gun = unit(UnitType.gasArtillery, 0, 0, 'a');
      final second = unit(UnitType.gasArtillery, 1, 1, 'a');
      final target = unit(UnitType.soldierTroop, 2, 0, 'b');
      final enemy = unit(UnitType.soldierTroop, 3, 0, 'b');
      final spared = [
        unit(UnitType.soldierTroop, 1, 0, 'a'),
        unit(UnitType.soldierTroop, 2, 1, 'c'),
        unit(UnitType.soldierTroop, 2, -1, 'd'),
      ];
      final s = world(units: [gun, second, target, enemy, ...spared]).copyWith(diplomacyDeep: deep);
      final first = CombatRules.attack(s, 'a', gun.id, target.position);
      expect(first.ok, isTrue);
      for (final u in [target, enemy]) {
        expect(healthOf(first.state, u), lessThan(u.currentHealth));
      }
      for (final u in spared) {
        expect(healthOf(first.state, u), u.currentHealth);
      }
      final again = CombatRules.attack(first.state, 'a', second.id, target.position);
      expect(again.ok, isTrue);
      final after = again.state;
      expect(after.diplomacy.incidents, hasLength(deep ? 1 : 0));
      if (deep) {
        final before = after.copyWith(diplomacy: s.diplomacy);
        for (final id in ['b', 'c', 'd']) {
          final delta = DiplomacyOpinion.of(after, id, 'a').raw - DiplomacyOpinion.of(before, id, 'a').raw;
          expect(delta, closeTo(id == 'c' ? 0 : -10, 0.001), reason: id);
        }
        final later = DiplomacyRules.recordChemicalAttack(after.copyWith(turn: after.turn + 1), 'a', 'b');
        expect(later.diplomacy.incidents, hasLength(2));
      }
    });
  }

  test('gas cannot target a building', () {
    final gun = unit(UnitType.gasArtillery, 0, 0, 'a');
    final at = pos(2, 0);
    final s = world(units: [gun], buildings: [Building.create(BuildingType.cityCenter, at, ownerID: 'b')]);
    expect(CombatRules.canAttack(s, gun, at), isFalse);
    expect(CombatRules.buildingAttackPreview(s, gun, at), isNull);
    expect(CombatRules.attack(s, 'a', gun.id, at).ok, isFalse);
  });
}
