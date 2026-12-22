import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/auto_harvest/march_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_travel_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';
import 'travel_test.dart' show Game;

void main() {
  List<Unit> squad(UnitType type, int n, int x, int y, String prefix, {String owner = 'player'}) =>
      [for (var i = 0; i < n; i++) unitAt(type, x, y, owner: owner, id: '$prefix$i')];

  for (final stride in [1, 2]) {
    test('mixed march, travel estimate and harvest path at stride $stride', () {
      const goal = Position(x: 2, y: 16);
      final worker = unitAt(UnitType.lumberjack, 2, 2, id: 'worker');
      final units = [...squad(UnitType.rider, 2, 2, 2, 'r'), ...squad(UnitType.musketeer, 2, 2, 2, 'm')];
      final start = world(testMap(tiles: [forest(2, 16, 200)]), [...units, worker]).copyWith(research: {
        if (stride == 2) 'player': const PlayerResearch(completed: {'exoskeletons'}),
      });
      final work = AutoHarvestService.planTurn(start, 'player', {'worker': const AutoOrder(ResourceType.wood)});
      expect((work.commands.single as MoveUnit).target, Position(x: 2, y: 2 + worker.actionsLeft * stride));
      final speed = units.last.maxActions * stride;
      expect(AutoTravelService.estimate(start, units.last, goal).turns, (14 / speed).ceil());
      final game = Game(start);
      expect(game.runner.setMarch([for (final u in units) u.id], goal).units, 4);
      for (final u in units) {
        expect(game.unit(u.id).position, Position(x: 2, y: 2 + speed));
      }
    });
  }

  test('riders and musketeers march together at the pace of the musketeers and arrive together', () {
    final units = [...squad(UnitType.rider, 3, 2, 2, 'r'), ...squad(UnitType.musketeer, 2, 2, 2, 'm')];
    final g = Game(world(testMap(), units));
    const goal = Position(x: 2, y: 16);
    final start = g.runner.setMarch([for (final u in units) u.id], goal);
    expect(start.group, isNotNull);
    expect(start.units, 5);
    var turns = 1;
    while (g.runner.marches.isNotEmpty && turns < 20) {
      final at = {for (final u in units) g.unit(u.id).position};
      expect(at, hasLength(1), reason: 'turn $turns: they stay together');
      g.endTurn();
      turns++;
    }
    for (final u in units) {
      expect(g.unit(u.id).position, goal);
    }
    // 14 tiles at the musketeers' 2 a turn.
    expect(turns, 7);
    expect(g.given, everyElement(isA<MoveUnit>()));
    expect(g.told.where((n) => n.kind == AutoNoticeKind.arrived).map((n) => n.text),
        ['3 Riders + 2 Musketeers arrived at (2, 16)']);
  });

  test('a large march counts once against the units planned per turn', () {
    final units = squad(UnitType.soldierTroop, AutoHarvestService.maxUnitsPerTurn + 30, 3, 3, 's');
    final g = Game(world(testMap(), units));
    g.runner.setMarch([for (final u in units) u.id], const Position(x: 3, y: 20));
    g.endTurn();
    for (final u in units) {
      expect(g.unit(u.id).position, const Position(x: 3, y: 7), reason: 'every one of them walked both turns');
    }
  });

  test('an enemy in reach stops the whole march; "Go on" walks on past it', () {
    final units = squad(UnitType.rider, 4, 5, 5, 'r');
    final enemy = unitAt(UnitType.musketeer, 8, 5, owner: 'ai_player', id: 'e');
    final g = Game(world(testMap(), [...units, enemy], war: true));
    final group = g.runner.setMarch([for (final u in units) u.id], const Position(x: 5, y: 20)).group!;
    final stop = g.runner.stopOf(group);
    expect(stop, isNotNull);
    expect(stop!.enemyIds, {'e'});
    expect(stop.reason, '1 Musketeer came in reach at (8, 5)');
    expect(g.given, isEmpty, reason: 'nobody moved and nobody attacked');
    expect(g.told.single.text, startsWith('March stopped: 4 Riders'));

    g.runner.goOn(group);
    expect(g.runner.stopOf(group), isNull);
    expect({for (final u in units) g.unit(u.id).position}, hasLength(1));
    expect(g.unit('r0').position, isNot(const Position(x: 5, y: 5)));
    expect(g.given, everyElement(isA<MoveUnit>()));
  });

  test('a march does not end a step where an enemy could strike, and then asks', () {
    final units = squad(UnitType.rider, 2, 2, 8, 'r');
    final enemy = unitAt(UnitType.musketeer, 12, 8, owner: 'ai_player', id: 'e');
    final g = Game(world(testMap(), [...units, enemy], war: true));
    final group = g.runner.setMarch(['r0', 'r1'], const Position(x: 22, y: 8)).group!;
    for (final u in units) {
      final p = g.unit(u.id).position;
      expect(MarchService.canHit(enemy, p), isFalse, reason: 'stopped short at $p');
    }
    expect(g.runner.stopOf(group), isNull);
    for (var turn = 0; turn < 3 && g.runner.stopOf(group) == null; turn++) {
      g.endTurn();
      for (final u in units) {
        expect(MarchService.canHit(enemy, g.unit(u.id).position), isFalse);
      }
    }
    expect(g.runner.stopOf(group), isNotNull, reason: 'the enemy came in reach: the player decides');
    expect(g.given, everyElement(isA<MoveUnit>()));
  });

  test('"Stay" ends the march; the units stay where they are', () {
    final units = squad(UnitType.rider, 2, 5, 5, 'r');
    final g = Game(world(testMap(), [...units, unitAt(UnitType.musketeer, 7, 5, owner: 'ai_player', id: 'e')],
        war: true));
    final group = g.runner.setMarch(['r0', 'r1'], const Position(x: 5, y: 20)).group!;
    expect(g.runner.stopOf(group), isNotNull);
    g.runner.cancelMarch(group);
    expect(g.runner.marches, isEmpty);
    expect(g.runner.stops, isEmpty);
    g.endTurn();
    expect(g.unit('r0').position, const Position(x: 5, y: 5));
  });

  test('a march onto an enemy city ends on the free tile next to it', () {
    final units = squad(UnitType.rider, 2, 2, 2, 'r');
    final city = Building.create(BuildingType.cityCenter, const Position(x: 12, y: 12), ownerID: 'ai_player');
    final g = Game(world(testMap(), units, buildings: [city]));
    final start = g.runner.setMarch(['r0', 'r1'], const Position(x: 12, y: 12));
    expect(start.destination, isNotNull);
    expect(start.destination, isNot(const Position(x: 12, y: 12)));
    expect((start.destination!.x - 12).abs() <= 1 && (start.destination!.y - 12).abs() <= 1, isTrue);
  });

  test('units commanded by hand leave the march with one message for the march', () {
    final units = squad(UnitType.rider, 3, 5, 5, 'r');
    // Stopped by an enemy in reach: nobody has moved yet.
    final g = Game(world(testMap(), [...units, unitAt(UnitType.musketeer, 8, 5, owner: 'ai_player', id: 'e')],
        war: true));
    final group = g.runner.setMarch(['r0', 'r1', 'r2'], const Position(x: 5, y: 22)).group!;
    g.told.clear();
    final r0 = g.unit('r0');
    g.set(executeCommand(g.state, MoveUnit('player', 'r0', Position(x: r0.position.x - 1, y: r0.position.y))).state);
    expect(g.told.map((n) => n.text), ['March: 1 commanded by hand; 2 march on']);
    expect(g.runner.marches[group], ['r1', 'r2']);
  });

  test('marching the same units again forgets the old march and its stop', () {
    final units = squad(UnitType.rider, 4, 5, 5, 'r');
    final enemy = unitAt(UnitType.musketeer, 8, 5, owner: 'ai_player', id: 'e');
    final g = Game(world(testMap(), [...units, enemy], war: true));
    final ids = [for (final u in units) u.id];
    final seen = <String>{};
    for (var i = 0; i < 5; i++) {
      final group = g.runner.setMarch(ids, const Position(x: 5, y: 20)).group!;
      expect(seen.add(group), isTrue, reason: 'a new march gets a new name');
      expect(g.runner.stops.keys, [group], reason: 'only the live march waits');
      expect(g.runner.marches.keys, [group]);
    }
    g.runner.cancelAllMarches();
    expect(g.runner.stops, isEmpty);
    expect(g.runner.marches, isEmpty);
  });

  test('a march order is saved and read back with its march', () {
    const order = AutoOrder.travel(Position(x: 4, y: 9), group: 'march-3-0');
    final json = AutoOrder.encodeAll({'u1': order});
    expect(AutoOrder.decodeAll(json), {'u1': order});
    expect(AutoOrder.decodeAll({'u1': {'travel': {'x': 4, 'y': 9}}})['u1']!.group, isNull, reason: 'older saves');
  });
}
