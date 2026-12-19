import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/ui3d/hud/world_overview.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/game_map.dart';
import 'package:flutter_city_frontend/widgets/mini_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

void main() {
  Building city(int x, int y, String owner) =>
      Building.create(BuildingType.cityCenter, Position(x: x, y: y), ownerID: owner);

  final mineA = city(10, 10, 'player');
  final mineB = city(10, 40, 'player');
  final rival = city(30, 10, 'ai_player');

  GameState game({int gap = 12, bool fog = false, List<Building>? buildings}) => world(
        testMap(size: 80),
        const [],
        buildings: buildings ?? [mineA, mineB, rival],
      ).copyWith(cityGap: gap, fogOfWar: fog);

  ExploredArea seen(GameState s) => ExploredArea()..see(s, 'player');

  String name(GameState s, Building b) => CityArea.of(s).nameOf(b.id);

  group('data', () {
    test('own cities, known rival cities, and the way from the nearest own city', () {
      final s = game();
      // Everything in the explored area: the rival is 20 tiles from A.
      final explored = ExploredArea()
        ..see(s.copyWith(units: [unitAt(UnitType.rider, 20, 10)]), 'player');
      final d = WorldOverviewData.of(s, s, explored);
      expect(d.mine.map((c) => c.id), unorderedEquals([mineA.id, mineB.id]));
      expect(d.rivals.single.id, rival.id);
      expect(d.rivals.single.lastSeen, isNull);
      final link = d.links.single;
      expect(link.from.id, mineA.id, reason: 'A is nearer to the rival than B');
      expect(link.distance, 20);
      for (final t in WorldOverviewData.marchers) {
        final actions = UnitSpecs.of(t).actions;
        expect(link.turnsFor(t), (20 + actions - 1) ~/ actions, reason: t.name);
        expect(link.turnsFor(t), greaterThan(0));
      }
      expect(d.cityGap, 12);
      expect(d.bounds.contains(const Offset(10, 10)), isTrue);
      expect(d.bounds.contains(const Offset(30, 10)), isTrue);
    });

    test('without fog of war a rival city outside the explored land is not shown', () {
      final s = game();
      final d = WorldOverviewData.of(s, s, seen(s));
      expect(d.rivals, isEmpty);
      expect(d.links, isEmpty);
    });

    test('with fog of war only seen rival cities are shown, with the round they were last seen', () {
      final far = city(60, 10, 'ai_player');
      // A sees the rival (20 away is too far, so it stands 11 away).
      final near = city(21, 10, 'ai_player');
      var s = game(fog: true, buildings: [mineA, near, far]);
      s = FogRules.endOfRound(s);
      // A is lost; the other city is far from everything seen.
      final lost = s.copyWith(buildings: [for (final b in s.buildings) if (b.id != mineA.id) b, mineB]);
      final known = Perception.of(lost, 'player');
      final d = WorldOverviewData.of(lost, known, ExploredArea());
      expect(d.rivals.map((c) => c.id), [near.id], reason: 'the far one was never seen');
      expect(d.rivals.single.lastSeen, s.turn);
      expect(d.links.single.from.id, mineB.id);
    });
  });

  group('the overview', () {
    Widget host(WorldOverviewData data) => MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => WorldOverview.show(context, data.state, data.state, data.explored),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );

    WorldOverviewData dataOf(GameState s) =>
        WorldOverviewData.of(s, s, ExploredArea()..see(s.copyWith(units: [unitAt(UnitType.rider, 20, 10)]), 'player'));

    testWidgets('shows the cities, the march times and the city gap', (tester) async {
      final s = game();
      final data = dataOf(s);
      await tester.pumpWidget(MaterialApp(home: WorldOverview(data: data)));
      await tester.pump();
      expect(find.text('World overview'), findsOneWidget);
      expect(find.byKey(ValueKey('world-city-${mineA.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('world-city-${rival.id}')), findsOneWidget);
      expect(find.textContaining(name(s, rival)), findsWidgets);
      expect(find.byKey(ValueKey('world-link-${rival.id}')), findsOneWidget);
      expect(find.text('Cities need at least 12 tiles between them'), findsOneWidget);
      for (final t in WorldOverviewData.marchers) {
        expect(find.textContaining('${UnitSpecs.of(t).name}: about ${data.links.first.turnsFor(t)} rounds'),
            findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('no gap line without a city gap, and a hint without a known rival', (tester) async {
      final s = game(gap: 0, buildings: [mineA]);
      await tester.pumpWidget(MaterialApp(home: WorldOverview(data: dataOf(s))));
      expect(find.textContaining('Cities need at least'), findsNothing);
      expect(find.textContaining('No rival city known yet'), findsOneWidget);
    });

    testWidgets('on a phone the cards sit at the edges, over the least of the map', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final s = game();
      await tester.pumpWidget(MaterialApp(home: WorldOverview(data: dataOf(s))));
      await tester.pump(const Duration(milliseconds: 100));
      final march = tester.getRect(find.byKey(const ValueKey('world-march')));
      final gap = tester.getRect(find.byKey(const ValueKey('world-gap')));
      expect(gap.bottom, closeTo(800 - 8, 1), reason: 'at the bottom');
      expect(march.bottom, lessThan(gap.top), reason: 'the march card above it');
      expect(march.width, closeTo(400 - 16, 1), reason: 'as wide as the screen');
      expect(gap.width, closeTo(400 - 16, 1));
      final close = tester.getRect(find.byKey(const ValueKey('world-overview-close')));
      expect(close.top, lessThan(60));
      expect(close.right, greaterThan(400 - 20));
      expect(find.text('Close'), findsNothing, reason: 'a button of its icon only');
      expect(tester.takeException(), isNull);
    });

    testWidgets('keeps the marks the same size when zoomed in, and shows more of the names', (tester) async {
      final s = game();
      await tester.pumpWidget(MaterialApp(home: WorldOverview(data: dataOf(s))));
      await tester.pump(const Duration(milliseconds: 100));
      double fontOf(Key k) => tester.widget<Text>(find.byKey(k)).style!.fontSize!;
      final key = ValueKey('world-city-${mineA.id}');
      final far = fontOf(key);
      final viewer = tester.widget<InteractiveViewer>(find.byKey(const ValueKey('world-viewer')));
      viewer.transformationController!.value = Matrix4.identity()..scaleByDouble(4, 4, 1, 1);
      await tester.pump();
      // The viewer makes everything four times larger, the names are written a quarter as large.
      expect(fontOf(key), closeTo(far / 4, far / 4 * 0.25));
      expect(tester.takeException(), isNull);
    });

    testWidgets('closes with the button and with Esc, and never changes the game', (tester) async {
      final s = game();
      final before = jsonEncode(s.toJson());
      final data = dataOf(s);
      await tester.pumpWidget(host(data));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('World overview'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('world-overview-close')));
      await tester.pumpAndSettle();
      expect(find.text('World overview'), findsNothing);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('World overview'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('World overview'), findsNothing);

      expect(data.state, same(s));
      expect(jsonEncode(s.toJson()), before);
    });
  });

  group('opened from the map', () {
    GameMap map2d(GameState s, {VoidCallback? onOverview}) => GameMap(
          map: s.map,
          units: const [],
          buildings: const [],
          cameraPosition: const Position(x: 10, y: 10),
          explored: ExploredArea()..see(s, 'player'),
          onTileTap: (_) {},
          onUnitTap: (_) {},
          onBuildingTap: (_) {},
          onOverview: onOverview,
        );

    testWidgets('the 2D map has a button under the mini map', (tester) async {
      final s = game();
      var opened = 0;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: map2d(s))));
      expect(find.byKey(const ValueKey('world-overview-open')), findsNothing);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: map2d(s, onOverview: () => opened++))));
      await tester.tap(find.byKey(const ValueKey('world-overview-open')));
      expect(opened, 1);
    });

    testWidgets('the 3D map has it too', (tester) async {
      final s = game();
      var opened = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 600,
            child: GameMap3D.fromGameMap(map2d(s, onOverview: () => opened++)),
          ),
        ),
      ));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.byKey(const ValueKey('world-overview-open')));
      expect(opened, 1);
      expect(tester.takeException(), isNull);
    });
  });
}
