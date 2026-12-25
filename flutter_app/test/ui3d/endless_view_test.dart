// Looking around in an endless world: without fog of war what was on the screen belongs to the shown world (mini map,
// overview, how far the view zooms out), up to a limit; with fog of war looking shows nothing new.
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart' show ExploredArea;
import 'package:flutter_city_frontend/widgets/map_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../auto_harvest/test_world.dart';

void main() {
  final own = MapShapes.generate(const MapRecipe(shape: MapShape.island, seed: 4, size: 96), name: 'Own');
  final map = TileMap.drawn(own, seed: 7, endless: true);
  const view = Size(390, 700);

  GameState game({bool fog = false}) => world(map, [unitAt(UnitType.settler, 0, 0)], buildings: const []).copyWith(fogOfWar: fog);

  ExploredArea shown({bool fog = false}) {
    final s = game(fog: fog);
    return ExploredArea()
      ..see(s, 'player')
      ..showWorld(s);
  }

  int width(ExploredArea e) => e.frameMaxX - e.frameMinX;

  test('the whole map of the player is there from the start, and looking around adds to it up to the limit', () {
    final e = shown();
    final frame = own.frame;
    expect(e.frameMinX, lessThanOrEqualTo(frame.minX));
    expect(e.frameMaxX, greaterThanOrEqualTo(frame.maxX));
    final limit = e.limit!;
    expect(limit.maxX - limit.minX, ExploredArea.lookSide);

    expect(e.lookAt(frame.minX, 0, 0, 5), isFalse, reason: 'already shown');
    final before = width(e);
    expect(e.lookAt(90, 0, 101, 5), isTrue);
    expect(width(e), greaterThan(before));
    expect(e.frameMaxX % ExploredArea.lookStep, 0, reason: 'grows in steps');
    e.lookAt(-5000, -5000, 5000, 5000);
    for (var i = 0; i < 3; i++) {
      e.lookAt(-5000, -5000, 5000, 5000);
    }
    expect(width(e), ExploredArea.lookSide, reason: 'it ends there');
    expect((e.frameMinX, e.frameMaxX, e.frameMinY, e.frameMaxY), (e.limit!.minX, e.limit!.maxX, e.limit!.minY, e.limit!.maxY));

    // A unit walking off does not take away what was shown.
    final west = e.frameMinX;
    final far = game().copyWith(units: [unitAt(UnitType.settler, 300, 0)]);
    e
      ..see(far, 'player')
      ..showWorld(far);
    expect(e.frameMinX, west);
    e
      ..clear()
      ..see(game(), 'player')
      ..showWorld(game())
      ..lookAt(90, 0, 101, 5);
    for (var i = 0; i < 3; i++) {
      e.lookAt(-5000, -5000, 5000, 5000);
    }

    // The game goes on: what was looked at stays; a save keeps it.
    e.showWorld(game());
    expect(width(e), ExploredArea.lookSide);
    final again = ExploredArea()
      ..restore(e.toJson())
      ..restoreViewed(e.viewedToJson)
      ..showWorld(game());
    expect(width(again), ExploredArea.lookSide);
    again
      ..restoreViewed([1, 2])
      ..showWorld(game());
    expect(width(again), before);
    e.clear();
    expect(e.viewedToJson, isNull);
  });

  test('with fog of war looking shows nothing', () {
    final e = shown(fog: true);
    expect(e.limit, isNull);
    expect(e.lookAt(-100, -100, 100, 100), isFalse);
    expect(e.viewedToJson, isNull);
  });

  testWidgets('what a drag showed is kept, held still before lifting and with a build right after', (tester) async {
    tester.view.physicalSize = view;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final hold in [true, false]) {
      final e = shown();
      final controller = GameMapController();
      Widget map3d(Position? selected) => MaterialApp(
            home: Scaffold(
              body: GameMap3D(
                controller: controller,
                map: map,
                units: const [],
                buildings: const [],
                cameraPosition: const Position(x: 0, y: 0),
                selectedTilePosition: selected,
                explored: e,
                onTileTap: (_) {},
                onUnitTap: (_) {},
                onBuildingTap: (_) {},
              ),
            ),
          );
      await tester.pumpWidget(map3d(null));
      controller.setZoom!(0.25);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final before = (e.frameMinX, e.frameMaxX, e.frameMinY, e.frameMaxY);
      final finger = await tester.startGesture(const Offset(350, 600));
      for (var i = 0; i < 20; i++) {
        await finger.moveBy(const Offset(-15, -20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      if (hold) await tester.pump(const Duration(milliseconds: 500));
      await finger.up();
      await tester.pump(const Duration(milliseconds: 100));
      if (!hold) await tester.pumpWidget(map3d(const Position(x: 1, y: 1)));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect((e.frameMinX, e.frameMaxX, e.frameMinY, e.frameMaxY), isNot(before), reason: 'hold $hold');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the map zooms out beyond what is shown, which then grows, and ends at the limit', (tester) async {
    tester.view.physicalSize = view;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final fog in [false, true]) {
      final e = shown(fog: fog);
      final before = width(e);
      final controller = GameMapController();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: GameMap3D(
            controller: controller,
            map: map,
            units: const [],
            buildings: const [],
            cameraPosition: const Position(x: 0, y: 0),
            explored: e,
            onTileTap: (_) {},
            onUnitTap: (_) {},
            onBuildingTap: (_) {},
          ),
        ),
      ));
      Future<void> frames() async {
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await frames();
      final camera = tester.state<GameMap3DState>(find.byType(GameMap3D)).camera;
      final floorBefore = camera.fitZoom(Rect.fromLTRB(e.frameMinX.toDouble(), e.frameMinY.toDouble(), e.frameMaxX + 1.0, e.frameMaxY + 1.0));
      controller.setZoom!(0.0001);
      await frames();
      expect(camera.zoom, camera.zoomFloor);
      if (fog) {
        expect(width(e), before);
        expect(camera.zoom, greaterThanOrEqualTo(floorBefore - 1e-9));
      } else {
        expect(camera.zoom, lessThan(floorBefore));
        expect(camera.zoom, lessThan(IsoCamera.minZoom));
        expect(width(e), ExploredArea.lookSide);
        // A jump far away ends at the limit.
        controller.jumpToPosition!(const Position(x: 900, y: 900));
        await frames();
        expect(camera.centerX, lessThanOrEqualTo(e.limit!.maxX + 1.0));
        expect(camera.centerY, lessThanOrEqualTo(e.limit!.maxY + 1.0));
      }
      // Where the camera looks is on the mini map: far off with fog of war, and at the limit without.
      controller.jumpToPosition!(const Position(x: 120, y: -90));
      await frames();
      final mini = tester.widget<MiniMap3D>(find.byType(MiniMap3D));
      expect(mini.view.held, !fog);
      final box = tester.getSize(find.byType(MiniMap3D));
      final fit = tester.state<State<MiniMap3D>>(find.byType(MiniMap3D));
      final at = (fit as dynamic).debugFit().toBox(mini.view.centre.dx, mini.view.centre.dy) as Offset;
      expect((Offset.zero & box).contains(at), isTrue, reason: 'fog $fog: $at in $box');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
