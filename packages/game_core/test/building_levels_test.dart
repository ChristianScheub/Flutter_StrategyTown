import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

GameState world(List<Building> buildings, {Map<ResourceType, int> extra = const {}}) {
  var s = GameState.empty().copyWith(
      buildings: buildings, playerManager: PlayerManager.withDefaultPlayersAndAI(), currentPlayerId: 'player');
  var r = s.getPlayerResources('player');
  for (final e in extra.entries) {
    r = r.add(e.key, e.value);
  }
  return s.updatePlayerResources('player', r);
}

Building at(BuildingType t, int x, {int level = 1}) {
  var b = Building.create(t, pos(x, 0), ownerID: 'player');
  for (var l = 1; l < level; l++) {
    b = b.upgrade();
  }
  return b;
}

const plenty = {ResourceType.wood: 1000000, ResourceType.stone: 1000000, ResourceType.iron: 1000000, ResourceType.food: 1000000};

void main() {
  setUp(() => GameRng.seed(1));

  group('highest levels', () {
    test('mill, sawmill and mason\'s lodge stop at 3; barracks, harbour and airfield at 10; library, university, market, dam and warehouse at 1; others have none', () {
      for (final (type, max) in [
        (BuildingType.mill, 3),
        (BuildingType.sawmill, 3),
        (BuildingType.masonsLodge, 3),
        (BuildingType.barracks, 10),
        (BuildingType.harbour, 10),
        (BuildingType.airfield, 10),
      ]) {
        var s = world([at(type, 0, level: max - 1)], extra: plenty);
        final id = s.buildings.single.id;
        final up = BuildRules.upgradeBuilding(s, 'player', id);
        expect(up.ok, isTrue, reason: '$type ${max - 1} -> $max');
        s = up.state;
        expect(s.buildings.single.level, max);
        expect(s.buildings.single.atMaxLevel, isTrue);
        final refused = BuildRules.upgradeBuilding(s, 'player', id);
        expect(refused.ok, isFalse, reason: '$type above $max');
        expect(refused.error, ActionError.maxLevel);
        expect(refused.state.getPlayerResources('player'), s.getPlayerResources('player'), reason: 'nothing paid');
      }
      for (final type in [
        BuildingType.library,
        BuildingType.university,
        BuildingType.market,
        BuildingType.dam,
        BuildingType.warehouse,
      ]) {
        final s = world([at(type, 0)], extra: plenty);
        expect(s.buildings.single.maxLevel, 1, reason: '$type');
        final refused = BuildRules.upgradeBuilding(s, 'player', s.buildings.single.id);
        expect(refused.error, ActionError.maxLevel, reason: '$type cannot be upgraded');
      }
      expect(at(BuildingType.farm, 0, level: 12).maxLevel, isNull);
      expect(at(BuildingType.defensiveTower, 0, level: 20).atMaxLevel, isFalse);
    });

    test('a building of an older save above its cap keeps its level, its bonus counts up to the cap', () {
      final old = at(BuildingType.mill, 0, level: 6);
      expect(old.level, 6);
      expect(old.effectiveLevel, 3);
      expect(old.atMaxLevel, isTrue);
    });
  });

  group('mill, sawmill and mason\'s lodge', () {
    double food(List<Building> b) => ResearchRules.yieldMultiplier(world(b), 'player', YieldKind.food);

    test('15% each at level 1, 5% more for each of levels 2 and 3', () {
      expect(food([at(BuildingType.mill, 0)]), closeTo(1.15, 1e-9));
      expect(food([at(BuildingType.mill, 0, level: 2)]), closeTo(1.20, 1e-9));
      expect(food([at(BuildingType.mill, 0, level: 3)]), closeTo(1.25, 1e-9));
      expect(food([at(BuildingType.mill, 0, level: 7)]), closeTo(1.25, 1e-9), reason: 'capped at level 3');
    });

    test('the three best of a kind count', () {
      final mills = [
        at(BuildingType.mill, 0),
        at(BuildingType.mill, 1, level: 3),
        at(BuildingType.mill, 2),
        at(BuildingType.mill, 3, level: 2),
      ];
      // 0.25 + 0.20 + 0.15
      expect(food(mills), closeTo(1.60, 1e-9));
      expect(food([for (var i = 0; i < 5; i++) at(BuildingType.mill, i, level: 3)]), closeTo(1.75, 1e-9));
    });

    test('each kind raises only its own yield', () {
      final s = world([at(BuildingType.masonsLodge, 0, level: 3)]);
      expect(ResearchRules.yieldMultiplier(s, 'player', YieldKind.minerals), closeTo(1.25, 1e-9));
      expect(ResearchRules.yieldMultiplier(s, 'player', YieldKind.wood), closeTo(1.0, 1e-9));
      expect(ResearchRules.yieldMultiplier(s, 'player', YieldKind.food), closeTo(1.0, 1e-9));
    });
  });

  group('barracks', () {
    test('training gets cheaper evenly up to half price at level 10', () {
      final base = (at(BuildingType.barracks, 0) as Barracks).getTrainingCost(UnitType.soldierTroop);
      for (var level = 1; level <= 10; level++) {
        final b = at(BuildingType.barracks, 0, level: level) as Barracks;
        expect(b.trainingDiscount, closeTo(0.5 * (level - 1) / 9, 1e-9), reason: 'level $level');
        final cost = b.getTrainingCost(UnitType.soldierTroop);
        for (final e in base.entries) {
          expect(cost[e.key], (e.value * (1 - b.trainingDiscount)).round(), reason: 'level $level ${e.key}');
        }
      }
    });

    test('never cheaper than half, so never free (an older save at level 15 too)', () {
      final old = at(BuildingType.barracks, 0, level: 15) as Barracks;
      expect(old.trainingDiscount, closeTo(0.5, 1e-9));
      final base = (at(BuildingType.barracks, 0) as Barracks).getTrainingCost(UnitType.knight);
      final cost = old.getTrainingCost(UnitType.knight);
      for (final e in base.entries) {
        expect(cost[e.key], greaterThan(0));
        expect(cost[e.key], (e.value * 0.5).round());
      }
    });
  });

  group('harbour', () {
    test('boats trained here get 5% cheaper per level, 45% at level 10, never free', () {
      final base = (at(BuildingType.harbour, 0) as Harbour).getTrainingCost(UnitType.warship);
      expect(base, {ResourceType.food: 100, ResourceType.wood: 150, ResourceType.iron: 60});
      for (var level = 1; level <= 12; level++) {
        final h = at(BuildingType.harbour, 0, level: level) as Harbour;
        final share = 0.05 * ((level > 10 ? 10 : level) - 1);
        expect(h.boatDiscount, closeTo(share, 1e-9), reason: 'level $level');
        for (final type in h.trainableUnits) {
          final plain = (at(BuildingType.harbour, 0) as Harbour).getTrainingCost(type);
          final cost = h.getTrainingCost(type);
          for (final e in plain.entries) {
            expect(cost[e.key], (e.value * (1 - share)).round());
            expect(cost[e.key], greaterThan(0));
          }
        }
      }
      expect((at(BuildingType.harbour, 0, level: 10) as Harbour).getTrainingCost(UnitType.warship),
          {ResourceType.food: 55, ResourceType.wood: 83, ResourceType.iron: 33});
    });

    test('the training pays what the harbour that trains asks', () {
      final cheap = at(BuildingType.harbour, 0, level: 10);
      final plain = at(BuildingType.harbour, 5);
      final s = world([cheap, plain], extra: plenty)
          .copyWith(research: {'player': const PlayerResearch(completed: {'shipbuilding', 'navigation', 'naval_warfare'})});
      final cost = ResearchRules.trainingCost(s, 'player', cheap as UnitTrainer, UnitType.warship);
      expect(cost, (cheap as Harbour).getTrainingCost(UnitType.warship));
      final other = ResearchRules.trainingCost(s, 'player', plain as UnitTrainer, UnitType.warship);
      expect(other, (plain as Harbour).getTrainingCost(UnitType.warship));
      expect(cost[ResourceType.wood]!, lessThan(other[ResourceType.wood]!));
    });
  });

  group('airfield', () {
    Unit fighterAt(int x) => UnitFactory.createUnit(UnitType.fighter, pos(x, 0), ownerID: 'player');

    test('healing still happens only on the airfield', () {
      final field = at(BuildingType.airfield, 0, level: 10);
      final plane = fighterAt(3);
      final hurt = plane.copyWith(
          combatCapability: plane.combatCapability!.copyWith(currentHealth: plane.maxHealth ~/ 2));
      final s = world([field]).copyWith(units: [hurt]);
      expect(AirRules.endOfRound(s).units.single.currentHealth, hurt.currentHealth);
      final on = world([field]).copyWith(units: [hurt.copyWith(position: pos(0, 0))]);
      expect(AirRules.endOfRound(on).units.single.currentHealth,
          hurt.currentHealth + (plane.maxHealth * AirRules.airfieldRepair).round());
    });
  });

  test('a saved game keeps the levels and their capped effects', () {
    final s = world([at(BuildingType.harbour, 0, level: 10), at(BuildingType.mill, 1, level: 3), at(BuildingType.barracks, 2, level: 10)]);
    final loaded = GameState.fromJson(s.toJson());
    final h = loaded.buildings.firstWhere((b) => b.type == BuildingType.harbour) as Harbour;
    expect(h.level, 10);
    expect(h.boatDiscount, closeTo(0.45, 1e-9));
    expect((loaded.buildings.firstWhere((b) => b.type == BuildingType.barracks) as Barracks).trainingDiscount,
        closeTo(0.5, 1e-9));
    expect(ResearchRules.yieldMultiplier(loaded, 'player', YieldKind.food), closeTo(1.25, 1e-9));
  });
}
