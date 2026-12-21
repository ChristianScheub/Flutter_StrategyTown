import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Land for x <= 0, sea for x >= 1.
GameState world(
    {List<Unit> units = const [],
    List<Building> buildings = const [],
    Set<String> done = const {}}) {
  var map = TileMap(seed: 1);
  for (var x = -16; x <= 10; x++) {
    for (var y = -8; y <= 8; y++) {
      map = map.withTile(Tile(
          position: pos(x, y), type: x >= 1 ? TileType.water : TileType.grass));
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
    res = res.add(t, 3000);
  }
  return s.updatePlayerResources('player', res);
}

Unit unit(UnitType t, int x, int y, [String owner = 'player']) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building building(BuildingType t, int x, int y, [String owner = 'player']) =>
    Building.create(t, pos(x, y), ownerID: owner);

void main() {
  setUp(() => GameRng.seed(1));

  group('airfield and training', () {
    test('needs the flight technology', () {
      final architect = unit(UnitType.architect, -3, 0);
      final s = world(units: [architect]);
      expect(
          BuildRules.buildWithUnit(
                  s, 'player', architect.id, BuildingType.airfield)
              .error,
          ActionError.notResearched);
      final s2 = world(units: [architect], done: {'flight'});
      expect(
          BuildRules.buildWithUnit(
                  s2, 'player', architect.id, BuildingType.airfield)
              .ok,
          isTrue);
    });

    test(
        'each aircraft needs its own technology; the plane appears at the airfield',
        () {
      final field = building(BuildingType.airfield, -3, 0);
      var s = world(buildings: [field], done: {'flight'});
      expect(
          TrainingRules.trainUnit(s, 'player', field.id, UnitType.scoutPlane)
              .ok,
          isTrue);
      expect(
          TrainingRules.trainUnit(s, 'player', field.id, UnitType.fighter)
              .error,
          ActionError.notResearched);
      s = world(buildings: [field], done: {'flight', 'fighters'});
      final r =
          TrainingRules.trainUnit(s, 'player', field.id, UnitType.fighter);
      expect(r.ok, isTrue);
      expect(r.state.units.single.position, pos(-3, 0));
      expect(r.state.units.single.isAir, isTrue);
    });

    test('the air techs and radar can be researched now', () {
      for (final id in [
        'radar',
        'flight',
        'fighters',
        'bombers',
        'anti_air',
        'air_transport',
        'paratroopers',
        'maritime_patrol'
      ]) {
        expect(TechTree.standard.byId(id)!.implemented, isTrue, reason: id);
      }
    });
  });

  group('flying', () {
    test('aircraft cross water, mountains and enemy buildings', () {
      final plane = unit(UnitType.fighter, -3, 0);
      final wall = building(BuildingType.wall, -1, 0, 'ai');
      final s = world(units: [plane], buildings: [wall]);
      final r = MovementRules.moveUnit(s, 'player', plane.id, pos(4, 0));
      expect(r.ok, isTrue);
      expect(r.state.units.single.position, pos(4, 0));
      expect(r.state.units.single.actionsLeft, plane.actionsLeft - 7);
      expect(MovementRules.moveUnit(s, 'player', plane.id, pos(5, 3)).error,
          ActionError.outOfRange);
    });

    test('an aircraft shares a tile with a ground unit and a ship', () {
      final plane = unit(UnitType.fighter, -3, 0);
      final enemy = unit(UnitType.soldierTroop, -2, 0, 'ai');
      final ship = unit(UnitType.warship, 3, 0, 'ai');
      final s = world(units: [plane, enemy, ship]);
      expect(
          MovementRules.moveUnit(s, 'player', plane.id, pos(-2, 0)).ok, isTrue);
      expect(
          MovementRules.moveUnit(s, 'player', plane.id, pos(3, 0)).ok, isTrue);
    });

    test('a ground unit walks under an enemy aircraft; aircraft block aircraft',
        () {
      final soldier = unit(UnitType.soldierTroop, -3, 0);
      final plane = unit(UnitType.fighter, -2, 0, 'ai');
      final scout = unit(UnitType.scoutPlane, -5, 0);
      final plane2 = unit(UnitType.fighter, -4, 0, 'ai');
      final s = world(units: [soldier, plane, scout, plane2]);
      expect(MovementRules.moveUnit(s, 'player', soldier.id, pos(-2, 0)).ok,
          isTrue);
      expect(MovementRules.moveUnit(s, 'player', scout.id, pos(-4, 0)).error,
          ActionError.occupied);
    });
  });

  group('combat layers', () {
    test('ground units cannot hit aircraft, fighters and flak cruisers can',
        () {
      final soldier = unit(UnitType.soldierTroop, -3, 0);
      final musketeer = unit(UnitType.musketeer, -3, 1);
      final plane = unit(UnitType.fighter, -2, 0, 'ai');
      final s = world(units: [soldier, musketeer, plane]);
      expect(CombatRules.canAttack(s, soldier, pos(-2, 0)), isFalse);
      expect(
          CombatRules.attack(s, 'player', soldier.id, pos(-2, 0)).ok, isFalse);
      expect(CombatRules.canAttack(s, musketeer, pos(-2, 0)), isFalse);
      final own = unit(UnitType.fighter, -3, 2);
      final s2 = world(units: [own, plane.copyWith(position: pos(-3, 3))]);
      expect(CombatRules.canAttack(s2, own, pos(-3, 3)), isTrue);
      final cruiser = unit(UnitType.flakCruiser, 2, 0);
      final s3 = world(units: [cruiser, plane.copyWith(position: pos(3, 0))]);
      expect(CombatRules.canAttack(s3, cruiser, pos(3, 0)), isTrue);
    });

    test('fighters hit aircraft twice as hard as other units', () {
      final fighter = unit(UnitType.fighter, -3, 0);
      final plane = unit(UnitType.fighter, -2, 0, 'ai');
      final soldier = unit(UnitType.soldierTroop, -3, 1, 'ai');
      final s = world(units: [fighter, plane, soldier]);
      final vsAir =
          CombatRules.attack(s, 'player', fighter.id, pos(-2, 0)).state;
      final vsGround =
          CombatRules.attack(s, 'player', fighter.id, pos(-3, 1)).state;
      final airLoss = plane.maxHealth -
          vsAir.units.firstWhere((u) => u.id == plane.id).currentHealth;
      final groundLoss = soldier.maxHealth -
          vsGround.units.firstWhere((u) => u.id == soldier.id).currentHealth;
      expect(airLoss, greaterThan(groundLoss));
    });

    test(
        'with a plane and a soldier on one tile, a fighter picks the plane, a bomber the soldier',
        () {
      final fighter = unit(UnitType.fighter, -3, 0);
      final bomber = unit(UnitType.bomber, -3, 1);
      final plane = unit(UnitType.fighter, -2, 0, 'ai');
      final soldier = unit(UnitType.soldierTroop, -2, 0, 'ai');
      final s = world(units: [fighter, bomber, plane, soldier]);
      expect(CombatRules.targetAt(s, fighter, pos(-2, 0))!.id, plane.id);
      expect(CombatRules.targetAt(s, bomber, pos(-2, 0))!.id, soldier.id);
    });

    test(
        'bombers wreck buildings and never capture, fighters cannot touch them',
        () {
      final bomber = unit(UnitType.bomber, -3, 0);
      final fighter = unit(UnitType.fighter, -3, 1);
      final barracks = building(BuildingType.barracks, -2, 0, 'ai');
      final barracks2 = building(BuildingType.barracks, -2, 1, 'ai');
      final s =
          world(units: [bomber, fighter], buildings: [barracks, barracks2]);
      final r = CombatRules.attack(s, 'player', bomber.id, pos(-2, 0));
      expect(r.ok, isTrue);
      final hit = r.state.buildings.firstWhere((b) => b.id == barracks.id);
      expect(hit.ownerID, 'ai');
      expect(hit.currentHealth, lessThan(barracks.currentHealth));
      expect(CombatRules.canAttack(s, fighter, pos(-2, 1)), isFalse);
    });

    test('the patrol bomber is strong against ships, weak against land units',
        () {
      final patrol = unit(UnitType.patrolBomber, 0, 0);
      final ship = unit(UnitType.warship, 1, 0, 'ai');
      final soldier = unit(UnitType.soldierTroop, -1, 0, 'ai');
      final s = world(units: [patrol, ship, soldier]);
      final vsShip =
          CombatRules.attack(s, 'player', patrol.id, pos(1, 0)).state;
      final vsLand =
          CombatRules.attack(s, 'player', patrol.id, pos(-1, 0)).state;
      final shipLoss = ship.maxHealth -
          vsShip.units.firstWhere((u) => u.id == ship.id).currentHealth;
      final landLoss = soldier.maxHealth -
          vsLand.units.firstWhere((u) => u.id == soldier.id).currentHealth;
      expect(shipLoss, greaterThan(landLoss * 2));
    });
  });

  group('flak', () {
    test('a flak tower shoots at aircraft only, an ordinary tower never does',
        () {
      final flak = building(BuildingType.flakTower, -3, 0, 'ai');
      final plane = unit(UnitType.fighter, -1, 0);
      final soldier = unit(UnitType.soldierTroop, -2, 0);
      var s = world(units: [plane, soldier], buildings: [flak]);
      final after = (flak as FlakTower).performAutoAttack(s);
      expect(after.units.firstWhere((u) => u.id == plane.id).currentHealth,
          lessThan(plane.maxHealth));
      expect(after.units.firstWhere((u) => u.id == soldier.id).currentHealth,
          soldier.maxHealth);

      final tower =
          building(BuildingType.defensiveTower, -3, 0, 'ai') as DefensiveTower;
      final s2 = world(
          units: [plane.copyWith(position: pos(-2, 0))], buildings: [tower]);
      final unhurt = tower.performAutoAttack(s2);
      expect(unhurt.units.single.currentHealth, plane.maxHealth);
    });

    test('flak needs the anti-air technology', () {
      final architect = unit(UnitType.architect, -3, 0);
      final s = world(units: [architect], done: {'anti_air'});
      expect(
          BuildRules.buildWithUnit(
                  s, 'player', architect.id, BuildingType.flakTower)
              .ok,
          isTrue);
      expect(
          BuildRules.buildWithUnit(world(units: [architect]), 'player',
                  architect.id, BuildingType.flakTower)
              .ok,
          isFalse);
    });
  });

  group('fuel', () {
    test(
        'an aircraft out of fuel range is damaged at the end of a round, then falls',
        () {
      final field = building(BuildingType.airfield, -10, 0);
      final far = unit(UnitType.fighter, 0, 0); // 10 tiles away, range 8
      final near = unit(UnitType.fighter, -4, 0);
      var s = world(units: [far, near], buildings: [field]);
      s = s.nextTurn();
      final hurt = s.units.firstWhere((u) => u.id == far.id);
      expect(hurt.currentHealth, lessThan(far.maxHealth));
      expect(s.units.firstWhere((u) => u.id == near.id).currentHealth,
          near.maxHealth);
      s = s.nextTurn();
      expect(s.units.any((u) => u.id == far.id), isFalse);
    });

    test('with no airfield at all the aircraft is lost within two rounds', () {
      final plane = unit(UnitType.bomber, 0, 0);
      var s = world(units: [plane]);
      s = s.nextTurn().nextTurn();
      expect(s.units, isEmpty);
    });

    test('aircraft on the airfield are repaired', () {
      final field = building(BuildingType.airfield, -3, 0);
      final plane = unit(UnitType.fighter, -3, 0);
      final hurt = plane.copyWith(
          combatCapability:
              plane.combatCapability!.copyWith(currentHealth: 10));
      var s = world(units: [hurt], buildings: [field]).nextTurn();
      expect(s.units.single.currentHealth, plane.maxHealth);
    });
  });

  group('air transport', () {
    test('land units board a transport plane and ride along', () {
      final plane = unit(UnitType.transportPlane, -3, 0);
      final soldier = unit(UnitType.soldierTroop, -4, 0);
      var s = world(
          units: [plane, soldier],
          buildings: [building(BuildingType.airfield, -3, 0)]);
      s = executeCommand(s, Embark('player', soldier.id, plane.id)).state;
      expect(s.isEmbarked(soldier.id), isTrue);
      s = executeCommand(s, MoveUnit('player', plane.id, pos(-3, 5))).state;
      expect(
          s.units.firstWhere((u) => u.id == soldier.id).position, pos(-3, 5));
    });

    test('a paratrooper jumps four tiles, a soldier only one', () {
      final plane = unit(UnitType.transportPlane, -3, 0);
      final para = unit(UnitType.paratrooper, -4, 0);
      final soldier = unit(UnitType.soldierTroop, -2, 0);
      var s = world(
          units: [plane, para, soldier],
          buildings: [building(BuildingType.airfield, -3, 0)]);
      s = executeCommand(s, Embark('player', para.id, plane.id)).state;
      s = executeCommand(s, Embark('player', soldier.id, plane.id)).state;
      expect(NavalRules.disembark(s, 'player', soldier.id, pos(-3, 3)).ok,
          isFalse);
      final jump = NavalRules.disembark(s, 'player', para.id, pos(-3, 3));
      expect(jump.ok, isTrue);
      expect(jump.state.units.firstWhere((u) => u.id == para.id).position,
          pos(-3, 3));
    });

    test('a plane shot down loses its passengers', () {
      final plane = unit(UnitType.transportPlane, -3, 0);
      final soldier = unit(UnitType.soldierTroop, -4, 0);
      var s = world(
          units: [plane, soldier],
          buildings: [building(BuildingType.airfield, -3, 0)]);
      s = executeCommand(s, Embark('player', soldier.id, plane.id)).state;
      s = s
          .copyWith(units: s.units.where((u) => u.id != plane.id).toList())
          .cleanedCargo();
      expect(s.units.any((u) => u.id == soldier.id), isFalse);
    });
  });

  group('save, load and the command interface', () {
    test('aircraft, cargo, mines and airfields survive a save and load', () {
      final field = building(BuildingType.airfield, -3, 0);
      final flak = building(BuildingType.flakTower, -5, 0, 'ai');
      final plane = unit(UnitType.transportPlane, -3, 0);
      final soldier = unit(UnitType.soldierTroop, -4, 0);
      final fighter = unit(UnitType.fighter, -3, 1);
      final scout = unit(UnitType.scoutPlane, -3, 2);
      final boat = unit(UnitType.minelayer, 3, 0);
      var s = world(
          units: [plane, soldier, fighter, scout, boat],
          buildings: [field, flak]);
      s = executeCommand(s, Embark('player', soldier.id, plane.id)).state;
      s = executeCommand(s, LayMine('player', boat.id)).state;
      s = s.copyWith(aiLevels: {'ai_player_1': 'easy'});

      final loaded = GameState.fromJson(
          jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect(
          loaded.units.map((u) => u.type).toSet(),
          containsAll([
            UnitType.transportPlane,
            UnitType.fighter,
            UnitType.scoutPlane,
            UnitType.minelayer
          ]));
      expect(loaded.units.firstWhere((u) => u.id == fighter.id).currentHealth,
          fighter.currentHealth);
      expect(loaded.buildings.map((b) => b.type),
          containsAll([BuildingType.airfield, BuildingType.flakTower]));
      expect(loaded.cargo, s.cargo);
      expect(loaded.isEmbarked(soldier.id), isTrue);
      expect(loaded.mines, s.mines);
      expect(loaded.aiLevels, {'ai_player_1': 'easy'});
      // And it plays on: the plane flies, its passenger comes along.
      final r =
          executeCommand(loaded, MoveUnit('player', plane.id, pos(-3, 5)));
      expect(r.ok, isTrue);
      expect(r.state.units.firstWhere((u) => u.id == soldier.id).position,
          pos(-3, 5));
    });

    test(
        'the new buildings and units go through the command interface (REST) as JSON',
        () {
      for (final cmd in <GameCommand>[
        BuildAt('player', BuildingType.airfield, pos(-3, 0)),
        BuildAt('player', BuildingType.flakTower, pos(-3, 1)),
        TrainUnit('player', 'b1', UnitType.paratrooper),
        TrainUnit('player', 'b1', UnitType.patrolBomber),
        Attack('player', 'u1', pos(1, 1)),
        Embark('player', 'u1', 'plane'),
        Disembark('player', 'u1', pos(2, 3)),
      ]) {
        final back = CommandCodec.fromJson(CommandCodec.toJson(cmd));
        expect(back.runtimeType, cmd.runtimeType);
        expect(CommandCodec.toJson(back), CommandCodec.toJson(cmd));
      }
    });
  });
}
