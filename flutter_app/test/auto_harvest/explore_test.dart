import 'package:flutter_city_frontend/services/auto_harvest/auto_explore_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

/// A stand-in for the game screen: one game state, the tiles the player has
/// seen, commands through the executor, every change handed to the runner.
class Game {
  GameState state;
  final ExploredArea explored = ExploredArea();
  final List<GameCommand> given = [];
  final List<AutoNotice> told = [];
  late final AutoHarvestRunner runner;

  Game(this.state) {
    explored.see(state, 'player');
    runner = AutoHarvestRunner(
        read: () => state,
        dispatch: (c) {
          final r = executeCommand(state, c);
          if (r.ok) {
            given.add(c);
            set(r.state);
          }
          return r;
        },
        schedule: (f) => f())
      ..seen = explored.contains
      ..onNotices = told.addAll;
  }

  void set(GameState next) {
    final before = state;
    state = next;
    explored.see(next, 'player');
    autoHarvestOnGameChanged(runner, before, next);
  }

  void endTurn() => set(TurnService.finishRound(state));
  Unit unit(String id) => GameState.unitById(state.units, id)!;
}

void main() {
  test('what was seen is the same seen change by change as looked at anew', () {
    final scout = unitAt(UnitType.rider, 3, 3, id: 'scout'), other = unitAt(UnitType.rider, 9, 9, id: 'other');
    final start = world(testMap(), [scout, other]);
    final followed = ExploredArea()..see(start, 'player');
    final moved = start.copyWith(units: [for (final u in start.units) u.id == 'scout' ? u.copyWith(position: const Position(x: 15, y: 4)) : u]);
    // (one gone, so that the ones behind it change their places in the list)
    final fewer = moved.copyWith(units: [for (final u in moved.units) if (u.id != 'other') u]);
    final added = fewer.copyWith(units: [...fewer.units, unitAt(UnitType.rider, 5, 18, id: 'new')]);
    for (final s in [moved, fewer, added]) {
      followed.see(s, 'player');
    }
    final anew = ExploredArea();
    for (final s in [start, moved, fewer, added]) {
      anew
        ..see(s.copyWith(units: const []), 'nobody')
        ..see(s, 'player');
    }
    expect(followed.toJson(), anew.toJson());
  });

  group('who is offered auto-explore', () {
    test('scouts yes, fighters and warships on request, everything else never', () {
      final yes = <UnitType>{}, ask = <UnitType>{};
      for (final type in UnitType.values) {
        // Tower attack units only exist inside a tower; no player ever owns one.
        if (type == UnitType.virtualTower) continue;
        final offer = AutoExploreService.offerFor(unitAt(type, 0, 0));
        if (offer == ExploreOffer.yes) yes.add(type);
        if (offer == ExploreOffer.ask) ask.add(type);
      }
      // (aircraft: those with the scouting order, the armed and carrying ones on request)
      expect(yes, {UnitType.rider, UnitType.scoutBoat, UnitType.scoutPlane, UnitType.reconDrone, UnitType.awacs});
      expect(ask, {
        UnitType.dragoon,
        UnitType.tank,
        UnitType.warship,
        UnitType.cruiser,
        UnitType.attackHelicopter,
        UnitType.airship,
        UnitType.combatDrone,
        UnitType.aswHelicopter,
        UnitType.transportHelicopter,
      });
      for (final never in [
        UnitType.commander, // every rival sees it
        UnitType.settler,
        UnitType.architect,
        UnitType.farmer,
        UnitType.lumberjack,
        UnitType.miner,
        UnitType.soldierTroop,
        UnitType.archer,
        UnitType.musketeer,
        UnitType.cannon,
        UnitType.ram,
        UnitType.paratrooper,
      ]) {
        expect(AutoExploreService.offerFor(unitAt(never, 0, 0)), ExploreOffer.no, reason: never.name);
      }
    });

    test('boats also follow the coast, land units and aircraft do not', () {
      expect(AutoExploreService.modesFor(unitAt(UnitType.scoutBoat, 0, 0)), contains(ExploreMode.coast));
      expect(AutoExploreService.modesFor(unitAt(UnitType.rider, 0, 0)), isNot(contains(ExploreMode.coast)));
      expect(AutoExploreService.modesFor(unitAt(UnitType.scoutPlane, 0, 0)), isNot(contains(ExploreMode.coast)));
    });

    test('the runner refuses a unit that is not offered it, and a mode it has not', () {
      final g = Game(world(testMap(size: 40), [unitAt(UnitType.farmer, 5, 5, id: 'f'), unitAt(UnitType.rider, 8, 8, id: 'r')]));
      expect(g.runner.setExplore('f', ExploreMode.outward), isFalse);
      expect(g.runner.setExplore('r', ExploreMode.coast), isFalse);
      expect(g.runner.setExplore('r', ExploreMode.outward), isTrue);
      expect(g.runner.orderOf('r')!.isExplore, isTrue);
    });

    test('an aircraft has to stand on a base', () {
      final plane = unitAt(UnitType.scoutPlane, 10, 10, id: 'p');
      var g = Game(world(testMap(size: 40), [plane]));
      expect(g.runner.setExplore('p', ExploreMode.outward), isFalse);
      final field = Building.create(BuildingType.airfield, const Position(x: 10, y: 10), ownerID: 'player');
      g = Game(world(testMap(size: 40), [plane], buildings: [field]));
      expect(g.runner.setExplore('p', ExploreMode.outward), isTrue);
    });
  });

  group('exploring', () {
    test('a rider uncovers new ground every turn and keeps its order', () {
      // Far from every edge: beyond the walled-in test field the map has no tiles.
      final g = Game(world(testMap(size: 200), [unitAt(UnitType.rider, 100, 100, id: 'r')]));
      expect(g.runner.setExplore('r', ExploreMode.outward), isTrue);
      var seen = g.explored.count;
      final start = g.unit('r').position;
      for (var i = 0; i < 6; i++) {
        g.endTurn();
        expect(g.runner.hasOrder('r'), isTrue, reason: 'turn $i');
        expect(g.explored.count, greaterThan(seen), reason: 'turn $i uncovered nothing');
        seen = g.explored.count;
      }
      expect(g.unit('r').position.manhattanDistance(start), greaterThan(8));
      expect(g.given.every((c) => c is MoveUnit), isTrue, reason: 'only the commands a player could give');
    });

    test('goals are tiles the player has already seen, with unknown ground beyond', () {
      final g = Game(world(testMap(size: 80), [unitAt(UnitType.rider, 10, 10, id: 'r')]));
      final goal = AutoExploreService.chooseTarget(
          g.state, g.unit('r'), const AutoOrder.explore(ExploreMode.outward), g.explored.contains, ExploreMemory());
      expect(goal, isNotNull);
      expect(g.explored.contains(goal!), isTrue);
      expect(AutoExploreService.gainAt(goal, g.explored.contains), greaterThan(0));
    });

    test('the same game gives the same goal', () {
      Position? pick() {
        final g = Game(world(testMap(size: 80), [unitAt(UnitType.rider, 10, 10, id: 'r')]));
        return AutoExploreService.chooseTarget(
            g.state, g.unit('r'), const AutoOrder.explore(ExploreMode.outward), g.explored.contains, ExploreMemory());
      }

      expect(pick(), pick());
    });

    test('two scouts do not look at the same corner', () {
      final g = Game(world(testMap(size: 80), [unitAt(UnitType.rider, 10, 10, id: 'a'), unitAt(UnitType.rider, 11, 10, id: 'b')]));
      final mem = ExploreMemory();
      const order = AutoOrder.explore(ExploreMode.outward);
      final a = AutoExploreService.chooseTarget(g.state, g.unit('a'), order, g.explored.contains, mem)!;
      final b = AutoExploreService.chooseTarget(g.state, g.unit('b'), order, g.explored.contains, mem, claimed: {a})!;
      expect(a.manhattanDistance(b), greaterThan(AutoExploreService.claimedRadius));
    });

    test('a rider on an island with nowhere to go is finished, and the player is told', () {
      // Water everywhere (as far as anything of the player can see) but a
      // 3 x 3 island: no seen tile 4 or more away to walk to.
      final tiles = [
        for (var x = -16; x < 40; x++)
          for (var y = -16; y < 40; y++)
            if (!(x >= 10 && x <= 12 && y >= 10 && y <= 12)) water(x, y),
      ];
      final g = Game(world(testMap(tiles: tiles), [unitAt(UnitType.rider, 11, 11, id: 'r')]));
      g.runner.setExplore('r', ExploreMode.outward);
      expect(g.runner.hasOrder('r'), isFalse);
      expect(g.told.map((n) => n.kind), contains(AutoNoticeKind.finished));
    });

    test('a rival city that comes into view is reported once', () {
      final city = Building.create(BuildingType.cityCenter, const Position(x: 20, y: 10), ownerID: 'ai_player');
      final g = Game(world(testMap(size: 80), [unitAt(UnitType.rider, 10, 10, id: 'r')], buildings: [city]));
      g.runner.setExplore('r', ExploreMode.outward);
      g.endTurn();
      g.endTurn();
      expect(g.told.where((n) => n.kind == AutoNoticeKind.found), hasLength(1));
    });

    test('an enemy next to the scout pauses it for the turn', () {
      final g = Game(world(testMap(size: 80), [unitAt(UnitType.rider, 10, 10, id: 'r'), unitAt(UnitType.soldierTroop, 12, 10, owner: 'ai_player', id: 'e')], war: true));
      g.runner.setExplore('r', ExploreMode.outward);
      expect(g.given, isEmpty);
      expect(g.told.map((n) => n.kind), contains(AutoNoticeKind.enemyNear));
      expect(g.runner.hasOrder('r'), isTrue);
    });

    test('a scout plane flies one scouting flight a turn from its airfield', () {
      final field = Building.create(BuildingType.airfield, const Position(x: 40, y: 40), ownerID: 'player');
      final g = Game(world(testMap(size: 200), [unitAt(UnitType.scoutPlane, 40, 40, id: 'p')], buildings: [field])
          .copyWith(fogOfWar: true));
      expect(g.runner.setExplore('p', ExploreMode.outward), isTrue);
      var seen = g.explored.count;
      for (var i = 0; i < 3; i++) {
        g.endTurn();
        expect(g.unit('p').position, const Position(x: 40, y: 40), reason: 'turn $i: it comes home');
        expect(g.explored.count, greaterThan(seen), reason: 'turn $i uncovered nothing');
        seen = g.explored.count;
      }
      expect(g.given.whereType<AirScout>().length, greaterThanOrEqualTo(3));
      // What a flight uncovered stays known after its sight has ended, also through a save.
      final kept = ExploredArea()..restore(g.explored.toJson());
      expect(kept.count, g.explored.count);
    });

    test('a damaged helicopter rests, and keeps its order', () {
      final field = Building.create(BuildingType.airfield, const Position(x: 40, y: 40), ownerID: 'player');
      final plane = unitAt(UnitType.attackHelicopter, 40, 40, id: 'p');
      final hurt = plane.copyWith(combatCapability: plane.combatCapability!.copyWith(currentHealth: plane.maxHealth - 1));
      final g = Game(world(testMap(size: 200), [hurt], buildings: [field])
          .copyWith(fogOfWar: true));
      expect(g.runner.setExplore('p', ExploreMode.outward), isTrue);
      expect(g.given.whereType<AirScout>(), isEmpty);
      expect(g.runner.hasOrder('p'), isTrue);
    });

    test('commanding the unit by hand ends the order', () {
      // An enemy next to the rider holds the order back, so the rider still has
      // its actions and the player can command it.
      final g = Game(world(testMap(size: 80), [unitAt(UnitType.rider, 10, 10, id: 'r'), unitAt(UnitType.soldierTroop, 12, 10, owner: 'ai_player', id: 'e')], war: true));
      g.runner.setExplore('r', ExploreMode.outward);
      expect(g.runner.hasOrder('r'), isTrue);
      final u = g.unit('r');
      final to = Position(x: u.position.x, y: u.position.y + 1);
      final r = executeCommand(g.state, MoveUnit('player', 'r', to));
      expect(r.ok, isTrue);
      g.set(r.state);
      expect(g.unit('r').position, to);
      expect(g.runner.hasOrder('r'), isFalse);
    });

    test('two scouts of the circle search go opposite ways round', () {
      final g = Game(world(testMap(size: 80), [unitAt(UnitType.rider, 10, 10, id: 'a'), unitAt(UnitType.rider, 12, 10, id: 'b')]));
      g.runner.setExplore('a', ExploreMode.rivals);
      g.runner.setExplore('b', ExploreMode.rivals);
      expect(g.runner.orderOf('a')!.way, 1);
      expect(g.runner.orderOf('b')!.way, -1);
    });
  });

  group('saving', () {
    test('an exploring order survives JSON; an unknown mode is dropped', () {
      final orders = {
        'a': const AutoOrder.explore(ExploreMode.outward),
        'b': const AutoOrder.explore(ExploreMode.rivals, way: -1),
        'c': const AutoOrder(ResourceType.wood),
      };
      final back = AutoOrder.decodeAll(AutoOrder.encodeAll(orders));
      expect(back, orders);
      expect(AutoOrder.fromJson({'explore': 'teleport'}), isNull);
    });

    test('a loaded game gets the order back for a unit that can still explore', () {
      final g = Game(world(testMap(size: 80), [unitAt(UnitType.rider, 10, 10, id: 'r'), unitAt(UnitType.soldierTroop, 12, 12, id: 's')]));
      g.runner.restore({
        'r': const AutoOrder.explore(ExploreMode.outward),
        's': const AutoOrder.explore(ExploreMode.outward), // a soldier is not offered it
      }, g.state);
      expect(g.runner.hasOrder('r'), isTrue);
      expect(g.runner.hasOrder('s'), isFalse);
    });
  });
}
