// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/hud/faction_view.dart';
import 'package:flutter_city_frontend/ui3d/render/far_world_painter.dart';
import 'package:flutter_city_frontend/ui3d/render/land_signs.dart';
import 'package:flutter_city_frontend/ui3d/render/territory_view.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart' show ScenePainter;
import 'package:flutter_city_frontend/ui3d/render/terrain_layer_painter.dart' show TerrainLayerPainter;
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/game_map.dart';
import 'package:flutter_city_frontend/widgets/mini_map.dart' show ExploredArea;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

/// Zooming far out: the map zooms out until the whole shown world is on the screen, the picture of
/// the world fades in over the terrain, the world turns upright, and a tap there zooms in.
void main() {
  final map = TileMap(seed: 42);
  const view = Size(800, 600);

  /// A world without fog of war: the box of [half] tiles round the origin.
  ExploredArea world(int half) => ExploredArea()
    ..showAll = true
    ..box = (minX: -half, minY: -half, maxX: half, maxY: half);

  Building city(int x, int y, String owner) => Building.create(BuildingType.cityCenter, Position(x: x, y: y), ownerID: owner);

  Widget host({
    ExploredArea? explored,
    GameMapController? controller,
    TileMap? tiles,
    List<Building> mine = const [],
    List<Building> rivals = const [],
    Position at = const Position(x: 0, y: 0),
    void Function(Position)? onTile,
    FactionView? factions,
    TerritoryView? territory,
    List<LandSign> landSigns = const [],
  }) =>
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: view.width,
            height: view.height,
            child: GameMap3D(
              controller: controller,
              map: tiles ?? map,
              units: const [],
              buildings: mine,
              enemyBuildings: rivals,
              cameraPosition: at,
              explored: explored,
              onTileTap: onTile ?? (_) {},
              onUnitTap: (_) {},
              onBuildingTap: (_) {},
              factions: factions,
              territory: territory,
              landSigns: landSigns,
            ),
          ),
        ),
      );

  bool has<T extends CustomPainter>() => find.byWidgetPredicate((w) => w is CustomPaint && w.painter is T).evaluate().isNotEmpty;
  FarWorldPainter far(WidgetTester tester) =>
      tester.widget<CustomPaint>(find.byKey(const ValueKey('far-view'))).painter! as FarWorldPainter;
  GameMap3DState stateOf(WidgetTester tester) => tester.state<GameMap3DState>(find.byType(GameMap3D));

  Future<void> frames(WidgetTester tester, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('a map without a shown world keeps its old zoom range and has no far view', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller: controller));
    controller.setZoom!(0.0001);
    await frames(tester);
    final cam = stateOf(tester).camera;
    expect(cam.zoomFloor, IsoCamera.minZoom);
    expect(cam.zoom, IsoCamera.minZoom);
    expect(find.byKey(const ValueKey('far-view')), findsNothing);
    expect(has<TerrainLayerPainter>(), isTrue);
    expect(has<ScenePainter>(), isTrue);
  });

  testWidgets('a small world fits at the old limit: no more range, no far view', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller: controller, explored: world(12)));
    controller.setZoom!(0.0001);
    await frames(tester);
    expect(stateOf(tester).camera.zoom, IsoCamera.minZoom);
    expect(find.byKey(const ValueKey('far-view')), findsNothing);
  });

  testWidgets('zooms out until the whole shown world is on the screen, flat, without terrain', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller: controller, explored: world(150)));
    controller.setZoom!(0.0001);
    await frames(tester);
    final cam = stateOf(tester).camera;
    expect(cam.zoom, lessThan(0.06));
    expect(cam.zoom, cam.zoomFloor);
    expect(cam.farAmount, 1);
    expect(cam.flatten, 1);
    // The terrain and what stands on it are gone; only the far view draws.
    expect(find.byKey(const ValueKey('far-view')), findsOneWidget);
    expect(has<TerrainLayerPainter>(), isFalse);
    expect(has<ScenePainter>(), isFalse);
    // The whole box (151.. tiles wide) is on the screen, upright.
    final tl = cam.worldToScreen(-150, -150), br = cam.worldToScreen(151, 151);
    expect(tl.dx, greaterThanOrEqualTo(0));
    expect(tl.dy, greaterThanOrEqualTo(0));
    expect(br.dx, lessThanOrEqualTo(view.width));
    expect(br.dy, lessThanOrEqualTo(view.height));
    expect(br.dx - tl.dx, closeTo(br.dy - tl.dy, 1e-6), reason: 'square tiles');
    expect(br.dy - tl.dy, greaterThan(0.8 * view.height), reason: 'and large: not much room to spare');
  });

  testWidgets('the far view fades in over the terrain, which fades out with what stands on it', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller: controller, explored: world(150), mine: [city(2, 2, 'p')]));
    controller.setZoom!(0.5 / IsoCamera.fromFlatZoom);
    await frames(tester);
    expect(find.byKey(const ValueKey('far-view')), findsNothing, reason: 'near: nothing of the far view');
    expect(find.byType(Opacity), findsNothing);
    controller.setZoom!(0.19 / IsoCamera.fromFlatZoom);
    await frames(tester);
    final amount = stateOf(tester).camera.farAmount;
    expect(amount, inInclusiveRange(0.1, 0.9));
    expect(find.byKey(const ValueKey('far-view')), findsOneWidget);
    expect(has<TerrainLayerPainter>(), isTrue, reason: 'the terrain shows through');
    expect(far(tester).amount, amount);
    final fade = tester.widget<Opacity>(find.byType(Opacity));
    expect(fade.opacity, closeTo(1 - amount, 1e-9));
    controller.setZoom!(0.14 / IsoCamera.fromFlatZoom);
    await frames(tester);
    expect(has<TerrainLayerPainter>(), isFalse, reason: 'complete: the terrain is not drawn any more');
    expect(find.byType(Opacity), findsNothing);
  });

  testWidgets('the far view marks the cities: own ones, and the rival ones the display shows', (tester) async {
    final controller = GameMapController();
    final mine = [city(0, 0, 'p'), city(5, 5, 'p')];
    final rivals = [city(40, 0, 'q'), city(-40, 30, 'q'), Building.create(BuildingType.farm, const Position(x: 3, y: 3), ownerID: 'q')];
    await tester.pumpWidget(host(controller: controller, explored: world(150), mine: mine, rivals: rivals));
    controller.setZoom!(0.0001);
    await frames(tester);
    final cities = far(tester).cities;
    expect(cities.where((c) => c.own).map((c) => c.at), unorderedEquals([const Position(x: 0, y: 0), const Position(x: 5, y: 5)]));
    expect(cities.where((c) => !c.own).map((c) => c.at), unorderedEquals([const Position(x: 40, y: 0), const Position(x: -40, y: 30)]),
        reason: 'only cities, a farm is none');
    expect(far(tester).labels, isEmpty, reason: 'no countries outside the Europe scenario');
  });

  testWidgets('a tap on the far view zooms in on the place instead of selecting', (tester) async {
    final controller = GameMapController();
    final taps = <Position>[];
    await tester.pumpWidget(host(controller: controller, explored: world(150), onTile: taps.add));
    controller.setZoom!(0.0001);
    await frames(tester);
    final cam = stateOf(tester).camera;
    final topLeft = tester.getTopLeft(find.byType(GameMap3D));
    const point = Offset(600, 200);
    final (x, y) = cam.screenToGround(point);
    await tester.tapAt(topLeft + point);
    await frames(tester, 8);
    expect(taps, isEmpty, reason: 'nothing selected');
    final after = stateOf(tester).camera;
    expect(after.zoom, closeTo(0.35, 1e-3));
    expect(after.centerX, closeTo(x, 0.5));
    expect(after.centerY, closeTo(y, 0.5));
    expect(find.byKey(const ValueKey('far-view')), findsNothing, reason: 'back near');
  });

  testWidgets('a drag in the far view cannot lose the world', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller: controller, explored: world(150)));
    controller.setZoom!(0.0001);
    await frames(tester);
    final cam = stateOf(tester).camera;
    // Drag the world far off to the right and down.
    await tester.dragFrom(tester.getCenter(find.byType(GameMap3D)), const Offset(700, 500));
    await frames(tester, 10);
    final tl = cam.worldToScreen(-150, -150), br = cam.worldToScreen(151, 151);
    expect(tl.dx, lessThanOrEqualTo(0.15 * view.width + 1), reason: 'at most 15 % empty on the left');
    expect(tl.dy, lessThanOrEqualTo(0.15 * view.height + 1));
    expect(br.dx, greaterThan(0));
    expect(br.dy, greaterThan(0));
  });

  testWidgets('the zoom floor follows the shown world', (tester) async {
    await tester.pumpWidget(host(explored: world(150)));
    await frames(tester, 2);
    final small = stateOf(tester).camera.zoomFloor;
    await tester.pumpWidget(host(explored: world(400)));
    await frames(tester, 2);
    expect(stateOf(tester).camera.zoomFloor, lessThan(small));
    // A world that is only explored (fog of war) counts by the tiles explored.
    final explored = ExploredArea()..see(GameState.empty().copyWith(buildings: [city(0, 0, 'p')]), 'p');
    await tester.pumpWidget(host(explored: explored, mine: [city(0, 0, 'p')]));
    await frames(tester, 2);
    expect(stateOf(tester).camera.zoomFloor, IsoCamera.minZoom, reason: 'the explored area fits at the old limit');
  });

  testWidgets('keeps drawing and taking taps as before where the zoom is near', (tester) async {
    final taps = <Position>[];
    await tester.pumpWidget(host(explored: world(150), onTile: taps.add));
    await frames(tester, 3);
    expect(find.byKey(const ValueKey('far-view')), findsNothing);
    await tester.tapAt(tester.getCenter(find.byType(GameMap3D)));
    await tester.pump();
    expect(taps, hasLength(1));
  });

  testWidgets('names the lands the map shows (the same signs), the own one first, and marks the cities with their level', (tester) async {
    GameRng.seed(5);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStarterProvider).startNow(europe2020, const GameSetup(levels: ['easy']), faction: 'DEU');
    final s = c.read(gameStateProvider);
    final factions = FactionView.of(s, FactionTables.of(europe2020, s.regionLayer!))!;
    final me = s.currentPlayerId;
    final explored = ExploredArea()
      ..see(s, me)
      ..showWorld(s);
    final land = TerritoryView.of(s, me)!;
    final signs = LandSigns.of(s, me, land);
    expect(signs, isNotEmpty);
    final controller = GameMapController();
    await tester.pumpWidget(host(
      controller: controller,
      factions: factions,
      territory: land,
      landSigns: signs,
      tiles: s.map,
      explored: explored,
      mine: s.buildings.where((b) => b.ownerID == me).toList(),
      rivals: s.buildings.where((b) => b.ownerID != me).toList(),
      at: s.cameraPosition,
    ));
    controller.setZoom!(0.0001);
    await frames(tester);
    final p = far(tester);
    expect(p.labels, hasLength(signs.length), reason: 'a name for each piece of land of the map, not for each country of a table');
    expect(p.labels.where((l) => l.own).map((l) => l.text).toSet(), {'Germany'});
    expect(p.labels.every((l) => l.size >= TerritoryView.minPiece), isTrue);
    expect(p.cities.where((x) => x.own), hasLength(s.buildings.where((b) => b.ownerID == me && b.type == BuildingType.cityCenter).length));
    expect(p.cities, hasLength(s.buildings.where((b) => b.type == BuildingType.cityCenter).length));
    expect(p.image, isNotNull, reason: 'the picture of Europe is made');
    final frame = s.map.frame!;
    expect(p.imageTiles.width, frame.width);
    // The whole of Europe is on the screen.
    final cam = stateOf(tester).camera;
    final tl = cam.worldToScreen(frame.originX.toDouble(), frame.originY.toDouble());
    final br = cam.worldToScreen((frame.originX + frame.width).toDouble(), (frame.originY + frame.height).toDouble());
    expect(tl.dx, greaterThanOrEqualTo(0));
    expect(br.dx, lessThanOrEqualTo(view.width));
    expect(br.dy, lessThanOrEqualTo(view.height));
  });

  group('the detail of the far view fades smoothly with the zoom, each piece by its own size', () {
    test('the marks of the cities of the others fade out step by step, the sooner the smaller the city', () {
      double at(double perTile, int level) => FarWorldPainter.cityVisibility(perTile, level);
      for (final level in [1, 3, 10]) {
        var last = 0.0;
        for (var t = 0.0; t <= 4.0; t += 0.01) {
          final v = at(t, level);
          expect(v, inInclusiveRange(0.0, 1.0));
          expect(v, greaterThanOrEqualTo(last), reason: 'never less when zoomed in: $level at $t');
          expect(v - last, lessThan(0.07), reason: 'no jump: level $level at $t');
          last = v;
        }
        expect(at(0.1, level), 0.0, reason: 'nothing far out');
        expect(at(4.0, level), 1.0, reason: 'all of it near by');
      }
      expect(at(1.2, 1), lessThan(at(1.2, 5)), reason: 'a larger city stays visible further out');
      expect(at(1.2, 5), lessThan(at(1.2, 10)));
      expect(at(1.45, 3), lessThan(0.3), reason: 'with all of Europe on the screen the small cities are hardly there (a tile is about 1.45 pixels)');
    });

    test('the names of the lands fade out step by step, the sooner the smaller the land', () {
      double at(double perTile, int tiles) => FarWorldPainter.labelVisibility(perTile, tiles);
      for (final tiles in [14, 400, 20000]) {
        var last = 0.0;
        for (var t = 0.0; t <= 20.0; t += 0.01) {
          final v = at(t, tiles);
          expect(v, inInclusiveRange(0.0, 1.0));
          expect(v, greaterThanOrEqualTo(last));
          expect(v - last, lessThan(0.1), reason: '$tiles tiles at $t');
          last = v;
        }
        expect(at(0.01, tiles), 0.0);
      }
      expect(at(1.2, 400), lessThan(at(1.2, 20000)), reason: 'the name of a large land stays further out');
      expect(at(1.2, 20000), 1.0, reason: 'a large country is named with all of Europe on the screen');
    });

    testWidgets('the same far view in every game: a game without a scenario lays its land over the picture too', (tester) async {
      GameRng.seed(3);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStarterProvider).startNow(Scenario.free, const GameSetup(levels: ['easy']));
      // (the free game starts with a settler: a city gives the land)
      final start = c.read(gameStateProvider);
      final me = start.currentPlayerId;
      final s = start.copyWith(buildings: [
        ...start.buildings,
        Building.create(BuildingType.cityCenter, start.units.firstWhere((u) => u.ownerID == me).position, ownerID: me),
      ]);
      final explored = ExploredArea()
        ..see(s, me)
        ..showWorld(s);
      final land = TerritoryView.of(s, me)!;
      final controller = GameMapController();
      await tester.pumpWidget(host(
        controller: controller,
        territory: land,
        landSigns: LandSigns.of(s, me, land),
        tiles: s.map,
        explored: explored,
        mine: s.buildings.where((b) => b.ownerID == me).toList(),
        rivals: s.buildings.where((b) => b.ownerID != me).toList(),
        at: s.cameraPosition,
      ));
      controller.setZoom!(0.0001);
      await frames(tester);
      final p = far(tester);
      expect(p.image, isNotNull);
      expect(p.labels.where((l) => l.own), isNotEmpty, reason: 'the own land is named, without any table of countries');
    });
  });
}
