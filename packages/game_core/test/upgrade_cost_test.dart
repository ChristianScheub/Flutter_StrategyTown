import 'dart:math';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:game_core/src/rules/tower_balance.dart';
import 'package:test/test.dart';

Building atLevel(BuildingType type, int level) {
  var b = Building.create(type, Position(x: 0, y: 0), ownerID: 'player');
  while (b.level < level) {
    b = b.upgrade();
  }
  return b;
}

void main() {
  setUp(() => GameRng.seed(1));

  const producers = [BuildingType.farm, BuildingType.lumberCamp, BuildingType.mine];

  group('upgrade costs of farms, lumber camps and mines', () {
    test('levels 1 to 6 cost what they always did', () {
      for (final type in producers) {
        final base = baseBuildingCosts[type]!;
        final factor = baseUpgradeFactors[type]!;
        for (var level = 1; level <= 6; level++) {
          final cost = atLevel(type, level).getUpgradeCost();
          expect(cost.keys.toSet(), base.keys.toSet(), reason: '${type.name} L$level');
          for (final e in base.entries) {
            expect(cost[e.key], (e.value * factor * (1 + (level - 1) * 0.2)).round(), reason: '${type.name} L$level');
          }
        }
      }
    });

    test('a mine pays 40 x 1.3 x (1 + (L - 1) x 0.2) wood up to level 6', () {
      for (var level = 1; level <= 6; level++) {
        final cost = atLevel(BuildingType.mine, level).getUpgradeCost();
        expect(cost, {ResourceType.wood: (40 * 1.3 * (1 + (level - 1) * 0.2)).round()});
      }
    });

    test('level 7 costs twice the gain it always had, in what the building produces', () {
      for (final type in producers) {
        final b = atLevel(type, 7);
        final cost = b.getUpgradeCost();
        final bases = baseProductionValues[type]!;
        expect(cost.keys.toSet(), bases.keys.toSet(), reason: 'paid in the yield only, no wood for a farm');
        for (final e in bases.entries) {
          int shown(int level) {
            var v = e.value;
            for (var l = 2; l <= level; l++) {
              v = (v * 1.4).round();
            }
            return (v * (1 + (level - 1) * 0.2)).round();
          }

          expect(cost[e.key], 2 * (shown(8) - shown(7)), reason: '${type.name} ${e.key.name}');
        }
      }
      // The numbers a player has always seen at level 7.
      expect(atLevel(BuildingType.farm, 7).getUpgradeCost(), {ResourceType.food: 180});
      expect(atLevel(BuildingType.mine, 7).getUpgradeCost(), {ResourceType.stone: 134, ResourceType.iron: 48});
    });

    test('from level 8 every upgrade costs 1.32 times the one before (no 2x / 5x rule any more)', () {
      for (final type in producers) {
        final at7 = atLevel(type, 7).getUpgradeCost();
        for (final level in [8, 9, 10, 11, 15, 25]) {
          final cost = atLevel(type, level).getUpgradeCost();
          expect(cost.keys.toSet(), at7.keys.toSet());
          for (final e in at7.entries) {
            expect(cost[e.key], (e.value * pow(1.32, level - 7)).round(), reason: '${type.name} L$level ${e.key.name}');
          }
        }
      }
    });

    test('a mine pays stone and iron separately, in the proportion of its yield', () {
      final cost = atLevel(BuildingType.mine, 8).getUpgradeCost();
      expect(cost.containsKey(ResourceType.wood), isFalse);
      expect(cost[ResourceType.stone]! / cost[ResourceType.iron]!, closeTo(134 / 48, 0.2));
    });

    test('the payback of an upgrade rises with the level and stays below 60 rounds up to level 20', () {
      for (final type in producers) {
        var last = 0.0;
        for (final level in [7, 8, 10, 15, 20]) {
          final b = atLevel(type, level);
          final p = UpgradePayback.forStored(b)!;
          expect(p.rounds, lessThan(60), reason: '${type.name} L$level');
          if (level >= 8) expect(p.rounds, greaterThan(last - 1), reason: '${type.name} L$level');
          last = p.rounds;
        }
      }
    });

    test('other buildings are not changed, and research discounts still apply', () {
      final tower = atLevel(BuildingType.defensiveTower, 8);
      final base = baseBuildingCosts[BuildingType.defensiveTower]!;
      expect(tower.getUpgradeCost().keys.toSet(), base.keys.toSet());

      final farm = atLevel(BuildingType.farm, 8);
      final s = GameState.empty().withEveryoneAtWar();
      final plain = ResearchRules.upgradeCost(s, 'player', farm)[ResourceType.food]!;
      final researched = s.copyWith(research: {'player': PlayerResearch(completed: {'mathematics'})});
      final discounted = ResearchRules.upgradeCost(researched, 'player', farm)[ResourceType.food]!;
      expect(plain, farm.getUpgradeCost()[ResourceType.food]);
      expect(discounted, lessThan(plain));
    });

    test('an upgrade at level 7 is paid in the produced resource', () {
      final farm = atLevel(BuildingType.farm, 7);
      var s = GameState.empty()
          .withEveryoneAtWar()
          .copyWith(buildings: [farm], playerManager: PlayerManager.withDefaultPlayersAndAI());
      final cost = farm.getUpgradeCost();
      final have = s.getPlayerResources('player');
      // Not enough food: refused. Enough: paid in food and nothing else.
      var res = have;
      res = res.subtractMultiple({ResourceType.food: res.getAmount(ResourceType.food)});
      s = s.updatePlayerResources('player', res);
      expect(BuildRules.upgradeBuilding(s, 'player', farm.id).error, ActionError.notEnoughResources);
      s = s.updatePlayerResources('player', res.add(ResourceType.food, cost[ResourceType.food]!));
      final r = BuildRules.upgradeBuilding(s, 'player', farm.id);
      expect(r.ok, isTrue);
      expect(r.state.getPlayerResources('player').getAmount(ResourceType.food), 0);
      expect(r.state.buildings.single.level, 8);
    });
  });

  group('towers and walls', () {
    test('every tower upgrade costs 36 % more than the one before, a wall upgrade 15 %', () {
      for (final (type, growth) in [(BuildingType.defensiveTower, 1.36), (BuildingType.wall, 1.15)]) {
        final first = atLevel(type, 1).getUpgradeCost();
        // From the cost of the first upgrade of today: base cost x upgrade factor.
        final base = baseBuildingCosts[type]!;
        for (final e in base.entries) {
          final share = type == BuildingType.defensiveTower ? TowerBalance.costShare : 1.0;
          expect(first[e.key], (e.value * baseUpgradeFactors[type]! * share).round());
        }
        var previous = first;
        for (var level = 2; level <= 12; level++) {
          final cost = atLevel(type, level).getUpgradeCost();
          for (final e in first.entries) {
            expect(cost[e.key]! / previous[e.key]!, closeTo(growth, level < 6 ? 0.2 : 0.08), reason: '${type.name} L$level ${e.key.name}');
            expect(cost[e.key], (first[e.key]! * pow(growth, level - 1)).round() == cost[e.key] ? cost[e.key] : closeTo(first[e.key]! * pow(growth, level - 1), max(1.0, first[e.key]! * pow(growth, level - 1) * 0.05)));
          }
          // All resources grow in the same proportion.
          final ratios = [for (final e in first.entries) cost[e.key]! / e.value];
          for (final r in ratios) {
            expect(r, closeTo(ratios.first, ratios.first * (level < 6 ? 0.3 : 0.08)));
          }
          previous = cost;
        }
      }
    });
  });

  group('shots of a tower', () {
    DefensiveTower tower(int level) => atLevel(BuildingType.defensiveTower, level) as DefensiveTower;

    GameState field(DefensiveTower t, int enemies) {
      return GameState.empty().withEveryoneAtWar().copyWith(
        buildings: [t],
        units: [
          for (var i = 0; i < enemies; i++)
            UnitFactory.createUnit(UnitType.soldierTroop, Position(x: 1 + i, y: 0), ownerID: 'ai'),
        ],
      );
    }

    // Units hit: hurt, or killed (a strong tower kills a soldier outright).
    int hurt(GameState s, [int before = 5]) =>
        s.units.where((u) => u.currentHealth < u.maxHealth).length + (before - s.units.length);

    test('one shot at levels 1 to 7, two from level 8, three from level 15', () {
      expect([for (final l in [1, 7, 8, 14, 15, 21, 22]) tower(l).shots], [1, 1, 2, 2, 3, 3, 4]);
    });

    test('the shots really hit: with several enemies in range a stronger tower hits more of them', () {
      expect(hurt(tower(7).performAutoAttack(field(tower(7), 5))), 1);
      expect(hurt(tower(8).performAutoAttack(field(tower(8), 5))), 2);
      expect(hurt(tower(15).performAutoAttack(field(tower(15), 5))), 3);
      expect(hurt(tower(22).performAutoAttack(field(tower(22), 5))), 4);
    });
  });
}
