import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/tactics.dart';
import 'package:game_core/src/models/combat/combat_system.dart';
import 'package:game_core/src/models/units/capabilities/combat_capability.dart';
import 'package:game_core/src/rules/tower_balance.dart';
import 'package:test/test.dart';

DefensiveTower tower(int level, {Position? at}) {
  var b = Building.create(BuildingType.defensiveTower, at ?? Position(x: 0, y: 0), ownerID: 'player');
  while (b.level < level) {
    b = b.upgrade();
  }
  return b as DefensiveTower;
}

Unit soldier(int x, int y, {int? health}) {
  final u = UnitFactory.createUnit(UnitType.soldierTroop, Position(x: x, y: y), ownerID: 'ai');
  return health == null ? u : u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: health));
}

GameState field(DefensiveTower t, List<Unit> units) =>
    GameState.empty().withEveryoneAtWar().copyWith(buildings: [t], units: units);


void main() {
  setUp(() => GameRng.seed(1));

  group('one growth of the attack', () {
    test('attack(level) = 10 x 1.3^(level - 1), no second factor', () {
      for (final l in [1, 2, 5, 10, 20, 25, 30]) {
        expect(tower(l).attackValue, (10 * pow(1.3, l - 1)).round(), reason: 'level $l');
      }
      expect(tower(25).attackValue, inInclusiveRange(5000, 6000));
    });

    test('health grows by 1.2 per level and the shots by one per 7 levels', () {
      expect(tower(10).maxHealth, closeTo(tower(1).maxHealth * pow(1.2, 9), tower(1).maxHealth * 0.05));
      expect([for (final l in [1, 8, 15, 22]) tower(l).shots], [1, 2, 3, 4]);
    });

    test('a saved tower (rebuilt from its level) has the same attack as the one that was upgraded', () {
      final loaded = DefensiveTower.create(Position(x: 0, y: 0), ownerID: 'player').copyWith(level: 17);
      expect(loaded.attackValue, tower(17).attackValue);
    });
  });

  group('upgrade cost', () {
    test('first upgrade 0.147 x 1.4 x base, then x1.36 per level, proportions kept', () {
      final base = baseBuildingCosts[BuildingType.defensiveTower]!;
      for (final l in [1, 2, 5, 10, 20, 30]) {
        final cost = tower(l).getUpgradeCost();
        for (final e in base.entries) {
          expect(cost[e.key], (e.value * 1.4 * TowerBalance.costShare * pow(TowerBalance.costGrowth, l - 1)).round());
        }
      }
      expect(base, {ResourceType.stone: 60, ResourceType.wood: 30, ResourceType.iron: 20});
    });

    test('cost per point of damage per round (table of docs/tower-fire.md)', () {
      final base = baseBuildingCosts[BuildingType.defensiveTower]!;
      final build = base.values.fold(0, (a, b) => a + b);
      var spent = build.toDouble();
      final perPoint = <int, double>{};
      for (var l = 1; l <= 40; l++) {
        final t = tower(l);
        if (l > 1) spent += tower(l - 1).getUpgradeCost().values.fold(0, (a, b) => a + b);
        perPoint[l] = spent / (t.shots * t.attackValue);
      }
      final mean = [for (var l = 10; l <= 40; l++) perPoint[l]!].reduce((a, b) => a + b) / 31;
      // A tank: 200 food for 24 attack, 8.3 per point; the towers aim at 60 % of that (5.0).
      expect(mean, inInclusiveRange(4.5, 5.5));
    });
  });

  group('shots at stacks', () {
    test('the overflow of a shot goes on to the next unit of the tile, the weakest first', () {
      final t = tower(10); // 106 per shot, 2 shots
      final a = soldier(1, 0, health: 30), b = soldier(1, 0, health: 20), c = soldier(1, 0);
      final hits = t.previewShot(field(t, [a, b, c]), Position(x: 1, y: 0));
      expect(hits.map((h) => h.unit.id).take(2), [b.id, a.id]);
      expect(hits.first.killed, isTrue);
      expect(hits[1].killed, isTrue);
    });

    test('a preview is what the shot does', () {
      final t = tower(8);
      final units = [for (var i = 0; i < 6; i++) soldier(2, 0, health: 10 + 7 * i)];
      final s = field(t, units);
      final hits = t.previewShot(s, Position(x: 2, y: 0));
      final after = CombatSystem.performStackAttack(s, VirtualHelper.of(t), units);
      final lost = units.where((u) => after.units.every((x) => x.id != u.id)).length;
      expect(hits.where((h) => h.killed).length, lost);
      for (final h in hits.where((h) => !h.killed)) {
        expect(after.units.firstWhere((u) => u.id == h.unit.id).currentHealth, h.unit.currentHealth - h.damage);
      }
    });

    test('shots go to different tiles and are not wasted on one stack', () {
      final t = tower(15); // 3 shots
      final a = [for (var i = 0; i < 4; i++) soldier(1, 0)];
      final b = [for (var i = 0; i < 4; i++) soldier(2, 0)];
      final c = [for (var i = 0; i < 4; i++) soldier(3, 0)];
      final d = [for (var i = 0; i < 4; i++) soldier(4, 0)];
      final s = field(t, [...a, ...b, ...c, ...d]);
      final after = t.performAutoAttack(s);
      int left(List<Unit> g) => g.where((u) => after.units.any((x) => x.id == u.id && x.currentHealth == u.currentHealth)).length;
      // Three of the four tiles were hit (units dead or hurt), one is untouched.
      final untouched = [a, b, c, d].where((g) => left(g) == g.length).length;
      expect(untouched, 1);
      expect(untouched, 1);
    });

    test('with fewer tiles than shots the rest hit the best tile again', () {
      final t = tower(22); // 4 shots at 2 stacks of 6 weak units
      final s = field(t, [for (var i = 0; i < 6; i++) soldier(1, 0), for (var i = 0; i < 6; i++) soldier(2, 0)]);
      final after = t.performAutoAttack(s);
      expect(after.units.length, lessThan(12));
    });

    test('no damage cap: a strong shot is not cut at 999', () {
      final t = tower(25);
      final u = soldier(1, 0);
      final s = field(t, [u]);
      expect(t.damageTo(s, u), u.currentHealth);
      final big = UnitFactory.createUnit(UnitType.soldierTroop, Position(x: 0, y: 1), ownerID: 'player');
      final strong = big.copyWith(combatCapability: big.combatCapability!.copyWith(attackValue: 5000));
      expect(CombatSystem.attackDamage(s, strong, u), greaterThan(999));
      expect(Tactics(s, 'ai').damage(strong, u), greaterThan(999));
    });
  });
}

/// The virtual unit of a tower's shot, for the tests.
abstract final class VirtualHelper {
  static Unit of(DefensiveTower t) => UnitFactory.createUnit(UnitType.soldierTroop, t.position, ownerID: t.ownerID)
      .copyWith(combatCapability: CombatCapability(attackValue: t.attackValue, defenseValue: 0, maxHealth: 999999, attackRange: 5));
}
