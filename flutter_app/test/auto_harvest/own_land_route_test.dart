import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_travel_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/march_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';
import 'travel_test.dart' show Game;

void main() {
  /// Cities in a row three tiles south of y = 5: a strip of own land beside the straight way east.
  List<Building> strip({String owner = 'player', int y = 10}) => [
        for (var x = 4; x <= 36; x += 4) Building.create(BuildingType.cityCenter, Position(x: x, y: y), ownerID: owner),
      ];

  const from = Position(x: 2, y: 5), goal = Position(x: 34, y: 5);

  GameState at(List<Unit> units, {List<Building>? buildings, bool war = false}) =>
      world(testMap(size: 48), units, war: war).copyWith(buildings: buildings ?? strip());

  int cost(GameState s, Unit u, List<Position> route) => MovementRules.routeCost(s, u, route);

  test('a long trip goes round over own land when that costs less', () {
    final u = unitAt(UnitType.soldierTroop, from.x, from.y, id: 'u');
    final s = at([u]);
    final plain = PathFinder.path(s, u, goal, maxNodes: AutoTravelService.routeNodes)!;
    final way = AutoTravelService.routeFor(s, u, goal)!;
    expect(cost(s, u, way), lessThan(cost(s, u, plain)));
    expect(way.length, greaterThanOrEqualTo(plain.length));
    expect(way.last, goal);
    expect(AutoTravelService.estimate(s, u, goal).steps, way.length);
  });

  test('without own land, or when the detour saves nothing, the way of the fewest tiles stays', () {
    final u = unitAt(UnitType.soldierTroop, from.x, from.y, id: 'u');
    for (final buildings in [<Building>[], strip(owner: 'ai_player'), strip(y: 60)]) {
      final s = world(testMap(size: 48), [u]).copyWith(buildings: buildings);
      expect(AutoTravelService.routeFor(s, u, goal), PathFinder.path(s, u, goal, maxNodes: AutoTravelService.routeNodes));
    }
  });

  test('the drawn line, the turns told and the walk agree', () {
    final u = unitAt(UnitType.soldierTroop, from.x, from.y, id: 'u');
    final s = at([u]);
    final eta = AutoTravelService.estimate(s, u, goal);
    final drawn = AutoTravelService.plannedRoute(s, u, goal, TravelRoutes())!;
    expect(drawn.turns, eta.turns);
    final g = Game(s);
    expect(g.runner.setTravel('u', goal), isNull);
    final stops = [g.unit('u').position];
    for (var i = 0; i < 40 && g.runner.hasOrder('u'); i++) {
      g.endTurn();
      stops.add(g.unit('u').position);
    }
    expect(stops, [for (final i in drawn.turnEnds) drawn.tiles[i]]);
  });

  test('the detour never leads through the reach of an enemy the way of the fewest tiles keeps out of', () {
    final u = unitAt(UnitType.soldierTroop, from.x, from.y, id: 'u');
    final e = unitAt(UnitType.archer, 20, 14, owner: 'ai_player', id: 'e');
    final s = at([u, e], war: true);
    final plain = PathFinder.path(s, u, goal, maxNodes: AutoTravelService.routeNodes)!;
    for (final p in AutoTravelService.routeFor(s, u, goal)!) {
      if (!plain.contains(p)) {
        expect(AutoHarvestService.inEnemyReach(p, [e], state: s, viewer: 'player'), isFalse, reason: '$p');
      }
    }
  });

  test('a kept detour is given up when an enemy comes near it', () {
    final u = unitAt(UnitType.soldierTroop, from.x, from.y, id: 'u');
    final routes = TravelRoutes();
    final calm = at([u]);
    final detour = AutoTravelService.plannedRoute(calm, u, goal, routes)!.tiles;
    final plain = PathFinder.path(calm, u, goal, maxNodes: AutoTravelService.routeNodes)!;
    expect(detour, isNot(plain));
    final e = unitAt(UnitType.archer, 16, 12, owner: 'ai_player', id: 'e');
    final war = at([u, e], war: true).copyWith(buildings: calm.buildings);
    expect(AutoTravelService.plannedRoute(war, u, goal, routes)!.tiles, AutoTravelService.routeFor(war, u, goal));
    expect(AutoTravelService.routeFor(war, u, goal), isNot(detour));
  });

  test('with fog of war the line is worked out as the player knows the game: a hidden enemy does not bend it', () {
    final u = unitAt(UnitType.soldierTroop, 2, 2, id: 'u');
    final hidden = unitAt(UnitType.archer, 30, 2, owner: 'ai_player', id: 'e');
    final s = world(testMap(size: 48), [u, hidden], war: true).copyWith(fogOfWar: true);
    final g = AutoHarvestRunner(
        read: () => Perception.of(s, 'player'),
        asKnown: (x) => Perception.of(x, 'player'),
        dispatch: (c) => executeCommand(s, c),
        schedule: (f) {});
    expect(g.setTravel('u', const Position(x: 38, y: 2)), isNull);
    final line = g.travelRoute(s, u)!.tiles;
    expect(line, contains(hidden.position));
  });

  test('the settler autopilot draws the way of the fewest tiles, the one it is walked', () {
    final u = unitAt(UnitType.settler, from.x, from.y, id: 'u');
    final s = at([u]);
    final drawn = AutoTravelService.plannedRoute(s, u, goal, TravelRoutes(plain: true))!.tiles;
    expect(drawn, PathFinder.path(s, u, goal, maxNodes: AutoTravelService.routeNodes));
  });

  test('with fog of war the detour stays in what the player sees', () {
    final u = unitAt(UnitType.soldierTroop, from.x, from.y, id: 'u');
    final s = at([u]).copyWith(fogOfWar: true);
    final plain = PathFinder.path(s, u, goal, maxNodes: AutoTravelService.routeNodes)!;
    final seen = Vision.of(s, 'player');
    for (final p in AutoTravelService.routeFor(s, u, goal)!) {
      expect(plain.contains(p) || seen.sees(p), isTrue, reason: '$p');
    }
  });

  test('an enemy just outside its border reaches farther over its own land', () {
    // One city of the enemy at (10, 10); the enemy stands on the first tile that is not its land.
    final city = Building.create(BuildingType.cityCenter, const Position(x: 10, y: 10), ownerID: 'ai_player');
    final land = Territory.of(at(const [], buildings: [city]));
    var x = 10;
    while (land.ownerIdAt(x, 10) == 'ai_player') {
      x++;
    }
    final e = unitAt(UnitType.soldierTroop, x, 10, owner: 'ai_player', id: 'e');
    final s = at([e], buildings: [city], war: true);
    final walk = (e.maxActions - 1), range = e.combatCapability?.attackRange ?? 1;
    final p = Position(x: x - walk - range - 1, y: 10);
    expect(MarchService.canHit(e, p), isFalse);
    expect(MarchService.canHit(e, p, state: s), isTrue);
    expect(MarchService.canHit(e, Position(x: x + walk + range + 1, y: 10), state: s), isFalse, reason: 'away from its land as before');
  });

  test('a travelling fighter waits for an enemy that could strike it next turn', () {
    final k = unitAt(UnitType.soldierTroop, 5, 5, id: 'k');
    final fast = unitAt(UnitType.knight, 5, 5, owner: 'ai_player', id: 'e');
    final reach = (fast.maxActions - 1) + (fast.combatCapability?.attackRange ?? 1);
    final own = (k.maxActions - 1) + (k.combatCapability?.attackRange ?? 1);
    expect(reach, greaterThan(own));
    final e = unitAt(UnitType.knight, 5, 5 + reach, owner: 'ai_player', id: 'e');
    final p = AutoTravelService.planUnit(world(testMap(), [k, e], war: true), 'player', 'k', const AutoOrder.travel(Position(x: 20, y: 5)));
    expect(p.commands, isEmpty);
    expect(p.notices.single.kind, AutoNoticeKind.enemyNear);
  });
}
