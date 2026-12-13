import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_travel_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

class Game {
  GameState state;
  final List<GameCommand> given = [];
  final List<AutoNotice> told = [];
  late final AutoHarvestRunner runner;

  Game(this.state) {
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
      ..onNotices = told.addAll;
  }

  void set(GameState next) {
    final before = state;
    state = next;
    autoHarvestOnGameChanged(runner, before, next);
  }

  void endTurn() => set(TurnService.finishRound(state));
  Unit unit(String id) => GameState.unitById(state.units, id)!;
}

void main() {
  const far = Position(x: 20, y: 18);

  test('a soldier walks to a far tile over several turns, then the order is done', () {
    final s = world(testMap(), [unitAt(UnitType.soldierTroop, 2, 2, id: 'sol')]);
    final g = Game(s);
    final unit = g.unit('sol');
    final eta = AutoTravelService.estimate(s, unit, far);
    expect(eta.steps, 34);
    expect(g.runner.setTravel('sol', far), isNull);
    var turns = 1;
    while (g.runner.hasOrder('sol') && turns < 40) {
      g.endTurn();
      turns++;
    }
    expect(g.unit('sol').position, far);
    expect(g.runner.hasOrder('sol'), isFalse);
    expect(turns, eta.turns);
    expect(g.given, everyElement(isA<MoveUnit>()));
    expect(g.told.last.kind, AutoNoticeKind.arrived);
  });

  test('settler, lumberjack and boat-free land units all find the way around water', () {
    for (final type in [UnitType.settler, UnitType.lumberjack, UnitType.farmer, UnitType.knight]) {
      // A lake from x=0..18 at y=8: the way leads round its end at x=19.
      final lake = [for (var x = 0; x <= 18; x++) water(x, 8)];
      final g = Game(world(testMap(tiles: lake), [unitAt(type, 3, 3, id: 'u')]));
      expect(g.runner.setTravel('u', const Position(x: 3, y: 14)), isNull, reason: '$type');
      for (var i = 0; i < 30 && g.runner.hasOrder('u'); i++) {
        g.endTurn();
      }
      expect(g.unit('u').position, const Position(x: 3, y: 14), reason: '$type');
    }
  });

  test('the same state gives the same steps', () {
    final s = world(testMap(tiles: [for (var x = 3; x <= 12; x++) water(x, 9)]), [unitAt(UnitType.lumberjack, 5, 5, id: 'u')]);
    List<String> plan() => AutoTravelService.planUnit(s, 'player', 'u', const AutoOrder.travel(Position(x: 6, y: 15)))
        .steps
        .map((e) => '$e')
        .toList();
    expect(plan(), plan());
    expect(plan(), isNotEmpty);
  });

  test('destinations that are refused', () {
    final s = world(testMap(tiles: [water(10, 10), Tile(position: const Position(x: 11, y: 10), type: TileType.mountain)]), [
      unitAt(UnitType.lumberjack, 5, 5, id: 'u'),
      unitAt(UnitType.lumberjack, 6, 6, owner: 'ai_player', id: 'theirs'),
    ]);
    final g = Game(s);
    expect(g.runner.setTravel('u', const Position(x: 10, y: 10)), TravelRefusal.cannotEnter);
    expect(g.runner.setTravel('u', const Position(x: 11, y: 10)), TravelRefusal.cannotEnter);
    expect(g.runner.setTravel('u', const Position(x: 5, y: 5)), TravelRefusal.alreadyThere);
    expect(g.runner.setTravel('u', const Position(x: 5, y: 5 + AutoTravelService.maxDistance + 1)), TravelRefusal.tooFar);
    expect(g.runner.setTravel('theirs', const Position(x: 8, y: 8)), TravelRefusal.notYours);
    final plane = unitAt(UnitType.fighter, 7, 7, id: 'plane');
    expect(AutoTravelService.check(world(testMap(), [plane]), plane, const Position(x: 9, y: 9)),
        TravelRefusal.notSupported);
    expect(g.runner.orders, isEmpty);
  });

  test('a civilian is paused by an enemy near; a fighter by an enemy in its reach', () {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    final e = unitAt(UnitType.archer, 5, 7, owner: 'ai_player', id: 'e');
    final s = world(testMap(), [lj, e], war: true);
    final p = AutoTravelService.planUnit(s, 'player', 'lj', const AutoOrder.travel(Position(x: 20, y: 5)));
    expect(p.commands, isEmpty);
    expect(p.notices.single.text, 'Lumberjack waits this round: enemy near');
    expect(p.dropped, isEmpty);

    final knight = unitAt(UnitType.knight, 5, 5, id: 'k');
    final s2 = world(testMap(), [knight, e], war: true);
    final p2 = AutoTravelService.planUnit(s2, 'player', 'k', const AutoOrder.travel(Position(x: 20, y: 5)));
    expect(p2.commands, isEmpty);
    expect(p2.notices.single.kind, AutoNoticeKind.enemyNear);
  });

  test('an enemy on the way: the civilian waits at the edge of its reach, and keeps the order', () {
    final e = unitAt(UnitType.archer, 10, 10, owner: 'ai_player', id: 'e');
    final g = Game(world(testMap(), [unitAt(UnitType.settler, 0, 10, id: 's').copyWith(actionsLeft: 0), e], war: true));
    expect(g.runner.setTravel('s', const Position(x: 20, y: 10)), isNull);
    for (var i = 0; i < 6; i++) {
      g.endTurn();
    }
    final at = g.unit('s').position;
    expect(AutoHarvestService.inEnemyReach(at, [e]), isFalse);
    expect(at.x, greaterThan(0), reason: 'it went as far as was safe');
    expect(g.runner.hasOrder('s'), isTrue, reason: 'waiting for an enemy is not giving up');
    expect(g.told.last.text, 'Settler waits this round: enemy on the way');
  });

  test('"Go anyway" walks on past the enemy, and the choice is saved with the order', () {
    const goal = Position(x: 14, y: 10);
    final enemy = unitAt(UnitType.knight, 3, 10, owner: 'ai_player', id: 'e');
    final g = Game(world(testMap(), [unitAt(UnitType.settler, 0, 10, id: 's'), enemy], war: true));
    expect(g.runner.setTravel('s', goal), isNull);
    final before = g.unit('s').position;
    expect(g.runner.travelWaitsFor(g.state, g.unit('s'))?.id, 'e');

    g.runner.goAnyway('s');
    expect(g.unit('s').position, isNot(before), reason: 'it walks at once');
    expect(g.runner.travelWaitsFor(g.state, g.unit('s')), isNull);
    final order = g.runner.orderOf('s')!;
    expect(order.anyway, isTrue);
    expect(AutoOrder.fromJson(order.toJson()), order);
  });

  test('a civilian passes an enemy whose reach is off its route, never ending a turn in it', () {
    final settler = unitAt(UnitType.settler, 2, 10, id: 's');
    final e = unitAt(UnitType.archer, 10, 1, owner: 'ai_player', id: 'e');
    final s = world(testMap(), [settler, e], war: true);
    final enemies = AutoHarvestService.enemiesOf(s, 'player');
    var state = s;
    for (var turn = 0; turn < 12; turn++) {
      final p = AutoTravelService.planUnit(state, 'player', 's', const AutoOrder.travel(Position(x: 20, y: 10)));
      for (final c in p.commands) {
        final to = (c as MoveUnit).target;
        expect(AutoHarvestService.inEnemyReach(to, enemies), isFalse, reason: 'ended a turn at $to');
      }
      state = TurnService.finishRound(p.after);
      if (p.dropped.isNotEmpty) break;
    }
    expect(GameState.unitById(state.units, 's')!.position, const Position(x: 20, y: 10));
  });

  test('a manual move cancels; death removes; the AI is never moved', () {
    final g = Game(world(testMap(), [
      unitAt(UnitType.knight, 3, 3, id: 'k').copyWith(actionsLeft: 0),
      unitAt(UnitType.knight, 15, 15, owner: 'ai_player', id: 'ai'),
    ]));
    expect(g.runner.setTravel('k', far), isNull);
    g.state = g.state.copyWith(units: [for (final u in g.state.units) u.id == 'k' ? u.copyWith(actionsLeft: 2) : u]);
    g.set(executeCommand(g.state, const MoveUnit('player', 'k', Position(x: 4, y: 3))).state);
    expect(g.runner.hasOrder('k'), isFalse);

    g.runner.setTravel('k', far);
    g.given.clear();
    g.set(g.state.switchToPlayer('ai_player'));
    g.endTurn();
    expect(g.given, isEmpty, reason: 'no commands while the AI player is current');
    g.set(g.state.switchToPlayer('player'));
    expect(g.given.where((c) => c.playerId != 'player'), isEmpty);
    expect(g.unit('ai').position, const Position(x: 15, y: 15));
    g.set(g.state.copyWith(units: g.state.units.where((u) => u.id != 'k').toList()));
    expect(g.runner.orders, isEmpty);
  });

  test('a destination that cannot be reached is given up after a few turns', () {
    // The destination is an island in a lake.
    final lake = [
      for (var x = 8; x <= 12; x++)
        for (var y = 8; y <= 12; y++)
          if (x != 10 || y != 10) water(x, y),
    ];
    final g = Game(world(testMap(tiles: lake), [unitAt(UnitType.lumberjack, 10, 4, id: 'u')]));
    expect(g.runner.setTravel('u', const Position(x: 10, y: 10)), isNull);
    for (var i = 0; i < 8 && g.runner.hasOrder('u'); i++) {
      g.endTurn();
    }
    expect(g.runner.hasOrder('u'), isFalse);
    expect(g.told.last.text, contains('given up'));
    expect(g.unit('u').position, const Position(x: 10, y: 7), reason: 'it got as close as it could');
  });

  test('a travel order replaces auto-harvest and survives save data', () {
    final g = Game(world(testMap(tiles: [forest(5, 5, 100)]), [unitAt(UnitType.lumberjack, 5, 5, id: 'u').copyWith(actionsLeft: 0)]));
    g.runner.setOrder('u', ResourceType.wood);
    expect(g.runner.setTravel('u', const Position(x: 15, y: 5)), isNull);
    expect(g.runner.orderOf('u'), const AutoOrder.travel(Position(x: 15, y: 5)));
    final json = AutoOrder.encodeAll(g.runner.orders);
    expect(AutoOrder.decodeAll(json), g.runner.orders);
    final restored = Game(g.state)..runner.restore(AutoOrder.decodeAll(json), g.state);
    expect(restored.runner.orderOf('u')?.destination, const Position(x: 15, y: 5));
    restored.endTurn();
    expect(restored.unit('u').position, const Position(x: 9, y: 5));
  });

  test('auto-harvest planning leaves travel orders alone', () {
    final s = world(testMap(tiles: [forest(5, 5, 100)]), [unitAt(UnitType.lumberjack, 5, 5, id: 'u')]);
    final plan = AutoHarvestService.planTurn(s, 'player', {'u': const AutoOrder.travel(Position(x: 9, y: 9))});
    expect(plan.commands, isEmpty);
    expect(plan.dropped, isEmpty);
  });

  test('trips of about 400 tiles on generated maps arrive, in about the estimated turns', () {
    for (final seed in [1, 2, 3]) {
      // The classic world: in the realistic one a sea can lie between start and goal (no route on foot).
      final map = TileMap(seed: seed, style: WorldStyle.classic);
      Position walkableNear(Position p) {
        for (var r = 0; r < 40; r++) {
          for (var dx = -r; dx <= r; dx++) {
            final q = Position(x: p.x + dx, y: p.y + r - dx.abs());
            if (map.getTile(q).isWalkable) return q;
          }
        }
        return p;
      }

      final start = walkableNear(const Position(x: 0, y: 0));
      final goal = walkableNear(Position(x: start.x + 200, y: start.y + 200));
      expect(start.manhattanDistance(goal), greaterThanOrEqualTo(395));
      // Plenty of food: on a trip of 100+ turns the knight must not starve.
      final w = world(map, [unitAt(UnitType.knight, start.x, start.y, id: 'k')]);
      final g = Game(w.updatePlayerResources('player', w.getPlayerResources('player').add(ResourceType.food, 1000000)));
      final eta = AutoTravelService.estimate(g.state, g.unit('k'), goal);
      expect(eta.turns, isNotNull, reason: 'seed $seed: a route was found');
      final watch = Stopwatch()..start();
      expect(g.runner.setTravel('k', goal), isNull);
      var turns = 1;
      while (g.runner.hasOrder('k') && turns < eta.turns! + 20) {
        g.endTurn();
        turns++;
      }
      // ignore: avoid_print
      print('seed $seed: ${start.manhattanDistance(goal)} tiles, route ${eta.steps}, '
          'estimated ${eta.turns} turns, took $turns, ${watch.elapsedMilliseconds} ms in all');
      expect(g.unit('k').position, goal, reason: 'seed $seed');
      expect(turns, lessThanOrEqualTo(eta.turns! + 2), reason: 'seed $seed');
    }
  });

  test('destinations up to 500 tiles away are accepted', () {
    final g = Game(world(testMap(), [unitAt(UnitType.knight, 5, 5, id: 'k').copyWith(actionsLeft: 0)]));
    expect(AutoTravelService.maxDistance, greaterThanOrEqualTo(400));
    var far = const Position(x: 5 + 300, y: 5 + 200);
    while (!g.state.map.getTile(far).isWalkable) {
      far = Position(x: far.x - 1, y: far.y);
    }
    expect(5 + 300 + 5 + 200 - far.x - far.y, lessThan(100));
    expect(AutoTravelService.check(g.state, g.unit('k'), far), isNull);
    expect(AutoTravelService.check(g.state, g.unit('k'), const Position(x: 5 + 300, y: 5 + 300)),
        TravelRefusal.tooFar);
  });
}
