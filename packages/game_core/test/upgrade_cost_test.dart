import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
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

    test('levels 7 to 9 cost twice the gain, in what the building produces', () {
      for (final type in producers) {
        for (var level = 7; level <= 9; level++) {
          final b = atLevel(type, level);
          final gain = b.yieldGainOfNextUpgrade();
          final cost = b.getUpgradeCost();
          expect(gain, isNotEmpty);
          expect(cost.keys.toSet(), gain.keys.toSet(), reason: 'paid in the yield only, no wood for a farm');
          for (final e in gain.entries) {
            expect(cost[e.key], 2 * e.value, reason: '${type.name} L$level ${e.key.name}');
          }
        }
      }
    });

    test('from level 10 it costs five times the gain', () {
      for (final type in producers) {
        for (final level in [10, 11, 15]) {
          final b = atLevel(type, level);
          final gain = b.yieldGainOfNextUpgrade();
          final cost = b.getUpgradeCost();
          for (final e in gain.entries) {
            expect(cost[e.key], 5 * e.value, reason: '${type.name} L$level');
          }
        }
      }
    });

    test('a mine pays stone and iron separately, each for its own gain', () {
      final mine = atLevel(BuildingType.mine, 8);
      final before = mine.getProduction();
      final after = mine.upgrade().getProduction();
      final cost = mine.getUpgradeCost();
      expect(cost[ResourceType.stone], 2 * (after[ResourceType.stone]! - before[ResourceType.stone]!));
      expect(cost[ResourceType.iron], 2 * (after[ResourceType.iron]! - before[ResourceType.iron]!));
      expect(cost.containsKey(ResourceType.wood), isFalse);
    });

    test('the gain really comes back: in 2 rounds up to level 9 and in 5 from level 10', () {
      for (final type in producers) {
        for (final level in [7, 9, 10, 14]) {
          final b = atLevel(type, level);
          final gain = b.yieldGainOfNextUpgrade();
          final cost = b.getUpgradeCost();
          final rounds = level >= 10 ? 5 : 2;
          for (final e in gain.entries) {
            expect(cost[e.key]! / e.value, rounds);
          }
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
}
