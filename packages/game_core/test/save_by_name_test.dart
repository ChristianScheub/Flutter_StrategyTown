import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Q-09 of the arsenal concept (stage 0, PR 0.3e): `UnitType` and `BuildingType` are saved **by name**, never by index. The
/// concept appends new values to both enums in the order of its stages; saves of games stay valid only because of this (and
/// there are no old saves to keep, D-17: the point is that a value's place in the enum never matters, and that a name that
/// is not there is an error, not another type).

Position pos(int x, int y) => Position(x: x, y: y);

void main() {
  group('units', () {
    test(
        'a unit is saved with the name of its type, and read back by that name',
        () {
      for (final type
          in UnitType.values.where((t) => t != UnitType.virtualTower)) {
        final unit = UnitFactory.createUnit(type, pos(3, 4), ownerID: 'p');
        final json = unit.toJson();
        expect(json['type'], type.name,
            reason: 'saved as the name, not ${type.index}');
        expect(UnitFactory.fromJson(json).type, type, reason: type.name);
      }
    });

    test('the stored text of a unit does not hold the index of its type', () {
      // The type that has an index of 5 reads back as itself even when the stored number is something else.
      final knight =
          UnitFactory.createUnit(UnitType.knight, pos(0, 0), ownerID: 'p')
              .toJson();
      expect(knight['type'], isA<String>());
      final changed = {...knight, 'index': 99, 'typeIndex': 99};
      expect(UnitFactory.fromJson(changed).type, UnitType.knight);
    });

    test(
        'a name that is not a unit type throws instead of being read as another type',
        () {
      final json =
          UnitFactory.createUnit(UnitType.knight, pos(0, 0), ownerID: 'p')
              .toJson();
      expect(() => UnitFactory.fromJson({...json, 'type': 'noSuchUnit'}),
          throwsA(anything));
      expect(
          () => UnitFactory.fromJson({...json, 'type': 5}), throwsA(anything),
          reason: 'an index is not a name');
    });

    test(
        'the names of the 31 unit types of before the arsenal concept, in the order of the enum, are the save names of today, and the new types are appended',
        () {
      expect(UnitType.values.take(31).map((t) => t.name).toList(), [
        'settler',
        'farmer',
        'lumberjack',
        'miner',
        'commander',
        'knight',
        'soldierTroop',
        'archer',
        'rider',
        'mercenary',
        'ram',
        'musketeer',
        'dragoon',
        'cannon',
        'tank',
        'scoutBoat',
        'fishingBoat',
        'warship',
        'cruiser',
        'minelayer',
        'minesweeper',
        'galleon',
        'flakCruiser',
        'scoutPlane',
        'fighter',
        'bomber',
        'transportPlane',
        'patrolBomber',
        'paratrooper',
        'architect',
        'virtualTower',
      ]);
      // Appended in the order of the stages that add them (stage 1, stage 2).
      expect(UnitType.values.skip(31).map((t) => t.name).toList(), [
        'pikeman',
        'machineGunTeam',
        'antiTankGun',
        'tankDestroyer',
        'mobileFlak',
        'attackHelicopter',
        'submarine',
        'destroyer',
        'stealthFighter',
        'stealthBomber',
        'specialForces',
        'nuclearSubmarine',
        'awacs',
        'mobileRadar',
        'heavyTank',
        'rocketLauncher',
        'lightTank',
        'mechanizedInfantry',
        'selfPropelledGun',
        'marines',
        'carrier',
        'legionary',
        'warElephant',
        'catapult',
        'galley',
        'partisan',
        'motorizedInfantry',
        'armouredCar',
        'howitzer',
        'gasArtillery',
        'airship',
        'jetFighter',
        'jetBomber',
        'heavyBomber',
        'strikeFighter',
        'aswHelicopter',
        'transportHelicopter'
      ]);
    });
  });

  group('buildings', () {
    test(
        'a building is saved with the name of its type, and read back by that name',
        () {
      for (final type in BuildingType.values) {
        final building = Building.create(type, pos(3, 4), ownerID: 'p');
        final json = building.toJson();
        expect(json['type'], type.name,
            reason: 'saved as the name, not ${type.index}');
        expect(GameState.buildingFromJson(json).type, type, reason: type.name);
      }
    });

    test(
        'a name that is not a building type throws instead of being read as another type',
        () {
      final json =
          Building.create(BuildingType.barracks, pos(0, 0), ownerID: 'p')
              .toJson();
      expect(
          () => GameState.buildingFromJson({...json, 'type': 'noSuchBuilding'}),
          throwsA(anything));
      expect(() => GameState.buildingFromJson({...json, 'type': 3}),
          throwsA(anything),
          reason: 'an index is not a name');
    });

    test(
        'the names of the 24 building types of before the arsenal concept, in the order of the enum, are the save names of today, and the new types are appended',
        () {
      expect(BuildingType.values.take(24).map((t) => t.name).toList(), [
        'cityCenter',
        'farm',
        'mine',
        'lumberCamp',
        'warehouse',
        'barracks',
        'defensiveTower',
        'library',
        'university',
        'sawmill',
        'mill',
        'masonsLodge',
        'market',
        'fortress',
        'harbour',
        'dam',
        'wall',
        'airfield',
        'flakTower',
        'housing',
        'greatLibrary',
        'arena',
        'granary',
        'lighthouse',
      ]);
      // Appended in the order of the stages that add them (stage 4: the data centre; the later stages append theirs).
      expect(BuildingType.values.skip(24).map((t) => t.name).take(1).toList(),
          ['dataCentre']);
    });
  });

  test(
      'a whole game state survives a save and a load with a unit and a building of every type',
      () {
    final units = [
      for (final t in UnitType.values.where((t) => t != UnitType.virtualTower))
        UnitFactory.createUnit(t, pos(1, 1), ownerID: 'p'),
    ];
    final buildings = [
      for (final t in BuildingType.values)
        Building.create(t, pos(2, 2), ownerID: 'p')
    ];
    final state =
        GameState.empty().copyWith(units: units, buildings: buildings);
    final back = GameState.fromJson(state.toJson());
    expect(back.units.map((u) => u.type).toList(),
        units.map((u) => u.type).toList());
    expect(back.buildings.map((b) => b.type).toList(),
        buildings.map((b) => b.type).toList());
  });
}
