// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/explore_marks.dart';
import 'package:flutter_city_frontend/widgets/game_map.dart';
import 'package:flutter_city_frontend/widgets/mini_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

void main() {
  late GameState s;
  late AutoHarvestRunner runner;

  // A rider with two of its actions left: still on its way to the goal after
  // the first steps.
  setUp(() {
    s = world(testMap(size: 80), [unitAt(UnitType.rider, 10, 10, id: 'r').copyWith(actionsLeft: 2)]);
    final explored = ExploredArea()..see(s, 'player');
    runner = AutoHarvestRunner(read: () => s, dispatch: (c) {
      final r = executeCommand(s, c);
      if (r.ok) s = r.state;
      return r;
    }, seen: explored.contains, schedule: (f) => f());
  });

  group('marks', () {
    test('one per own exploring unit, from the unit to the runner\'s goal', () {
      expect(ExploreMark.of(s, runner), isEmpty);
      expect(runner.setExplore('r', ExploreMode.outward), isTrue);
      final marks = ExploreMark.of(s, runner);
      expect(marks, hasLength(1));
      expect(marks.single.unitId, 'r');
      expect(marks.single.target, runner.exploreTargets['r']);
      expect(marks.single.from, GameState.unitById(s.units, 'r')!.position);
    });

    test('gone with the order, and none for units of other players', () {
      runner.setExplore('r', ExploreMode.outward);
      expect(ExploreMark.of(s, runner), hasLength(1));
      expect(ExploreMark.of(s.copyWith(currentPlayerId: 'ai_player'), runner), isEmpty);
      runner.clearOrder('r');
      expect(ExploreMark.of(s, runner), isEmpty);
    });

    test('a travelling unit has a route, not an exploring mark', () {
      runner.setTravel('r', const Position(x: 30, y: 30));
      expect(ExploreMark.of(s, runner), isEmpty);
    });
  });

  group('on the map', () {
    const mark = ExploreMark('r', Position(x: 10, y: 10), Position(x: 14, y: 12));

    GameMap map({List<ExploreMark> marks = const []}) => GameMap(
          map: s.map,
          units: s.units.where((u) => u.ownerID == 'player').toList(),
          buildings: const [],
          cameraPosition: const Position(x: 12, y: 11),
          onTileTap: (_) {},
          onUnitTap: (_) {},
          onBuildingTap: (_) {},
          exploreMarks: marks,
        );

    testWidgets('the 2D map draws a dashed line and a flag at the goal', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: map())));
      expect(find.byKey(const ValueKey('explore-line-r')), findsNothing);
      expect(find.byKey(const ValueKey('explore-flag-r')), findsNothing);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: map(marks: const [mark]))));
      expect(find.byKey(const ValueKey('explore-line-r')), findsOneWidget);
      expect(find.byKey(const ValueKey('explore-flag-r')), findsOneWidget);
      expect(find.byIcon(Icons.flag_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the 3D map takes the marks over and draws without an error', (tester) async {
      final errors = <Object>[];
      final m3 = GameMap3D.fromGameMap(map(marks: const [mark]), onFallback: errors.add);
      expect(m3.exploreMarks, const [mark]);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SizedBox(width: 800, height: 600, child: m3)),
      ));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(errors, isEmpty);
      expect(tester.takeException(), isNull);
      expect(find.byType(GameMap3D), findsOneWidget);
    });
  });
}
