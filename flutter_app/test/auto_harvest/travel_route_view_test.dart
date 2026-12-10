// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_travel_service.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/game_map.dart';
import 'package:flutter_city_frontend/widgets/travel_route_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

void main() {
  group('turn stops', () {
    test('the first turn uses the actions left, then whole turns', () {
      final u = unitAt(UnitType.knight, 2, 2, id: 'k');
      final per = u.maxActions;
      final first = u.copyWith(actionsLeft: 1);
      expect(AutoTravelService.turnEnds(first, 1 + 2 * per), [0, per, 2 * per]);
      expect(AutoTravelService.turnEnds(first, 1 + per + 1), [0, per, per + 1]);
      final spent = u.copyWith(actionsLeft: 0);
      expect(AutoTravelService.turnEnds(spent, per), [per - 1]);
      expect(AutoTravelService.turnEnds(spent, per + 1), [per - 1, per]);
      expect(AutoTravelService.turnEnds(spent, 0), isEmpty);
    });

    test('as many stops as the estimate has turns', () {
      final u = unitAt(UnitType.settler, 2, 2, id: 's');
      for (final left in [0, 1, u.maxActions]) {
        for (var steps = 1; steps < 30; steps++) {
          final unit = u.copyWith(actionsLeft: left);
          expect(AutoTravelService.turnEnds(unit, steps).length, AutoTravelService.estimateFor(unit, steps).turns,
              reason: 'left $left, steps $steps');
        }
      }
    });
  });

  group('planned route', () {
    test('ends on the goal, is kept, and shrinks as the unit walks it', () {
      final s = world(testMap(), [unitAt(UnitType.knight, 2, 2, id: 'k')]);
      final unit = GameState.unitById(s.units, 'k')!;
      const goal = Position(x: 20, y: 18);
      final routes = TravelRoutes();
      final r = AutoTravelService.plannedRoute(s, unit, goal, routes)!;
      expect(r.tiles.last, goal);
      expect(r.tiles.length, unit.position.manhattanDistance(goal));
      expect(r.turnEnds.last, r.tiles.length - 1);
      expect(routes.length, 1);
      expect(routes.stepsLeft('k', unit.position, goal), r.tiles.length);

      // Three tiles further on the route: the rest of the same route.
      final on = unit.copyWith(position: r.tiles[2]);
      final rest = AutoTravelService.plannedRoute(s, on, goal, routes)!;
      expect(rest.tiles, r.tiles.sublist(3));
    });

    test('none at the goal or without a way', () {
      final s = world(testMap(), [unitAt(UnitType.knight, 2, 2, id: 'k')]);
      final unit = GameState.unitById(s.units, 'k')!;
      expect(AutoTravelService.plannedRoute(s, unit, unit.position, TravelRoutes()), isNull);
      final walled = world(testMap(tiles: [for (final p in [(1, 2), (3, 2), (2, 1), (2, 3)]) water(p.$1, p.$2)]),
          [unitAt(UnitType.knight, 2, 2, id: 'k')]);
      final boxed = GameState.unitById(walled.units, 'k')!;
      expect(AutoTravelService.plannedRoute(walled, boxed, const Position(x: 20, y: 18), TravelRoutes()), isNull);
    });

    test('the runner gives the route of travelling units only', () {
      var s = world(testMap(), [unitAt(UnitType.knight, 2, 2, id: 'k')]);
      final runner = AutoHarvestRunner(read: () => s, dispatch: (c) {
        final r = executeCommand(s, c);
        if (r.ok) s = r.state;
        return r;
      }, schedule: (f) => f());
      expect(runner.travelRoute(s, GameState.unitById(s.units, 'k')!), isNull);
      expect(runner.setTravel('k', const Position(x: 20, y: 18)), isNull);
      final unit = GameState.unitById(s.units, 'k')!;
      final route = runner.travelRoute(s, unit)!;
      expect(route.unitId, 'k');
      expect(route.tiles.last, const Position(x: 20, y: 18));
      expect(route.tiles, isNot(contains(unit.position)));
      runner.clearOrder('k');
      expect(runner.travelRoute(s, unit), isNull);
    });
  });

  group('on the map', () {
    final unit = unitAt(UnitType.knight, 2, 2, id: 'k').copyWith(actionsLeft: 0);
    final route = TravelRoute('k', const Position(x: 6, y: 4),
        const [Position(x: 3, y: 2), Position(x: 4, y: 2), Position(x: 5, y: 2), Position(x: 5, y: 3), Position(x: 6, y: 4)],
        AutoTravelService.turnEnds(unit, 5));

    GameMap map({List<TravelRoute> routes = const []}) => GameMap(
          map: testMap(),
          units: [unit],
          buildings: const [],
          cameraPosition: const Position(x: 4, y: 3),
          onTileTap: (_) {},
          onUnitTap: (_) {},
          onBuildingTap: (_) {},
          travellingUnitIds: const {'k'},
          travelDestinations: const [Position(x: 6, y: 4)],
          travelRoutes: routes,
        );

    testWidgets('the 2D map draws the way and a numbered stop per turn', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: map())));
      expect(find.byKey(const ValueKey('travel-route-k')), findsNothing);
      expect(find.byKey(const ValueKey('travel-turn-1')), findsNothing);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: map(routes: [route]))));
      expect(find.byKey(const ValueKey('travel-route-k')), findsOneWidget);
      for (var t = 1; t <= route.turns; t++) {
        expect(find.byKey(ValueKey('travel-turn-$t')), findsOneWidget);
        expect(find.descendant(of: find.byKey(ValueKey('travel-turn-$t')), matching: find.text('$t')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('travel-flag-6-4')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a route of a unit not on the map is not drawn', (tester) async {
      final other = TravelRoute('gone', route.goal, route.tiles, route.turnEnds);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: map(routes: [other]))));
      expect(find.byKey(const ValueKey('travel-route-gone')), findsNothing);
    });

    testWidgets('the 3D map draws the route without an error', (tester) async {
      final errors = <Object>[];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 600,
            child: GameMap3D.fromGameMap(map(routes: [route]), onFallback: errors.add),
          ),
        ),
      ));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(errors, isEmpty);
      expect(tester.takeException(), isNull);
      expect(find.byType(GameMap3D), findsOneWidget);
    });

    test('zoomed far out only every n-th turn is numbered', () {
      final long = TravelRoute('k', const Position(x: 0, y: 0), List.filled(100, const Position(x: 0, y: 0)),
          [for (var e = 1; e < 100; e += 2) e]..add(99));
      expect(TravelRouteLayer.markerEvery(long, 60, 25), 1);
      expect(TravelRouteLayer.markerEvery(long, 6, 14), 2);
      expect(TravelRouteLayer.markerEvery(long, 1, 14), 10);
    });

    test('the 3D map takes the route and the flags over from the 2D map', () {
      final m3 = GameMap3D.fromGameMap(map(routes: [route]));
      expect(m3.travelRoutes, [route]);
      expect(m3.travelDestinations, const [Position(x: 6, y: 4)]);
    });
  });
}
