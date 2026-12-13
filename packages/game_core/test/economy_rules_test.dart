import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

Building atLevel(BuildingType type, int level) {
  var b = Building.create(type, Position(x: 0, y: 0), ownerID: 'player');
  while (b.level < level) {
    b = b.upgrade();
  }
  return b;
}

/// The stored yield of the first resource of a producer.
int yieldOf(Building b) => switch (b) {
      Farm f => f.foodPerTurn,
      LumberCamp c => c.woodPerTurn,
      Mine m => m.stonePerTurn,
      _ => throw ArgumentError('not a producer'),
    };

void main() {
  setUp(() => GameRng.seed(1));

  const producers = [BuildingType.farm, BuildingType.lumberCamp, BuildingType.mine];

  group('yield curve ("Balanced")', () {
    test('constants', () {
      expect(EconomyRules.growthFromLevel, 8);
      expect(EconomyRules.legacyYieldFactor, 1.4);
      expect(EconomyRules.yieldGrowth, 1.2);
      expect(EconomyRules.costGrowth, 1.32);
      expect(EconomyRules.defaultMaxPayback, 60);
    });

    test('farm yield at levels 1, 7, 8, 9, 20 and 40', () {
      expect(yieldOf(atLevel(BuildingType.farm, 1)), 10);
      expect(yieldOf(atLevel(BuildingType.farm, 7)), 77);
      expect(yieldOf(atLevel(BuildingType.farm, 8)), 92);
      expect(yieldOf(atLevel(BuildingType.farm, 9)), 110);
      for (final level in [20, 40]) {
        expect(yieldOf(atLevel(BuildingType.farm, level)), closeTo(77 * pow(1.2, level - 7), 77 * pow(1.2, level - 7) * 0.01));
      }
    });

    test('up to level 7 every upgrade multiplies by 1.4, from level 8 by 1.2', () {
      for (final type in producers) {
        var b = atLevel(type, 1);
        while (b.level < 40) {
          final before = yieldOf(b);
          b = b.upgrade();
          final factor = b.level <= 7 ? 1.4 : 1.2;
          expect(yieldOf(b), (before * factor).round(), reason: '${type.name} to L${b.level}');
        }
      }
    });

    test('the yield is continuous at the joint and follows yield(7) x 1.2^(L-7)', () {
      for (final type in producers) {
        final at7 = yieldOf(atLevel(type, 7));
        for (final level in [8, 9, 12, 20, 40]) {
          final exact = at7 * pow(1.2, level - 7);
          // The stored value is rounded after every upgrade: within 1.5 % (small yields) of the exact curve.
          expect(yieldOf(atLevel(type, level)), closeTo(exact, max(1.0, exact * 0.015)), reason: '${type.name} L$level');
        }
        expect(yieldOf(atLevel(type, 8)) / at7, closeTo(1.2, 0.03));
      }
    });

    test('a mine upgrades stone and iron alike, and the yield rises with every level', () {
      var m = atLevel(BuildingType.mine, 1) as Mine;
      while (m.level < 40) {
        final next = m.upgrade() as Mine;
        expect(next.stonePerTurn, greaterThan(m.stonePerTurn));
        expect(next.ironPerTurn, greaterThan(m.ironPerTurn));
        m = next;
      }
      expect((atLevel(BuildingType.mine, 7) as Mine).stonePerTurn, 57);
      expect((atLevel(BuildingType.mine, 7) as Mine).ironPerTurn, 21);
    });

    test('getProduction() is what is paid out: no second multiplier per level', () {
      for (final type in producers) {
        for (final level in [1, 5, 7, 8, 20]) {
          final b = atLevel(type, level);
          final shown = b.getProduction();
          final stored = switch (b) {
            Farm f => {ResourceType.food: f.foodPerTurn},
            LumberCamp c => {ResourceType.wood: c.woodPerTurn},
            Mine m => {ResourceType.stone: m.stonePerTurn, ResourceType.iron: m.ironPerTurn},
            _ => <ResourceType, int>{},
          };
          expect(shown, stored, reason: '${type.name} L$level');
        }
      }
    });
  });

  group('cost curve', () {
    test('farm upgrade cost at levels 1, 6, 7, 8, 9, 20 and 40', () {
      expect(atLevel(BuildingType.farm, 1).getUpgradeCost(), {ResourceType.wood: 39, ResourceType.stone: 13});
      expect(atLevel(BuildingType.farm, 6).getUpgradeCost(), {ResourceType.wood: 78, ResourceType.stone: 26});
      expect(atLevel(BuildingType.farm, 7).getUpgradeCost(), {ResourceType.food: 180});
      expect(atLevel(BuildingType.farm, 8).getUpgradeCost(), {ResourceType.food: (180 * 1.32).round()});
      expect(atLevel(BuildingType.farm, 9).getUpgradeCost(), {ResourceType.food: (180 * pow(1.32, 2)).round()});
      for (final level in [20, 40]) {
        final cost = atLevel(BuildingType.farm, level).getUpgradeCost()[ResourceType.food]!;
        expect(cost, closeTo(180 * pow(1.32, level - 7), 180 * pow(1.32, level - 7) * 0.001));
      }
    });

    test('the cost rises with every level above 7 by exactly 1.32 (within rounding)', () {
      for (final type in producers) {
        var previous = atLevel(type, 7).getUpgradeCost();
        for (var level = 8; level <= 40; level++) {
          final cost = atLevel(type, level).getUpgradeCost();
          for (final e in previous.entries) {
            expect(cost[e.key]! / e.value, closeTo(1.32, 0.02), reason: '${type.name} L$level');
          }
          previous = cost;
        }
      }
    });

    test('an upgrade eventually costs more than a store holds (the building has a last level)', () {
      for (final type in producers) {
        expect(atLevel(type, 20).atMaxLevel, isFalse);
        var b = atLevel(type, 40);
        while (!b.atMaxLevel) {
          b = b.upgrade();
        }
        expect(b.level, inInclusiveRange(55, 75), reason: type.name);
      }
    });
  });

  group('one source of truth', () {
    test('the upgrade preview (what the panel shows) is the stored yield after upgrade()', () {
      for (final type in producers) {
        for (final level in [1, 6, 7, 8, 15]) {
          final b = atLevel(type, level);
          final next = b.upgrade();
          final gain = b.yieldGainOfNextUpgrade();
          final after = next.getProduction(), before = b.getProduction();
          for (final e in gain.entries) {
            expect(e.value, after[e.key]! - before[e.key]!, reason: '${type.name} L$level');
          }
          expect(next.level, level + 1);
        }
      }
      final farm = atLevel(BuildingType.farm, 12) as Farm;
      expect((farm.upgrade() as Farm).foodPerTurn, EconomyRules.nextStoredYield(farm.foodPerTurn, 13));
    });

    test('the payback uses the same numbers as the buildings', () {
      for (final type in producers) {
        for (final level in [3, 7, 8, 20]) {
          final b = atLevel(type, level);
          final p = UpgradePayback.forStored(b)!;
          expect(p.cost, b.getUpgradeCost());
          expect(p.gain, b.yieldGainOfNextUpgrade());
          expect(p.rounds, closeTo(UpgradePayback.valueOf(b.getUpgradeCost()) / UpgradePayback.valueOf(b.yieldGainOfNextUpgrade()), 1e-9));
        }
      }
    });

    test('the displayed percentage fits the real rise', () {
      expect(EconomyRules.yieldPercentOfUpgrade(1), 40);
      expect(EconomyRules.yieldPercentOfUpgrade(6), 40);
      expect(EconomyRules.yieldPercentOfUpgrade(7), 20);
      expect(EconomyRules.yieldPercentOfUpgrade(30), 20);
    });

    test('total income stays polynomial: upgrading one farm a level at a time never reaches the store limit', () {
      var b = atLevel(BuildingType.farm, 1);
      while (!b.atMaxLevel) {
        b = b.upgrade();
      }
      expect(yieldOf(b), lessThan(Resource.maxAmount));
    });
  });
}
