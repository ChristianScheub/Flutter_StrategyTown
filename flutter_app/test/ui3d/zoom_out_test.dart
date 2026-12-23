import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/render/ambient_clock.dart';
import 'package:flutter_city_frontend/ui3d/render/land_signs.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_field.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_coarse.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_layer_painter.dart' show TerrainLayerPainter;
import 'package:flutter_city_frontend/ui3d/render/territory_view.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_city_frontend/widgets/map_controller.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart' show ExploredArea;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

/// Zooming far out it is the same map: the same layers (the terrain at a far level with fewer points, and the same layer of things
/// and signs), the same projection, with less on it. No other picture of the world takes its place.
void main() {
  final map = TileMap(seed: 42);
  const view = Size(800, 600);

  /// A world without fog of war: the box of [half] tiles round the origin.
  ExploredArea world(int half) => ExploredArea()
    ..showAll = true
    ..box = (minX: -half, minY: -half, maxX: half, maxY: half);

  Building at(BuildingType type, int x, int y, [String owner = 'p']) => Building.create(type, Position(x: x, y: y), ownerID: owner);

  Widget host({
    ExploredArea? explored,
    GameMapController? controller,
    TileMap? tiles,
    List<Building> mine = const [],
    List<Building> rivals = const [],
    Position at = const Position(x: 0, y: 0),
    void Function(Position)? onTile,
    TerritoryView? territory,
    List<LandSign> landSigns = const [],
    bool landTint = false,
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
              territory: territory,
              landSigns: landSigns,
              landTint: landTint,
            ),
          ),
        ),
      );

  /// The painters of the map itself (not the mini map's), in drawing order.
  List<CustomPainter> layers(WidgetTester tester) => [
        for (final e in find.descendant(of: find.byType(GameMap3D), matching: find.byType(CustomPaint)).evaluate())
          if (e.findAncestorWidgetOfExactType<MiniMap3D>() == null && (e.widget as CustomPaint).painter != null) (e.widget as CustomPaint).painter!,
      ];
  T only<T extends CustomPainter>(WidgetTester tester) => layers(tester).whereType<T>().single;
  GameMap3DState stateOf(WidgetTester tester) => tester.state<GameMap3DState>(find.byType(GameMap3D));

  Future<void> frames(WidgetTester tester, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('a map that fits the screen at the old limit is drawn as ever: no far level', (tester) async {
    for (final explored in [null, world(12)]) {
      final controller = GameMapController();
      await tester.pumpWidget(host(controller: controller, explored: explored));
      controller.setZoom!(0.0001);
      await frames(tester);
      expect(stateOf(tester).camera.zoom, IsoCamera.minZoom);
      expect(layers(tester).whereType<TerrainCoarsePainter>(), isEmpty);
      expect(layers(tester).whereType<TerrainLayerPainter>(), hasLength(1));
      expect(layers(tester).whereType<ScenePainter>(), hasLength(1));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('zoomed out as far as the whole world it is still the map: the land at its far level and the layer of things, nothing else',
      (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller: controller, explored: world(150)));
    controller.setZoom!(0.0001);
    await frames(tester);
    final cam = stateOf(tester).camera;
    expect(cam.zoom, lessThan(0.06));
    expect(cam.zoom, cam.zoomFloor);
    expect(layers(tester).map((p) => p.runtimeType), [TerrainCoarsePainter, ScenePainter]);
    // The whole box is on the screen, tilted as the map is: a diamond twice as wide as it is high.
    final top = cam.worldToScreen(-150, -150), bottom = cam.worldToScreen(151, 151);
    final left = cam.worldToScreen(-150, 151), right = cam.worldToScreen(151, -150);
    expect(left.dx, greaterThanOrEqualTo(0));
    expect(right.dx, lessThanOrEqualTo(view.width));
    expect(top.dy, greaterThanOrEqualTo(0));
    expect(bottom.dy, lessThanOrEqualTo(view.height));
    expect(right.dx - left.dx, closeTo(2 * (bottom.dy - top.dy), 1e-6));
    expect(stateOf(tester).debugCoarse.built, greaterThan(0), reason: 'the land is really painted');
  });

  testWidgets('the far level takes over from the near terrain smoothly, the near one fading over it', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller: controller, explored: world(150)));
    controller.setZoom!(0.5 / IsoCamera.fromControllerZoomFactor);
    await frames(tester);
    expect(layers(tester).whereType<TerrainCoarsePainter>(), isEmpty, reason: 'near: the terrain alone');
    expect(find.byType(Opacity), findsNothing);
    controller.setZoom!(0.225 / IsoCamera.fromControllerZoomFactor);
    await frames(tester);
    final amount = stateOf(tester).camera.coarseAmount;
    expect(amount, inInclusiveRange(0.1, 0.9));
    expect(layers(tester).map((p) => p.runtimeType), [TerrainCoarsePainter, TerrainLayerPainter, ScenePainter]);
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, closeTo(1 - amount, 1e-9));
    expect(only<ScenePainter>(tester).overlay.territoryFade, closeTo(1 - amount, 1e-9), reason: 'the borders fade with the near land');
    controller.setZoom!(0.18 / IsoCamera.fromControllerZoomFactor);
    await frames(tester);
    expect(layers(tester).map((p) => p.runtimeType), [TerrainCoarsePainter, ScenePainter]);
    expect(find.byType(Opacity), findsNothing);
  });

  testWidgets('the further out the less stands on the map, until the land alone is there', (tester) async {
    final controller = GameMapController();
    final mine = [at(BuildingType.cityCenter, 0, 0), for (var i = 1; i < 30; i++) at(BuildingType.farm, i % 6, 2 + i ~/ 6)];
    await tester.pumpWidget(host(controller: controller, explored: world(150), mine: mine));
    List<SceneObject> shown() => only<ScenePainter>(tester).scene;
    Future<void> zoomTo(double zoom) async {
      controller.setZoom!(zoom / IsoCamera.fromControllerZoomFactor);
      await frames(tester);
    }

    await zoomTo(1.0);
    expect(shown(), hasLength(30));
    await zoomTo(0.2);
    expect(shown().map((o) => o.building!.type).toSet(), {BuildingType.cityCenter}, reason: 'the farms are gone, the city is there');
    await zoomTo(0.0001);
    expect(shown(), isEmpty, reason: 'a city a few pixels wide is gone too');
  });

  testWidgets('with fog of war the far levels get what has been explored', (tester) async {
    final found = [for (final (x, y) in [(-120, 0), (120, 0), (0, -120), (0, 120)]) at(BuildingType.cityCenter, x, y)];
    final explored = ExploredArea()..see(GameState.empty().copyWith(buildings: found), 'p');
    final controller = GameMapController();
    await tester.pumpWidget(host(controller: controller, explored: explored, mine: found));
    controller.setZoom!(0.0001);
    await frames(tester);
    final seen = only<TerrainCoarsePainter>(tester).seen!;
    expect(seen(120, 0), isTrue);
    expect(seen(60, 60), isFalse, reason: 'not explored: dark');
  });

  testWidgets('a harvest or a building does not make the far land again, a change of the kind of land does', (tester) async {
    final controller = GameMapController();
    var tiles = TileMap(seed: 42);
    Future<void> show() async {
      await tester.pumpWidget(host(controller: controller, explored: world(150), tiles: tiles));
      await frames(tester, 3);
    }

    await show();
    controller.setZoom!(0.0001);
    await frames(tester);
    final coarse = stateOf(tester).debugCoarse;
    for (var i = 0; i < 400 && coarse.pending > 0; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(coarse.pending, 0);
    final made = coarse.built;
    final tile = tiles.getTileAt(0, 0);
    tiles = tiles.withTile(tile.copyWith(hasBuilding: true));
    await show();
    expect(coarse.built, made, reason: 'the kind of land is the same');
    tiles = tiles.withTile(Tile(position: const Position(x: 0, y: 0), type: tile.type == TileType.water ? TileType.grass : TileType.water));
    await show();
    expect(coarse.built, greaterThan(made));
  });

  testWidgets('a tap far out zooms in on the place instead of selecting', (tester) async {
    final controller = GameMapController();
    final taps = <Position>[];
    await tester.pumpWidget(host(controller: controller, explored: world(150), onTile: taps.add));
    controller.setZoom!(0.0001);
    await frames(tester);
    final cam = stateOf(tester).camera;
    const point = Offset(600, 200);
    final (x, y) = cam.screenToGround(point);
    await tester.tapAt(tester.getTopLeft(find.byType(GameMap3D)) + point);
    await frames(tester, 12); // (the flight takes 450 ms, a frame moves it by 50 ms at most)
    expect(taps, isEmpty, reason: 'nothing selected');
    final after = stateOf(tester).camera;
    expect(after.zoom, closeTo(0.35, 1e-3));
    expect(after.centerX, closeTo(x, 0.5));
    expect(after.centerY, closeTo(y, 0.5));
    expect(layers(tester).whereType<TerrainCoarsePainter>(), isEmpty, reason: 'back near');
  });

  testWidgets('the flight of that tap is seen frame by frame, also when one frame takes very long (the first one with the terrain)',
      (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller: controller, explored: world(150)));
    controller.setZoom!(0.0001);
    await frames(tester);
    await tester.tapAt(tester.getTopLeft(find.byType(GameMap3D)) + const Offset(600, 200));
    await tester.pump(); // the flight starts
    final start = stateOf(tester).camera.zoom;
    // A frame that takes two seconds: the flight (450 ms) would be over with it. It is not: it takes a step of at most 50 ms.
    await tester.pump(const Duration(seconds: 2));
    final stalled = stateOf(tester).camera.zoom;
    expect(stalled, lessThan(0.35 * 0.95), reason: 'the flight is still on after a frame of two seconds');
    expect(stalled, greaterThanOrEqualTo(start));
    var last = stalled;
    var steps = 0;
    for (; steps < 60 && stateOf(tester).camera.zoom < 0.35 - 1e-3; steps++) {
      await tester.pump(const Duration(milliseconds: 16));
      final z = stateOf(tester).camera.zoom;
      expect(z, greaterThanOrEqualTo(last));
      expect(z / last, lessThan(1.35), reason: 'no jump in a step of 16 ms');
      last = z;
    }
    expect(stateOf(tester).camera.zoom, closeTo(0.35, 1e-3));
    expect(steps, greaterThan(3));
  });

  testWidgets('a person who asked for no motion gets the view at once: no flight', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final controller = GameMapController();
    await tester.pumpWidget(host(controller: controller, explored: world(150)));
    controller.setZoom!(0.0001);
    await frames(tester);
    await tester.tapAt(tester.getTopLeft(find.byType(GameMap3D)) + const Offset(600, 200));
    await tester.pump();
    expect(stateOf(tester).camera.zoom, closeTo(0.35, 1e-3));
  });

  testWidgets('a chunk of the near terrain that is not made yet shows the far level of the same land', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller: controller, explored: world(150)));
    await frames(tester, 3);
    final standIn = only<TerrainLayerPainter>(tester).standIn!;
    Canvas canvas() => Canvas(ui.PictureRecorder());
    expect(standIn(canvas(), 20, 20, true), isTrue, reason: 'it makes the land of that chunk');
    expect(standIn(canvas(), 21, 20, false), isFalse, reason: 'not made and no time left: nothing');
    expect(standIn(canvas(), 20, 20, false), isTrue, reason: 'made before: drawn');
  });

  testWidgets('a drag far out cannot lose the world', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller: controller, explored: world(150)));
    controller.setZoom!(0.0001);
    await frames(tester);
    final cam = stateOf(tester).camera;
    await tester.dragFrom(tester.getCenter(find.byType(GameMap3D)), const Offset(700, 500));
    await frames(tester, 10);
    // (the world is a diamond on the screen; it is smaller than the screen up and down, so it stays in the middle)
    final top = cam.worldToScreen(-150, -150), bottom = cam.worldToScreen(151, 151);
    final left = cam.worldToScreen(-150, 151), right = cam.worldToScreen(151, -150);
    expect(left.dx, lessThanOrEqualTo(0.15 * view.width + 1), reason: 'at most 15 % empty on the left');
    expect(right.dx, greaterThan(0));
    expect((top.dy + bottom.dy) / 2, closeTo(view.height / 2, 1));
  });

  testWidgets('the zoom floor follows the shown world', (tester) async {
    await tester.pumpWidget(host(explored: world(150)));
    await frames(tester, 2);
    final small = stateOf(tester).camera.zoomFloor;
    await tester.pumpWidget(host(explored: world(400)));
    await frames(tester, 2);
    expect(stateOf(tester).camera.zoomFloor, lessThan(small));
    // A world that is only explored (fog of war) counts by the tiles explored.
    final explored = ExploredArea()..see(GameState.empty().copyWith(buildings: [at(BuildingType.cityCenter, 0, 0)]), 'p');
    await tester.pumpWidget(host(explored: explored, mine: [at(BuildingType.cityCenter, 0, 0)]));
    await frames(tester, 2);
    expect(stateOf(tester).camera.zoomFloor, IsoCamera.minZoom, reason: 'the explored area fits at the old limit');
  });

  testWidgets('keeps drawing and taking taps as before where the zoom is near', (tester) async {
    final taps = <Position>[];
    await tester.pumpWidget(host(explored: world(150), onTile: taps.add));
    await frames(tester, 3);
    await tester.tapAt(tester.getCenter(find.byType(GameMap3D)));
    await tester.pump();
    expect(taps, hasLength(1));
  });

  testWidgets('a scenario of any size: the same map with its land and names, the land in the ground where it is too far for lines',
      (tester) async {
    for (final scenario in [europe2020, europeMedieval]) {
      GameRng.seed(5);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(gameStarterProvider).startNow(scenario, const GameSetup(levels: ['easy']), faction: scenario == europe2020 ? 'DEU' : 'FRA');
      final s = c.read(gameStateProvider);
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
        tiles: s.map,
        explored: explored,
        mine: s.buildings.where((b) => b.ownerID == me).toList(),
        rivals: s.buildings.where((b) => b.ownerID != me).toList(),
        at: s.cameraPosition,
        territory: land,
        landSigns: signs,
      ));
      controller.setZoom!(1.0);
      await frames(tester);
      final near = only<ScenePainter>(tester).overlay;
      expect(near.territory, same(land), reason: 'close up the borders are drawn');
      expect(near.territoryFade, 1);
      final before = s.map.madeTileCount;
      controller.setZoom!(0.0001);
      await frames(tester);
      expect(layers(tester).map((p) => p.runtimeType), [TerrainCoarsePainter, ScenePainter]);
      final far = only<ScenePainter>(tester).overlay;
      expect(far.territory, isNull, reason: 'far out the ground holds the land itself');
      expect(far.landSigns, same(signs), reason: 'the same names as close up');
      final ground = only<TerrainCoarsePainter>(tester).land!;
      expect(ground.ownerAt(s.cameraPosition.x, s.cameraPosition.y), me);
      expect(ground.tint, CoarseLand.plain, reason: 'far out the land is coloured by its owner, the switch or not');
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // (a few for the heights under the signs; the whole world would be over a million)
      expect(s.map.madeTileCount, lessThan(before + 5000), reason: 'looking at the whole world keeps no tiles');
      await tester.pumpWidget(host(
          controller: controller, tiles: s.map, explored: explored, at: s.cameraPosition, territory: land, landSigns: signs, landTint: true));
      await frames(tester, 2);
      expect(only<TerrainCoarsePainter>(tester).land!.tint, CoarseLand.strong);
      expect(only<TerrainCoarsePainter>(tester).land!.stamp, isNot(ground.stamp));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('far out a sign that has no room beside the others is left out', (tester) async {
    LandSign sign(String name, int tiles, int x, int y) =>
        LandSign(at: Position(x: x, y: y), owner: name, name: name, status: null, open: false, passage: false, tiles: tiles);
    final camera = IsoCamera.atTile(0, 0, zoom: 0.15, viewport: view);
    Future<List<int>> picture(List<LandSign> signs) async {
      final recorder = ui.PictureRecorder();
      final clock = AmbientClock();
      addTearDown(clock.dispose);
      ScenePainter(
        camera: camera,
        scene: const [],
        field: TerrainField((x, y) => Tile(position: Position(x: x, y: y), type: TileType.grass)),
        overlay: SceneOverlay(landSigns: signs),
        colors: OwnerColors.of(const []),
        models: ModelPainter(),
        clock: clock,
        onError: (e, s) => throw e,
      ).paint(Canvas(recorder), view);
      final image = (await tester.runAsync(() => recorder.endRecording().toImage(view.width.toInt(), view.height.toInt())))!;
      return (await tester.runAsync(() => image.toByteData()))!.buffer.asUint8List();
    }

    final big = sign('Grossland', 3000, 0, 0);
    final alone = await picture([big]);
    expect(await picture([big, sign('Kleinland', 2000, 0, 0)]), alone, reason: 'no room: left out');
    expect(await picture([sign('Kleinland', 2000, 0, 0), big]), alone, reason: 'the larger first, in any order');
    expect(await picture([big, sign('Fern', 2000, 30, -30)]), isNot(alone), reason: 'room beside it: drawn');
  });

  test('far out the signs of the pieces of land show by their size, the own land first; close up all of them', () {
    double at(double zoom, int tiles, {bool own = false}) => ScenePainter.signVisibility(zoom, tiles, own: own);
    expect(at(1.0, 14), 1);
    expect(at(IsoCamera.detailStart, 14), 1);
    expect(at(0.03, 100), 0, reason: 'a small piece far out');
    expect(ScenePainter.signScale(1.0), 1);
    expect(ScenePainter.signScale(0.01), closeTo(0.75, 1e-9), reason: 'smaller far out');
    expect(at(0.012, 20000), 1, reason: 'a large country is named even with the whole world on a phone');
    expect(at(0.012, 3000, own: true), greaterThan(at(0.012, 3000)), reason: 'the own land is named earlier');
    for (final tiles in [200, 3000, 20000]) {
      var last = 0.0;
      for (var z = 0.005; z < IsoCamera.detailStart; z += 0.001) {
        final v = at(z, tiles);
        expect(v, greaterThanOrEqualTo(last - 1e-9), reason: 'never less when zoomed in: $tiles at $z');
        last = v;
      }
    }
  });
}
