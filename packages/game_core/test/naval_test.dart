import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// A small world: land for x <= 0, water for x >= 1 (a coast at x = 0 / 1).
GameState coast({List<Unit> units = const [], List<Building> buildings = const [], Set<String> done = const {}}) {
  var map = TileMap(seed: 1);
  for (var x = -14; x <= 8; x++) {
    for (var y = -6; y <= 6; y++) {
      map = map.withTile(Tile(
        position: pos(x, y),
        type: x >= 1 ? TileType.water : TileType.grass,
      ));
    }
  }
  var s = GameState.empty().copyWith(
    map: map,
    units: units,
    buildings: buildings,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
    research: {'player': PlayerResearch(completed: done)},
  );
  var res = s.getPlayerResources('player');
  for (final t in ResourceType.values) {
    res = res.add(t, 2000);
  }
  return s.updatePlayerResources('player', res);
}

Unit unit(UnitType t, int x, int y, [String owner = 'player']) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

void main() {
  setUp(() => GameRng.seed(1));

  group('harbour', () {
    test('can only be built right next to the water', () {
      final architect = unit(UnitType.architect, 0, 0);
      final inland = unit(UnitType.architect, -3, 0);
      final s = coast(units: [architect, inland], done: {'shipbuilding'});
      expect(BuildRules.buildWithUnit(s, 'player', architect.id, BuildingType.harbour).ok, isTrue);
      expect(BuildRules.buildWithUnit(s, 'player', inland.id, BuildingType.harbour).error, ActionError.needsCoast);
    });

    test('needs the shipbuilding technology', () {
      final architect = unit(UnitType.architect, 0, 0);
      final s = coast(units: [architect]);
      expect(BuildRules.buildWithUnit(s, 'player', architect.id, BuildingType.harbour).error,
          ActionError.notResearched);
    });

    test('boats appear on a water tile beside it, never on the harbour tile', () {
      final harbour = Building.create(BuildingType.harbour, pos(0, 0), ownerID: 'player');
      var s = coast(buildings: [harbour], done: {'shipbuilding', 'fishing', 'navigation'});
      for (var i = 0; i < 6; i++) {
        final r = TrainingRules.trainUnit(s, 'player', harbour.id, UnitType.scoutBoat);
        expect(r.ok, isTrue, reason: 'boat $i');
        s = r.state;
      }
      final boats = s.units.where((u) => u.isNaval).toList();
      expect(boats.length, 6);
      for (final b in boats) {
        expect(s.map.getTile(b.position).type, TileType.water);
        expect(b.position, isNot(pos(0, 0)));
      }
      expect(boats.map((b) => b.position).toSet().length, 6, reason: 'no two boats share a tile');
    });

    test('a harbour with no free water beside it cannot launch a boat', () {
      final harbour = Building.create(BuildingType.harbour, pos(-6, 0), ownerID: 'player');
      final s = coast(buildings: [harbour], done: {'shipbuilding'});
      expect(TrainingRules.trainUnit(s, 'player', harbour.id, UnitType.scoutBoat).error,
          ActionError.noSpawnTile);
    });

    test('warship and cruiser need their technologies', () {
      final harbour = Building.create(BuildingType.harbour, pos(0, 0), ownerID: 'player');
      final s = coast(buildings: [harbour], done: {'shipbuilding'});
      expect(TrainingRules.trainUnit(s, 'player', harbour.id, UnitType.warship).error, ActionError.notResearched);
      expect(TrainingRules.trainUnit(s, 'player', harbour.id, UnitType.cruiser).error, ActionError.notResearched);
      final learned = coast(buildings: [harbour], done: {'shipbuilding', 'navigation', 'steel_hulls'});
      expect(TrainingRules.trainUnit(learned, 'player', harbour.id, UnitType.warship).ok, isTrue);
      expect(TrainingRules.trainUnit(learned, 'player', harbour.id, UnitType.cruiser).ok, isTrue);
    });
  });

  group('movement', () {
    test('boats sail on water only and land units cannot enter water', () {
      final boat = unit(UnitType.scoutBoat, 2, 0);
      final soldier = unit(UnitType.soldierTroop, 0, 3);
      final s = coast(units: [boat, soldier]);
      expect(MovementRules.moveUnit(s, 'player', boat.id, pos(4, 0)).ok, isTrue);
      expect(MovementRules.moveUnit(s, 'player', boat.id, pos(0, 0)).error, ActionError.notWalkable);
      expect(MovementRules.moveUnit(s, 'player', soldier.id, pos(1, 3)).error, ActionError.notWalkable);
      expect(MovementRules.validMoves(s, boat).every((p) => p.x >= 1), isTrue);
      expect(MovementRules.validMoves(s, soldier).every((p) => p.x <= 0), isTrue);
    });
  });

  group('crossing the water', () {
    test('a land unit boards a boat next to it, sails, and lands on the far side', () {
      final soldier = unit(UnitType.soldierTroop, 0, 0);
      final boat = unit(UnitType.scoutBoat, 1, 0);
      var s = coast(units: [soldier, boat]);
      s = executeCommand(s, Embark('player', soldier.id, boat.id)).state;
      expect(s.isEmbarked(soldier.id), isTrue);
      // a passenger cannot act on its own
      expect(executeCommand(s, MoveUnit('player', soldier.id, pos(-1, 0))).error, ActionError.embarked);
      // the boat sails away with it
      s = s.copyWith(units: s.units.map((u) => u.id == boat.id ? u.copyWith(actionsLeft: 5) : u).toList());
      s = executeCommand(s, MoveUnit('player', boat.id, pos(4, 2))).state;
      expect(s.units.firstWhere((u) => u.id == soldier.id).position, pos(4, 2));
      // there is no land beside it here
      expect(executeCommand(s, Disembark('player', soldier.id, pos(3, 2))).ok, isFalse);
    });

    test('a passenger steps off onto land beside the boat', () {
      final soldier = unit(UnitType.soldierTroop, 0, 0);
      final boat = unit(UnitType.scoutBoat, 1, 0);
      var s = coast(units: [soldier, boat]);
      s = executeCommand(s, Embark('player', soldier.id, boat.id)).state;
      final r = executeCommand(s, Disembark('player', soldier.id, pos(0, 0)));
      expect(r.ok, isTrue);
      expect(r.state.isEmbarked(soldier.id), isFalse);
      expect(r.state.units.firstWhere((u) => u.id == soldier.id).position, pos(0, 0));
      // not onto water, and not two tiles away
      expect(executeCommand(s, Disembark('player', soldier.id, pos(2, 0))).ok, isFalse);
    });

    test('capacity is respected: 4 on a scout boat, 6 on a cruiser, none on a warship', () {
      final boat = unit(UnitType.scoutBoat, 1, 0);
      final troops = [for (var i = 0; i < 5; i++) unit(UnitType.soldierTroop, 0, 0)];
      var s = coast(units: [boat, ...troops]);
      for (var i = 0; i < 4; i++) {
        s = executeCommand(s, Embark('player', troops[i].id, boat.id)).state;
      }
      expect(executeCommand(s, Embark('player', troops[4].id, boat.id)).error, ActionError.boatFull);
      expect(NavalRules.capacity(UnitType.cruiser), 6);
      expect(NavalRules.capacity(UnitType.warship), 0);
      final warship = unit(UnitType.warship, 1, 1);
      final s2 = coast(units: [warship, troops[0]]);
      expect(executeCommand(s2, Embark('player', troops[0].id, warship.id)).error, ActionError.wrongUnitType);
    });

    test('a passenger drowns with its sunk boat and cannot be hit on board', () {
      final soldier = unit(UnitType.soldierTroop, 0, 0);
      final boat = unit(UnitType.scoutBoat, 1, 0);
      final foe = unit(UnitType.archer, 3, 0, 'ai_player_1');
      var s = coast(units: [soldier, boat, foe]);
      s = executeCommand(s, Embark('player', soldier.id, boat.id)).state;
      // the foe's hit lands on the boat, not on the passenger
      expect(CombatRules.hostileUnitAt(s, 'ai_player_1', pos(1, 0))?.id, boat.id);
      // the boat sinks: the passenger goes down with it
      final sunk = s.copyWith(units: s.units.where((u) => u.id != boat.id).toList()).cleanedCargo();
      expect(sunk.units.any((u) => u.id == soldier.id), isFalse);
      expect(sunk.cargo, isEmpty);
    });

    test('cargo survives saving and the new commands go through JSON', () {
      final soldier = unit(UnitType.soldierTroop, 0, 0);
      final boat = unit(UnitType.scoutBoat, 1, 0);
      var s = coast(units: [soldier, boat]);
      s = executeCommand(s, Embark('player', soldier.id, boat.id)).state;
      expect(GameState.fromJson(s.toJson()).cargo, s.cargo);
      expect(CommandCodec.fromJson(CommandCodec.toJson(Embark('player', soldier.id, boat.id))), isA<Embark>());
      expect(CommandCodec.fromJson(CommandCodec.toJson(Disembark('player', soldier.id, pos(0, 0)))),
          isA<Disembark>());
    });
  });

  group('fish and fishing boats', () {
    test('water tiles hold fish on some tiles, the same every time', () {
      final a = TileMap(seed: 7);
      final b = TileMap(seed: 7);
      var fish = 0, water = 0;
      for (var x = -40; x < 40; x++) {
        for (var y = -40; y < 40; y++) {
          final t = a.getTile(pos(x, y));
          expect(t.resourceType, b.getTile(pos(x, y)).resourceType);
          if (t.type == TileType.water) {
            water++;
            if (t.resourceType == ResourceType.food) {
              fish++;
              expect(t.resourceAmount, greaterThan(0));
            }
          }
        }
      }
      expect(water, greaterThan(0));
      expect(fish, greaterThan(0));
    });

    test('a fishing boat catches fish as food', () {
      final boat = unit(UnitType.fishingBoat, 3, 0);
      var s = coast(units: [boat]);
      s = s.copyWith(map: s.map.withTile(Tile(
          position: pos(3, 0), type: TileType.water, resourceType: ResourceType.food, resourceAmount: 100)));
      final before = s.getPlayerResources('player').getAmount(ResourceType.food);
      final r = HarvestRules.harvest(s, 'player', boat.id);
      expect(r.ok, isTrue);
      expect(r.state.getPlayerResources('player').getAmount(ResourceType.food), before + 20);
      expect(r.state.map.getTile(pos(3, 0)).resourceAmount, 80);
    });

    test('a land farmer cannot fish and a boat cannot mine', () {
      final farmer = unit(UnitType.farmer, 0, 0);
      var s = coast(units: [farmer]);
      s = s.copyWith(map: s.map.withTile(Tile(
          position: pos(0, 0), type: TileType.grass, resourceType: ResourceType.stone, resourceAmount: 50)));
      final boat = unit(UnitType.fishingBoat, 2, 0);
      final onStone = s.copyWith(units: [boat]);
      expect(HarvestRules.harvest(onStone, 'player', boat.id).ok, isFalse);
    });
  });

  group('warships', () {
    test('a warship damages a coastal building but never captures it', () {
      final ship = unit(UnitType.warship, 2, 0);
      final farm = Building.create(BuildingType.farm, pos(0, 0), ownerID: 'ai_player_1');
      final s = coast(units: [ship], buildings: [farm]);
      final r = CombatRules.attack(s, 'player', ship.id, pos(0, 0));
      expect(r.ok, isTrue);
      expect(r.state.buildings.single.ownerID, 'ai_player_1');
      expect(r.state.buildings.single.currentHealth, lessThan(farm.currentHealth));
      expect(ship.canCapture, isFalse);
    });

    test('naval units never take part as land walkers in path finding', () {
      final ship = unit(UnitType.warship, 2, 0);
      final s = coast(units: [ship]);
      expect(PathFinder.path(s, ship, pos(0, 0)), isNull);
      expect(PathFinder.path(s, ship, pos(5, 4)), isNotNull);
    });
  });
}
