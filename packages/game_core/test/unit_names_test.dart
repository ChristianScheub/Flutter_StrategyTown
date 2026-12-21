import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The display names of the unit types (arsenal concept, D-35, stage 0 PR 0.5): `UnitSpec.name` is the text the screens
/// show; no rule reads it. Three names change so that the ladders read in the lists (the ids, the saves and the
/// determinism check are unchanged).
void main() {
  group('display names', () {
    test('every display name is unique and not empty', () {
      final names = [for (final t in UnitType.values) UnitSpecs.of(t).name];
      expect(names.every((n) => n.trim().isNotEmpty), isTrue);
      expect(names.toSet(), hasLength(names.length), reason: 'two types show the same name');
      expect({for (final n in names) n.toLowerCase()}, hasLength(names.length), reason: 'two names differ only in case');
    });

    test('the three renames of D-35: Battleship, Propeller Fighter and Propeller Bomber', () {
      expect(UnitSpecs.of(UnitType.galleon).name, 'Battleship');
      expect(UnitSpecs.of(UnitType.fighter).name, 'Propeller Fighter');
      expect(UnitSpecs.of(UnitType.bomber).name, 'Propeller Bomber');
    });

    test('no other display name changed', () {
      const unchanged = {
        UnitType.settler: 'Settler', UnitType.farmer: 'Farmer', UnitType.lumberjack: 'Lumberjack', UnitType.miner: 'Miner',
        UnitType.commander: 'Commander', UnitType.knight: 'Knight', UnitType.soldierTroop: 'Soldier Troop',
        UnitType.archer: 'Archer', UnitType.rider: 'Rider', UnitType.mercenary: 'Mercenary', UnitType.ram: 'Battering Ram',
        UnitType.musketeer: 'Musketeer', UnitType.dragoon: 'Dragoon', UnitType.cannon: 'Cannon', UnitType.tank: 'Tank',
        UnitType.scoutBoat: 'Scout Boat', UnitType.fishingBoat: 'Fishing Boat', UnitType.warship: 'Warship',
        UnitType.cruiser: 'Cruiser', UnitType.minelayer: 'Minelayer', UnitType.minesweeper: 'Minesweeper',
        UnitType.flakCruiser: 'Flak Cruiser', UnitType.scoutPlane: 'Scout Plane', UnitType.transportPlane: 'Transport Plane',
        UnitType.patrolBomber: 'Maritime Patrol Bomber', UnitType.paratrooper: 'Paratrooper', UnitType.architect: 'Architect',
        UnitType.virtualTower: 'Virtual Tower',
      };
      unchanged.forEach((type, name) => expect(UnitSpecs.of(type).name, name, reason: type.name));
      expect(unchanged.length + 3, 31, reason: 'the 31 types of before the arsenal concept; the units of the stages have their own names below');
      expect(UnitType.values.take(31).toSet(), {...unchanged.keys, UnitType.galleon, UnitType.fighter, UnitType.bomber});
    });
  });

  group('the units of the stages', () {
    test('the display names of the six units that stage 1 adds', () {
      const names = {
        UnitType.pikeman: 'Pikeman', UnitType.machineGunTeam: 'Machine-gun Team', UnitType.antiTankGun: 'Anti-tank Gun',
        UnitType.tankDestroyer: 'Tank Destroyer', UnitType.mobileFlak: 'Mobile Flak', UnitType.attackHelicopter: 'Attack Helicopter',
      };
      names.forEach((type, name) => expect(UnitSpecs.of(type).name, name, reason: type.name));
      expect(UnitType.values.skip(31).take(6).toSet(), names.keys.toSet());
    });

    test('the display names of the two units that stage 2 adds', () {
      const names = {UnitType.submarine: 'Submarine', UnitType.destroyer: 'Destroyer'};
      names.forEach((type, name) => expect(UnitSpecs.of(type).name, name, reason: type.name));
      expect(UnitType.values.skip(37).take(2).toSet(), names.keys.toSet());
    });
  });

  group('ids and saves are unchanged', () {
    test('every UnitType id and save name is the one of before the renames (units are saved by name, Q-09)', () {
      expect(UnitType.values.take(31).map((t) => t.name).toList(), [
        'settler', 'farmer', 'lumberjack', 'miner', 'commander', 'knight', 'soldierTroop', 'archer', 'rider', 'mercenary',
        'ram', 'musketeer', 'dragoon', 'cannon', 'tank', 'scoutBoat', 'fishingBoat', 'warship', 'cruiser', 'minelayer',
        'minesweeper', 'galleon', 'flakCruiser', 'scoutPlane', 'fighter', 'bomber', 'transportPlane', 'patrolBomber',
        'paratrooper', 'architect', 'virtualTower',
      ]);
      for (final t in [UnitType.galleon, UnitType.fighter, UnitType.bomber]) {
        final json = UnitFactory.createUnit(t, const Position(x: 0, y: 0), ownerID: 'p').toJson();
        expect(json['type'], t.name);
        expect(UnitFactory.fromJson(json).type, t);
      }
    });

    test('a display name is in no saved text', () {
      for (final t in UnitType.values.where((t) => t != UnitType.virtualTower)) {
        final text = jsonEncode(UnitFactory.createUnit(t, const Position(x: 0, y: 0), ownerID: 'p').toJson());
        expect(text, isNot(contains(UnitSpecs.of(t).name)), reason: t.name);
      }
    });

    test('the checksum of a state with the three units is the one of before the renames', () {
      GameRng.seed(1);
      final s = GameState.empty().copyWith(
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        units: [
          for (final t in [UnitType.galleon, UnitType.fighter, UnitType.bomber, UnitType.tank])
            UnitFactory.createUnit(t, const Position(x: 3, y: 4), ownerID: 'player'),
        ],
        buildings: [Building.create(BuildingType.cityCenter, const Position(x: 0, y: 0), ownerID: 'player')],
        turn: 7,
      );
      // Worked out by the code of `main` before the three names changed.
      expect(GameRecorder.checksum(s), 992863634);
    });
  });
}
