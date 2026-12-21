import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../tool/counter_matrix.dart';

/// The unit list of `tool/counter_matrix.dart` (arsenal concept, stage 0, PR 0.3e): the unit list with the prices of the
/// trainers and the output format. The passes of PR 1.0 are in `counter_matrix_test.dart`.

void main() {
  group('the unit list', () {
    final rows = unitRows();
    UnitRow row(UnitType t) => rows.singleWhere((r) => r.type == t);

    test('holds the armed unit types, in the order of the enum, without the commander and the virtual tower', () {
      expect(rows.map((r) => r.type.name), [
        'knight', 'soldierTroop', 'archer', 'rider', 'mercenary', 'ram', 'musketeer', 'dragoon', 'cannon', 'tank',
        'warship', 'cruiser', 'galleon', 'flakCruiser', 'fighter', 'bomber', 'patrolBomber', 'paratrooper',
        // appended by stage 1
        'pikeman', 'machineGunTeam', 'antiTankGun', 'tankDestroyer', 'mobileFlak', 'attackHelicopter',
        // appended by stage 2
        'submarine', 'destroyer',
        'stealthFighter', 'stealthBomber', 'specialForces', 'nuclearSubmarine',
        // appended by stage 12
        'heavyTank', 'rocketLauncher', 'lightTank', 'mechanizedInfantry', 'selfPropelledGun', 'marines', 'carrier',
        'legionary', 'warElephant', 'catapult', 'galley', 'partisan', 'motorizedInfantry', 'armouredCar', 'howitzer', 'gasArtillery', 'airship',
        'combatDrone', 'seaDrone', 'unmannedSubmarine', 'droneSwarm',
        'v2Rocket', 'cruiseMissile', 'ballisticMissile',
        'jetFighter', 'jetBomber', 'heavyBomber', 'strikeFighter', 'aswHelicopter',
        'icbm', 'missileSubmarine', 'mainBattleTank', 'samLauncher',
      ]);
      expect(rows.map((r) => r.type), isNot(contains(UnitType.commander)));
      expect(rows.map((r) => r.type), isNot(contains(UnitType.virtualTower)));
    });

    test('an armed type has a role other than none (the same definition as the roster test)', () {
      for (final r in rows) {
        expect(r.role, isNot(CombatRole.none), reason: r.type.name);
        expect(r.role, UnitSpecs.of(r.type).role, reason: r.type.name);
      }
    });

    test('the stats are those of the unit that is made (the hand-written knight, soldier troop and archer included)', () {
      expect((row(UnitType.tank).attack, row(UnitType.tank).defense, row(UnitType.tank).health), (24, 12, 160));
      expect((row(UnitType.musketeer).attack, row(UnitType.musketeer).range), (14, 2));
      expect(row(UnitType.knight).attack, 15, reason: 'the spec row of the knight says 0: the unit made has 15');
      expect(row(UnitType.soldierTroop).attack, 10);
      expect(row(UnitType.archer).attack, 12);
      expect(row(UnitType.archer).range, 3);
      expect(row(UnitType.fighter).domain, UnitDomain.air);
      expect(row(UnitType.galleon).domain, UnitDomain.water);
    });

    test('the price is the price of the trainer: the tank 200 food and 160 iron, the knight from barracks level 3', () {
      final tank = row(UnitType.tank);
      expect(tank.trainer, 'barracks');
      expect(tank.price[ResourceType.food], 200);
      expect(tank.price[ResourceType.iron], 160);
      expect(tank.cost, 360);
      expect(row(UnitType.warship).trainer, 'harbour');
      expect(row(UnitType.warship).cost, 100 + 150 + 60);
      expect(row(UnitType.fighter).trainer, 'airfield');
      expect(row(UnitType.mercenary).trainer, 'cityCenter');
      expect(row(UnitType.knight).trainer, 'barracks3', reason: 'listed from barracks level 3');
      for (final r in rows) {
        expect(r.cost, greaterThan(0), reason: r.type.name);
      }
    });

    test('a list limited to some names holds only those', () {
      expect(unitRows(only: {'tank', 'fighter', 'settler'}).map((r) => r.type.name), ['tank', 'fighter']);
    });
  });

  group('the output', () {
    test('the JSON has the fields of the table, one object per type', () {
      final json = jsonDecode(jsonEncode(unitRows(only: {'tank'}).single.toJson())) as Map<String, dynamic>;
      expect(json.keys, containsAll(['type', 'role', 'domain', 'attack', 'defense', 'health', 'range', 'actions', 'trainer', 'price', 'cost']));
      expect(json['type'], 'tank');
      expect(json['role'], 'armour');
      expect(json['price'], {'iron': 160, 'food': 200});
    });

    test('the table has a line per type, a header and a separator', () {
      final text = renderTable(unitRows());
      expect(text.split('\n'), hasLength(30 + 7 + 5 + 5 + 4 + 3 + 2 + 5 + 2 + 2));
      expect(text.split('\n').first, startsWith('| type'));
      expect(text, contains('| tank'));
    });

    test('price reporting succeeds and invalid inputs return 64', () {
      expect(passes.keys, containsAll(['engagement', 'reach', 'all']));
      expect(run(const ['--prices']), 0);
      expect(run(const ['--pass', 'nonsense']), 64);
      expect(run(const ['--format', 'xml']), 64);
      expect(run(const ['--types', 'nonsense']), 64);
      expect(run(const ['--help']), 0);
    });
  });
}
