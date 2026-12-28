import 'package:flutter_city_frontend/ui3d/hud/gather_panel_3d.dart';
import 'package:flutter_city_frontend/ui3d/troops/gather.dart';
import 'package:flutter_city_frontend/ui3d/troops/troop.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

void main() {
  test('German names of units in the dative: the adjective and the noun', () {
    for (final (name, dative) in const [
      ('Ritter', 'Rittern'),
      ('Bogenschützen', 'Bogenschützen'),
      ('Soldatentrupps', 'Soldatentrupps'),
      ('Schwere Panzer', 'Schweren Panzern'),
      ('Leichte Panzer', 'Leichten Panzern'),
      ('Ballistische Raketen', 'Ballistischen Raketen'),
      ('Unbemannte U-Boote', 'Unbemannten U-Booten'),
    ]) {
      expect(GatherBar.germanDative(name), dative);
    }
  });

  final map = testMap();

  group('who stands together', () {
    test('every unit at most two steps from the next, and no farther', () {
      final state = world(map, [
        for (var i = 0; i < 6; i++) unitAt(UnitType.soldierTroop, 5 + i * 2, 10, id: 's$i'),
        unitAt(UnitType.soldierTroop, 19, 10, id: 'far'),
      ]);
      final tiles = Gather.together(state, const Position(x: 5, y: 10), 'player');
      expect(tiles.length, 6);
      expect(tiles, isNot(contains(const Position(x: 19, y: 10))));
    });

    test('a diagonal neighbour counts, three steps do not', () {
      final state = world(map, [
        unitAt(UnitType.archer, 10, 10, id: 'a'),
        unitAt(UnitType.archer, 11, 11, id: 'b'),
        unitAt(UnitType.archer, 13, 12, id: 'c'),
      ]);
      expect(Gather.together(state, const Position(x: 10, y: 10), 'player'),
          {const Position(x: 10, y: 10), const Position(x: 11, y: 11)});
    });

    test('civilians, the enemy and units that did everything are not gathered', () {
      final state = world(map, [
        unitAt(UnitType.soldierTroop, 10, 10, id: 'me'),
        unitAt(UnitType.settler, 11, 10, id: 'settler'),
        unitAt(UnitType.soldierTroop, 10, 11, owner: 'ai_player', id: 'enemy'),
        unitAt(UnitType.soldierTroop, 9, 10, id: 'spent').copyWith(actionsLeft: 0),
      ], war: true);
      expect(Gather.together(state, const Position(x: 10, y: 10), 'player'), {const Position(x: 10, y: 10)});
    });

    test('a group is of land units or of ships, never of both', () {
      final sea = testMap(tiles: [water(11, 10), water(12, 10)]);
      final state = world(sea, [
        unitAt(UnitType.soldierTroop, 10, 10, id: 'soldier'),
        unitAt(UnitType.galley, 11, 10, id: 'boat'),
        unitAt(UnitType.galley, 12, 10, id: 'boat2'),
      ]);
      // (a tap on the ship stays a tap on the ship: it boards)
      expect(Gather.together(state, const Position(x: 10, y: 10), 'player'), {const Position(x: 10, y: 10)});
      expect(Gather.together(state, const Position(x: 11, y: 10), 'player', naval: true),
          {const Position(x: 11, y: 10), const Position(x: 12, y: 10)});
      expect(Gather.at(state, const Position(x: 11, y: 10), 'player'), isEmpty);
    });
  });

  group('add all', () {
    final city = Building.create(BuildingType.cityCenter, const Position(x: 11, y: 10), ownerID: 'player');
    final state = world(map, [
      unitAt(UnitType.soldierTroop, 10, 10, id: 'free'),
      unitAt(UnitType.archer, 10, 10, id: 'sent'),
      unitAt(UnitType.soldierTroop, 11, 10, id: 'guard'),
      unitAt(UnitType.knight, 12, 10, id: 'beyond'),
    ], buildings: [city]);

    test('takes everyone but units with an order and city guards', () {
      final tiles = Gather.together(state, const Position(x: 10, y: 10), 'player');
      final ids = {for (final u in Gather.all(state, tiles, 'player', (id) => id == 'sent')) u.id};
      expect(ids, {'free', 'beyond'});
    });

    test('a city that loses its last fighter is named', () {
      final after = state.copyWith(units: [
        for (final u in state.units) u.id == 'guard' ? u.copyWith(position: const Position(x: 12, y: 11)) : u,
      ]);
      expect([for (final c in Gather.citiesLeft(state, after, 'player')) c.id], [city.id]);
      expect(Gather.citiesLeft(state, state, 'player'), isEmpty);
    });
  });

  group('striking together', () {
    const target = Position(x: 14, y: 10);
    Unit enemy() => unitAt(UnitType.commander, 14, 10, owner: 'ai_player', id: 'enemy');

    test('units farther off walk to the target first, then all attack', () {
      final state = world(map, [
        unitAt(UnitType.soldierTroop, 13, 10, id: 'near'),
        unitAt(UnitType.soldierTroop, 12, 10, id: 'mid'),
        unitAt(UnitType.soldierTroop, 3, 3, id: 'away'),
        enemy(),
      ], war: true);
      final units = [for (final id in ['near', 'mid', 'away']) GameState.unitById(state.units, id)!];
      final plan = TroopAttack.approach(state, units, target);
      expect(plan.attackers, ['near', 'mid']);
      expect(plan.moves.keys, ['mid']);
      expect(plan.unreached, 1);
      expect(plan.asked, 3);
      expect(plan.healthAfter, lessThan(plan.healthBefore));

      // What is shown is what the game does.
      final after = applyAll(state, [
        Attack('player', 'near', target),
        plan.moves['mid']!,
        Attack('player', 'mid', target),
      ]);
      expect(GameState.unitById(after.units, 'enemy')!.currentHealth, plan.healthAfter);
      expect(GameState.unitById(after.units, 'away')!.position, const Position(x: 3, y: 3));
    });

    test('nobody walks when those in place are enough, and the rest stays ready', () {
      final weak = enemy();
      final state = world(map, [
        unitAt(UnitType.soldierTroop, 13, 10, id: 'near'),
        unitAt(UnitType.archer, 9, 10, id: 'bow'),
        weak.copyWith(combatCapability: weak.combatCapability!.copyWith(currentHealth: 1)),
      ], war: true);
      final units = [for (final id in ['near', 'bow']) GameState.unitById(state.units, id)!];
      final plan = TroopAttack.approach(state, units, target);
      expect(plan.attackers, ['near']);
      expect(plan.moves, isEmpty);
      expect(plan.unreached, 0);
      expect(plan.asked - plan.attackers.length, 1);
    });

    test('ranged fighters shoot first and stay back, the melee unit comes last', () {
      final state = world(map, [
        unitAt(UnitType.soldierTroop, 13, 10, id: 'blade'),
        unitAt(UnitType.archer, 10, 10, id: 'bow'),
        enemy(),
      ], war: true);
      final units = [for (final id in ['blade', 'bow']) GameState.unitById(state.units, id)!];
      final plan = TroopAttack.approach(state, units, target);
      expect(plan.attackers, ['bow', 'blade']);
      final walk = plan.moves['bow'];
      expect(walk, isNotNull);
      final range = GameState.unitById(state.units, 'bow')!.combatCapability!.attackRange;
      expect(walk!.target.manhattanDistance(target), range);
    });

    test('executing gives each walk right before its attack, and stops when the game refuses', () {
      final state = world(map, [
        unitAt(UnitType.soldierTroop, 12, 10, id: 'mid'),
        enemy(),
      ], war: true);
      final plan = TroopAttack.approach(state, [GameState.unitById(state.units, 'mid')!], target);
      final given = <String>[];
      plan.execute((c) {
        given.add('${c.runtimeType}');
        return ActionResult.fail(state, ActionError.occupied);
      });
      expect(given, ['MoveUnit']);
      expect(plan.sameOutcome(TroopAttack.approach(state, [GameState.unitById(state.units, 'mid')!], target)), isTrue);
    });
  });
}
