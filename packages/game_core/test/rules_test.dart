import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/buildings/wall.dart';
import 'package:game_core/src/models/units/civilian/unit_base_classes.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

GameState world({List<Unit> units = const [], List<Building> buildings = const []}) =>
    GameState.empty().copyWith(units: units, buildings: buildings).withEveryoneAtWar();

Unit unit(UnitType t, Position p, String owner) =>
    UnitFactory.createUnit(t, p, ownerID: owner);

Unit withHealth(Unit u, int health) => u.combatCapability != null
    ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: health))
    : (u as CivilianUnit).copyWithBase(currentHealth: health);

void main() {
  setUp(() => GameRng.seed(1));

  group('combat', () {
    test('a soldier captures an enemy farm by attacking it', () {
      final soldier = unit(UnitType.soldierTroop, pos(1, 0), 'p1');
      final farm = Building.create(BuildingType.farm, pos(2, 0), ownerID: 'p2');
      final result = CombatRules.attack(
          world(units: [soldier], buildings: [farm]), 'p1', soldier.id, pos(2, 0));
      expect(result.ok, isTrue);
      expect(result.state.buildings.single.ownerID, 'p1');
    });

    test('an archer cannot capture a building from a distance', () {
      final archer = unit(UnitType.archer, pos(0, 0), 'p1');
      final farm = Building.create(BuildingType.farm, pos(2, 0), ownerID: 'p2');
      final state = world(units: [archer], buildings: [farm]);
      expect(CombatRules.canAttack(state, archer, pos(2, 0)), isFalse);
      final result = CombatRules.attack(state, 'p1', archer.id, pos(2, 0));
      expect(result.error, ActionError.cannotCaptureAtRange);
      expect(result.state.buildings.single.ownerID, 'p2');
    });

    test('an archer can damage a wall, which is never captured', () {
      final archer = unit(UnitType.archer, pos(0, 0), 'p1');
      final wall = Wall.create(pos(2, 0), ownerID: 'p2');
      final result = CombatRules.attack(
          world(units: [archer], buildings: [wall]), 'p1', archer.id, pos(2, 0));
      expect(result.ok, isTrue);
      final left = result.state.buildings.whereType<Wall>().single;
      expect(left.ownerID, 'p2');
      expect(left.currentHealth, lessThan(left.maxHealth));
    });
  });

  group('walls', () {
    GameState withPlayer(List<Building> buildings) => world(buildings: buildings).copyWith(
        playerManager: PlayerManager.withDefaultPlayersAndAI(), currentPlayerId: 'player');

    test('repairing gives back a tenth of the health a round and costs its share', () {
      final wall = Wall.create(pos(0, 0), ownerID: 'player').copyWith(currentHealth: 50);
      var state = withPlayer([wall]);
      var rich = state.getPlayerResources('player');
      for (final t in ResourceType.values) {
        rich = rich.add(t, 500);
      }
      state = state.updatePlayerResources('player', rich);
      final before = state.getPlayerResources('player');
      final (amount, cost) = BuildRules.repairStep(wall);
      expect(amount, (wall.maxHealth * 0.1).ceil());
      expect(cost.values.any((v) => v > 0), isTrue);

      final result = BuildRules.repairWall(state, 'player', wall.id);
      expect(result.ok, isTrue);
      final fixed = result.state.buildings.whereType<Wall>().single;
      expect(fixed.currentHealth, 50 + amount);
      final after = result.state.getPlayerResources('player');
      for (final e in cost.entries.where((e) => e.value > 0)) {
        expect(after.getAmount(e.key), before.getAmount(e.key) - e.value);
      }
      // Once a round.
      expect(BuildRules.repair(result.state, 'player', wall.id).error, ActionError.repairedThisRound);
      expect(BuildRules.repair(result.state.copyWith(turn: result.state.turn + 1), 'player', wall.id).ok, isTrue);
    });

    test('an undamaged wall needs no repair', () {
      final wall = Wall.create(pos(0, 0), ownerID: 'player');
      final result = BuildRules.repairWall(withPlayer([wall]), 'player', wall.id);
      expect(result.error, ActionError.nothingToRepair);
    });
  });

  group('upgrades', () {
    test('an undamaged building stays undamaged after upgrades', () {
      for (final type in [BuildingType.wall, BuildingType.defensiveTower, BuildingType.farm]) {
        var b = Building.create(type, pos(0, 0), ownerID: 'p1');
        for (var i = 0; i < 4; i++) {
          b = b.upgrade();
          expect(b.currentHealth, b.maxHealth, reason: '$type level ${b.level}');
        }
        expect(b.maxHealth, greaterThan(Building.create(type, pos(0, 0), ownerID: 'p1').maxHealth));
      }
    });

    test('a damaged building keeps its missing health when upgraded', () {
      final wall = Wall.create(pos(0, 0), ownerID: 'p1').copyWith(currentHealth: 150);
      final up = wall.upgrade();
      expect(up.maxHealth - up.currentHealth, wall.maxHealth - wall.currentHealth);
    });
  });

  group('towers', () {
    DefensiveTower tower(int level) {
      var t = Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: 'p1');
      for (var i = 1; i < level; i++) {
        t = t.upgrade();
      }
      return t as DefensiveTower;
    }

    test('a tower destroys an enemy barracks in range when no unit is there', () {
      final barracks = Building.create(BuildingType.barracks, pos(2, 1), ownerID: 'p2');
      final state = world(buildings: [tower(20), barracks]);
      final after = tower(20).performAutoAttack(state);
      expect(after.buildings.where((b) => b.type == BuildingType.barracks), isEmpty);
    });

    test('a tower prefers enemy fighters to buildings and the nearest fighter first', () {
      final barracks = Building.create(BuildingType.barracks, pos(2, 1), ownerID: 'p2');
      final far = unit(UnitType.archer, pos(5, 0), 'p2');
      final near = unit(UnitType.archer, pos(2, 0), 'p2');
      final farmer = unit(UnitType.farmer, pos(1, 0), 'p2');
      // Up to level 7 a tower fires once a round.
      final after = tower(7)
          .performAutoAttack(world(units: [far, farmer, near], buildings: [barracks]));
      int health(Unit u, GameState s) => s.units.where((x) => x.id == u.id).firstOrNull?.currentHealth ?? 0;
      final start = world(units: [far, farmer, near], buildings: [barracks]);
      expect(health(near, after), lessThan(health(near, start)), reason: 'the nearest fighter is the target');
      expect(health(far, after), health(far, start));
      expect(health(farmer, after), health(farmer, start));
      expect(after.buildings.firstWhere((b) => b.type == BuildingType.barracks).currentHealth, barracks.maxHealth);
    });

    test('a tower of level 20 fires three times: fighters first, then the farmer, buildings last', () {
      final barracks = Building.create(BuildingType.barracks, pos(2, 1), ownerID: 'p2');
      final far = unit(UnitType.archer, pos(5, 0), 'p2');
      final near = unit(UnitType.archer, pos(2, 0), 'p2');
      final farmer = unit(UnitType.farmer, pos(1, 0), 'p2');
      final after = tower(20)
          .performAutoAttack(world(units: [far, farmer, near], buildings: [barracks]));
      expect(after.units, isEmpty, reason: 'three shots, three targets');
      expect(after.buildings.firstWhere((b) => b.type == BuildingType.barracks).currentHealth, barracks.maxHealth);
    });

    test('a tower never shoots a city center or reaches out of range', () {
      final city = Building.create(BuildingType.cityCenter, pos(2, 0), ownerID: 'p2');
      final farFarm = Building.create(BuildingType.farm, pos(9, 0), ownerID: 'p2');
      final after = tower(20).performAutoAttack(world(buildings: [city, farFarm]));
      expect(after.buildings.length, 2);
      expect(after.buildings.every((b) => b.currentHealth == b.maxHealth), isTrue);
    });

    test('a weak tower damages a building without destroying it', () {
      final barracks = Building.create(BuildingType.barracks, pos(2, 0), ownerID: 'p2');
      final after = tower(1).performAutoAttack(world(buildings: [barracks]));
      final hit = after.buildings.firstWhere((b) => b.type == BuildingType.barracks);
      expect(hit.currentHealth, lessThan(hit.maxHealth));
    });
  });

  group('event log', () {
    test('records captures made by a command', () {
      GameEventLog.enabled = true;
      GameEventLog.entries.clear();
      addTearDown(() => GameEventLog.enabled = false);
      final soldier = unit(UnitType.soldierTroop, pos(1, 0), 'p1');
      final farm = Building.create(BuildingType.farm, pos(2, 0), ownerID: 'p2');
      final state = world(units: [soldier], buildings: [farm]);
      executeCommand(state, Attack('p1', soldier.id, pos(2, 0)));
      expect(GameEventLog.entries.any((e) => e.contains('CAPTURED farm (2,0) p2 -> p1')), isTrue);
    });
  });

  group('healing', () {
    test('units recover next to their own city, not on land nobody owns', () {
      final city = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'p1');
      final near = withHealth(unit(UnitType.soldierTroop, pos(1, 0), 'p1'), 10);
      final far = withHealth(unit(UnitType.soldierTroop, pos(9, 0), 'p1'), 10); // beyond the land of the city
      final farmer = withHealth(unit(UnitType.farmer, pos(0, 1), 'p1'), 10);
      final next = world(units: [near, far, farmer], buildings: [city]).nextTurn();
      Unit byId(Unit u) => next.units.firstWhere((x) => x.id == u.id);
      expect(byId(near).currentHealth, greaterThan(10));
      expect(byId(far).currentHealth, 10);
      expect(byId(farmer).currentHealth, greaterThan(10));
    });

    test('an enemy city does not heal my units', () {
      final city = Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'p2');
      final soldier = withHealth(unit(UnitType.soldierTroop, pos(1, 0), 'p1'), 10);
      final next = world(units: [soldier], buildings: [city]).nextTurn();
      expect(next.units.single.currentHealth, 10);
    });
  });

  group('saving', () {
    test('production and level survive a save and load', () {
      var farm = Building.create(BuildingType.farm, pos(0, 0), ownerID: 'p1');
      var mine = Building.create(BuildingType.mine, pos(1, 0), ownerID: 'p1');
      for (var i = 0; i < 6; i++) {
        farm = farm.upgrade();
        mine = mine.upgrade();
      }
      final loaded = GameState.fromJson(world(buildings: [farm, mine]).toJson());
      final f = loaded.buildings.firstWhere((b) => b.id == farm.id);
      final m = loaded.buildings.firstWhere((b) => b.id == mine.id);
      expect(f.level, 7);
      expect(f.getProduction(), farm.getProduction());
      expect(m.getProduction(), mine.getProduction());
      expect(f.maxHealth, farm.maxHealth);
    });

    test('building health survives a save and load', () {
      final wall = Wall.create(pos(0, 0), ownerID: 'p1').copyWith(currentHealth: 42);
      final loaded = GameState.fromJson(world(buildings: [wall]).toJson());
      expect(loaded.buildings.single.currentHealth, 42);
    });
  });
}
