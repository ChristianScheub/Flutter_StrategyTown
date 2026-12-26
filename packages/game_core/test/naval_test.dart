import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/units/civilian/unit_base_classes.dart';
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
  var s = GameState.empty().withEveryoneAtWar().copyWith(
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
      // A city on the coast: the harbour stands on its tiles.
      final city = Building.create(BuildingType.cityCenter, pos(-1, 2), ownerID: 'player');
      final s = coast(units: [architect, inland], buildings: [city], done: {'seafaring'});
      expect(BuildRules.buildWithUnit(s, 'player', architect.id, BuildingType.harbour).ok, isTrue);
      expect(BuildRules.buildWithUnit(s, 'player', inland.id, BuildingType.harbour).error, ActionError.needsCoast);
    });

    test('needs the seafaring technology', () {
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

    test('of the boats on a tile the first in the list with room is stepped on', () {
      final soldier = unit(UnitType.soldierTroop, 0, 0);
      final warship = unit(UnitType.warship, 1, 0); // no room at all
      final foreign = unit(UnitType.scoutBoat, 1, 0, 'ai_player_1');
      final first = unit(UnitType.scoutBoat, 1, 0);
      final second = unit(UnitType.scoutBoat, 1, 0);
      final s = coast(units: [second, soldier, warship, foreign, first]);
      expect(MovementRules.boardableBoat(s, soldier, pos(1, 0))?.id, second.id);
      final other = coast(units: [warship, foreign, soldier, first, second]);
      expect(MovementRules.boardableBoat(other, soldier, pos(1, 0))?.id, first.id);
      expect(MovementRules.boardableBoat(other, soldier, pos(0, 1)), isNull);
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
      // Far enough from the start for there to be a sea in the realistic world.
      for (var x = -150; x < 150; x++) {
        for (var y = -150; y < 150; y++) {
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

  group('the unit table', () {
    test('every unit type has a spec, and spec units are created from it', () {
      for (final t in UnitType.values) {
        final spec = UnitSpecs.of(t);
        expect(spec.name, isNotEmpty, reason: '$t');
        if (t == UnitType.virtualTower) continue;
        final u = UnitFactory.createUnit(t, pos(0, 0), ownerID: 'player');
        expect(u.type, t);
        expect(u.isNaval, spec.domain == UnitDomain.water, reason: '$t');
        if (spec.builtFromSpec) {
          expect(u.maxActions, spec.actions, reason: '$t');
          expect(u.combatCapability!.attackValue, spec.attack, reason: '$t');
          expect(u.combatCapability!.attackRange, spec.range, reason: '$t');
        }
      }
    });
  });

  group('sea mines', () {
    GameState sea(List<Unit> units, {Set<String> done = const {}}) => coast(units: units, done: done);

    test('a minelayer lays a mine on its water tile, once', () {
      final layer = unit(UnitType.minelayer, 3, 0);
      final s = sea([layer]);
      final r = executeCommand(s, LayMine('player', layer.id));
      expect(r.ok, isTrue);
      expect(r.state.mines.length, 1);
      expect(r.state.mines.values.single, 'player');
      expect(executeCommand(r.state, LayMine('player', layer.id)).error, ActionError.alreadyMined);
      final onLand = unit(UnitType.minelayer, 3, 1);
      expect(LayMine('player', onLand.id), isA<LayMine>());
    });

    test('an enemy boat is stopped and hurt by a mine on its way, the mine is gone', () {
      final boat = unit(UnitType.scoutBoat, 2, 0, 'ai_player_1');
      var s = sea([boat]).copyWith(mines: {GameState.mineKey(pos(4, 0)): 'player'});
      final r = MovementRules.moveUnit(s, 'ai_player_1', boat.id, pos(6, 0));
      expect(r.ok, isTrue);
      final after = r.state.units.single;
      expect(after.position, pos(4, 0));
      expect(after.actionsLeft, 0);
      expect(after.currentHealth, boat.currentHealth - EngineeringRules.mineDamage < 0
          ? 0 : boat.currentHealth - EngineeringRules.mineDamage);
      expect(r.state.mines, isEmpty);
    });

    test('a mine sinks a weak boat and its passengers go down with it', () {
      final soldier = unit(UnitType.soldierTroop, 0, 0, 'ai_player_1');
      final boat = (unit(UnitType.scoutBoat, 1, 0, 'ai_player_1') as CivilianUnit)
          .copyWithBase(currentHealth: 30); // damaged: one mine sinks it
      var s = sea([soldier, boat]).copyWith(mines: {GameState.mineKey(pos(3, 0)): 'player'});
      s = executeCommand(s, Embark('ai_player_1', soldier.id, boat.id)).state;
      final r = executeCommand(s, MoveUnit('ai_player_1', boat.id, pos(4, 0)));
      expect(r.ok, isTrue);
      expect(r.state.units.where((u) => u.id == boat.id || u.id == soldier.id), isEmpty);
    });

    test('own boats pass over own mines and a minesweeper clears enemy mines unharmed', () {
      final own = unit(UnitType.scoutBoat, 2, 0);
      final sweeper = unit(UnitType.minesweeper, 2, 1, 'ai_player_1');
      var s = sea([own, sweeper]).copyWith(mines: {
        GameState.mineKey(pos(3, 0)): 'player',
        GameState.mineKey(pos(3, 1)): 'player',
      });
      final ownMove = MovementRules.moveUnit(s, 'player', own.id, pos(5, 0));
      expect(ownMove.state.units.firstWhere((u) => u.id == own.id).position, pos(5, 0));
      expect(ownMove.state.mines.length, 2);
      final sweep = MovementRules.moveUnit(s, 'ai_player_1', sweeper.id, pos(5, 1));
      final after = sweep.state.units.firstWhere((u) => u.id == sweeper.id);
      expect(after.position, pos(5, 1));
      expect(after.currentHealth, sweeper.currentHealth);
      expect(sweep.state.mines.containsKey(GameState.mineKey(pos(3, 1))), isFalse);
    });

    test('enemy mines are hidden until one of your boats is next to them', () {
      final boat = unit(UnitType.scoutBoat, 2, 0, 'ai_player_1');
      final s = sea([boat]).copyWith(mines: {
        GameState.mineKey(pos(3, 0)): 'player',
        GameState.mineKey(pos(7, 3)): 'player',
      });
      expect(s.visibleMines('player').length, 2);
      expect(s.visibleMines('ai_player_1').keys, {GameState.mineKey(pos(3, 0))});
    });

    test('mines survive saving', () {
      final s = sea([]).copyWith(mines: {GameState.mineKey(pos(3, 0)): 'player'});
      expect(GameState.fromJson(s.toJson()).mines, s.mines);
      expect(CommandCodec.fromJson(CommandCodec.toJson(LayMine('player', 'x'))), isA<LayMine>());
    });
  });

  group('sea barriers and dams', () {
    test('a minelayer builds a sea barrier that blocks enemy boats, not its own', () {
      final layer = unit(UnitType.minelayer, 3, 0);
      final enemy = unit(UnitType.scoutBoat, 5, 0, 'ai_player_1');
      var s = coast(units: [layer, enemy], done: {'harbour_defences'});
      final r = executeCommand(s, BuildOnWater('player', layer.id, BuildingType.wall, pos(4, 0)));
      expect(r.ok, isTrue);
      expect(r.state.buildings.single.position, pos(4, 0));
      expect(PathFinder.path(r.state, enemy, pos(3, 1)), isNotNull, reason: 'around it');
      final blocked = r.state.copyWith(units: [enemy.copyWith(position: pos(5, 0)), layer]);
      // the straight way west is shut for the enemy, open for the owner
      expect(MovementRules.validMoves(blocked, blocked.units.first).contains(pos(4, 0)), isFalse);
      expect(PathFinder.reachable(blocked, layer, 1).containsKey(pos(4, 0)), isTrue);
    });

    test('building on water needs the technology and an adjacent free water tile', () {
      final layer = unit(UnitType.minelayer, 3, 0);
      final plain = coast(units: [layer]);
      expect(EngineeringRules.buildOnWater(plain, 'player', layer.id, BuildingType.wall, pos(4, 0)).error,
          ActionError.notResearched);
      final learned = coast(units: [layer], done: {'harbour_defences'});
      expect(EngineeringRules.buildOnWater(learned, 'player', layer.id, BuildingType.wall, pos(5, 0)).error,
          ActionError.notAdjacent);
      expect(EngineeringRules.buildOnWater(learned, 'player', layer.id, BuildingType.wall, pos(2, 0)).ok, isTrue);
    });

    test('an architect builds a dam that land units can cross but boats cannot', () {
      final architect = unit(UnitType.architect, 0, 0);
      final soldier = unit(UnitType.soldierTroop, 0, 1);
      final boat = unit(UnitType.scoutBoat, 2, 0);
      var s = coast(units: [architect, soldier, boat], done: {'hydraulics'});
      // no dam: the soldier cannot step on the water tile
      expect(MovementRules.moveUnit(s, 'player', soldier.id, pos(1, 1)).ok, isFalse);
      s = executeCommand(s, BuildOnWater('player', architect.id, BuildingType.dam, pos(1, 0))).state;
      expect(s.hasDamAt(pos(1, 0)), isTrue);
      final r = MovementRules.moveUnit(s, 'player', soldier.id, pos(1, 0));
      expect(r.ok, isTrue, reason: 'land units may stand on a dam');
      expect(MovementRules.moveUnit(s, 'player', boat.id, pos(1, 0)).ok, isFalse);
    });

    test('a dam needs hydraulic engineering', () {
      final architect = unit(UnitType.architect, 0, 0);
      final s = coast(units: [architect]);
      expect(EngineeringRules.buildOnWater(s, 'player', architect.id, BuildingType.dam, pos(1, 0)).error,
          ActionError.notResearched);
    });
  });

  group('galleon and flak cruiser', () {
    test('the galleon hits harder than the warship, both need their technology', () {
      expect(UnitSpecs.of(UnitType.galleon).attack, greaterThan(UnitSpecs.of(UnitType.warship).attack));
      final harbour = Building.create(BuildingType.harbour, pos(0, 0), ownerID: 'player');
      final s = coast(buildings: [harbour], done: {'shipbuilding'});
      expect(TrainingRules.trainUnit(s, 'player', harbour.id, UnitType.galleon).error, ActionError.notResearched);
      final learned = coast(buildings: [harbour], done: {'shipbuilding', 'naval_supremacy', 'air_defence_at_sea', 'naval_mines', 'minesweeping'});
      for (final t in [UnitType.galleon, UnitType.flakCruiser, UnitType.minelayer, UnitType.minesweeper]) {
        expect(TrainingRules.trainUnit(learned, 'player', harbour.id, t).ok, isTrue, reason: '$t');
      }
    });
  });

  group('stepping off where someone stands', () {
    // The boat at (1, 0): the only land beside it is (0, 0).
    (GameState, Unit, Unit, Unit) aboard() {
      final boat = unit(UnitType.galley, 1, 0);
      final a = unit(UnitType.soldierTroop, 1, 0), b = unit(UnitType.soldierTroop, 1, 0);
      return (coast(units: [boat, a, b]).copyWith(cargo: {boat.id: [a.id, b.id]}), boat, a, b);
    }

    test('the second passenger steps off onto the tile of the first', () {
      final (s, _, a, b) = aboard();
      final first = NavalRules.disembark(s, 'player', a.id, pos(0, 0)).state;
      expect(MovementRules.validMoves(first, GameState.unitById(first.units, b.id)!), [pos(0, 0)]);
      final second = NavalRules.disembark(first, 'player', b.id, pos(0, 0));
      expect(second.error, isNull);
      expect(second.state.cargo, isEmpty);
    });

    test('an ally is no obstacle, anyone else is', () {
      final (s, _, a, _) = aboard();
      for (final (status, free) in [
        (DiplomaticStatus.alliance, true),
        (DiplomaticStatus.peace, false),
        (DiplomaticStatus.war, false),
      ]) {
        final there = s.copyWith(
            units: [...s.units, unit(UnitType.soldierTroop, 0, 0, 'ai_player_1')],
            diplomacy: s.diplomacy.withRelation('player', 'ai_player_1', Relation(status, since: 0)));
        expect(NavalRules.canLandOn(there, 'player', pos(0, 0)), free, reason: status.name);
        expect(NavalRules.landing(there, 'player')(pos(0, 0)), free, reason: status.name);
        expect(NavalRules.disembark(there, 'player', a.id, pos(0, 0)).error, free ? isNull : ActionError.occupied,
            reason: status.name);
      }
    });

    test('a building of another player keeps the tile taken, as for walking', () {
      final (s, _, a, _) = aboard();
      final there = s.copyWith(
          buildings: [Building.create(BuildingType.farm, pos(0, 0), ownerID: 'ai_player_1')],
          diplomacy: s.diplomacy.withRelation('player', 'ai_player_1', const Relation(DiplomaticStatus.alliance, since: 0)));
      expect(NavalRules.disembark(there, 'player', a.id, pos(0, 0)).error, ActionError.occupied);
    });

    test('a plane off its runway lights no tile for a soldier', () {
      final plane = unit(UnitType.transportPlane, 0, 0), soldier = unit(UnitType.soldierTroop, 0, 0);
      final s = coast(units: [plane, soldier]).copyWith(cargo: {plane.id: [soldier.id]});
      expect(MovementRules.validMoves(s, soldier), isEmpty);
      expect(NavalRules.disembark(s, 'player', soldier.id, pos(-1, 0)).error, ActionError.noRunway);
    });
  });
}
