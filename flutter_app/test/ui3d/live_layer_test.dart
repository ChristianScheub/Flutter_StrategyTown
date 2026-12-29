import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/render/ambient_clock.dart';
import 'package:flutter_city_frontend/ui3d/render/live_layer.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/profile.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart';
import 'package:flutter_city_frontend/ui3d/render/water_fx.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/map_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

class _At extends AmbientClock {
  _At(this.at);
  final double at;
  @override
  double get seconds => at;
}

/// While the map only shows its small movements, it is kept as one image and only a layer with what moves is painted on
/// the ticks of the clock.
void main() {
  const size = Size(640, 480);

  final ground = FakeMap();
  for (var x = 0; x < 24; x++) {
    for (var y = 0; y < 24; y++) {
      if (x >= 12) ground.set(x, y, TileType.water);
    }
  }

  Building built(BuildingType type, int x, int y) => Building.create(type, Position(x: x, y: y), ownerID: 'me');
  TestUnit unit(String id, int x, int y, UnitType type, [String owner = 'me']) =>
      TestUnit(id: id, position: Position(x: x, y: y), ownerID: owner, type: type);

  // A dense town by the water: flags, a mill, ships, troops behind and before the chosen one.
  final buildings = [
    built(BuildingType.cityCenter, 10, 10),
    built(BuildingType.housing, 11, 10),
    built(BuildingType.housing, 11, 11),
    built(BuildingType.farm, 9, 10),
    built(BuildingType.warehouse, 10, 9),
    built(BuildingType.barracks, 10, 11),
    built(BuildingType.sawmill, 9, 9),
    built(BuildingType.mill, 8, 11),
    built(BuildingType.housing, 9, 11),
    built(BuildingType.harbour, 11, 8),
    built(BuildingType.housing, 4, 9),
  ];
  final units = [
    unit('chosen', 9, 12, UnitType.settler),
    unit('before', 10, 12, UnitType.knight),
    unit('behind', 8, 12, UnitType.knight),
    unit('ship', 13, 10, UnitType.warship),
    unit('troop1', 7, 9, UnitType.pikeman),
    unit('troop2', 7, 9, UnitType.pikeman),
  ];

  Future<List<int>> pixels(void Function(Canvas canvas) draw) async {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    final picture = recorder.endRecording();
    final image = await picture.toImage(size.width.toInt(), size.height.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    picture.dispose();
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  // A painter turns to images of the models once the zoom has stood for a quarter of a second of real time. Between two
  // paints of one comparison that may or may not have passed, so each comparison says which of the two it draws with.
  ModelPainter painting({required bool images}) => images
      ? ModelPainter(spriteSettleMs: 0, spriteBudgetUs: 1 << 30, spriteMaxPerFrame: 1 << 20, spriteMaxPixelsPerFrame: 1 << 30)
      : ModelPainter(spriteSettleMs: 1 << 30);

  for (final (name, selected, chosenBuilding) in [
    ('a unit chosen', 'chosen', null),
    ('a city chosen', null, buildings.first.id),
    ('nothing chosen', null, null),
  ]) {
    for (final (zoom, images) in [(1.0, false), (1.0, true), (1.8, false), (1.8, true)]) {
      testWidgets('the two layers look like the map painted in one go: $name, zoom $zoom${images ? ', from images' : ''}',
          (tester) async {
        await tester.runAsync(() async {
          final scene = SceneLayout.build(
              field: ground.field, units: units, buildings: buildings, mines: const [Position(x: 12, y: 12)], selectedUnitId: selected);
          final camera = IsoCamera.atTile(10, 10, zoom: zoom, viewport: size);
          final water = WaterEffects.collect(camera.visibleTiles(maxZ: 0, above: 0), ground.tileAt, null);
          final models = painting(images: images);
          ScenePainter painter(double t) => ScenePainter(
                camera: camera,
                scene: scene,
                field: ground.field,
                overlay: SceneOverlay(
                  selectedUnitId: selected,
                  selectedBuildingId: chosenBuilding,
                  selectedTile: chosenBuilding == null ? null : const Position(x: 10, y: 10),
                  moves: selected == null ? const [] : const [Position(x: 8, y: 12), Position(x: 9, y: 13), Position(x: 8, y: 13)],
                  targets: selected == null ? const {} : {const Position(x: 7, y: 9)},
                ),
                colors: OwnerColors.of(const []),
                models: models,
                clock: _At(t),
                water: water,
                onError: (e, s) => throw e,
              );
          // (the first paint finds the camera somewhere new and puts the images off the pixel grid, as while it moves)
          await pixels((c) => painter(0).paint(c, size));
          for (final t in [0.3, 1.7]) {
            final whole = await pixels((c) => painter(t).paint(c, size));
            final split = SceneSplit();
            final layers = await pixels((c) {
              // (the still layer is from another moment: nothing in it may depend on the time)
              painter(t + 2.9).layer(ScenePass.still, split).paint(c, size);
              painter(t).layer(ScenePass.moving, split).paint(c, size);
            });
            var differing = 0;
            for (var i = 0; i < whole.length; i++) {
              if ((whole[i] - layers[i]).abs() > 2) differing++;
            }
            expect(differing, 0, reason: 't $t');
            expect(split.objects!.length, lessThan(scene.length), reason: 'something stays in the still image: ${scene.where((o) => !split.objects!.contains(o)).length} of ${scene.length}');
          }
          expect(models.spriteCount, images ? greaterThan(0) : 0);
          models.dispose();
        });
      });
    }
  }

  testWidgets('the two layers look the same with a planned way, exploring lines, flags and a mine far out', (tester) async {
    await tester.runAsync(() async {
      final scene = SceneLayout.build(
          field: ground.field, units: units, buildings: buildings, mines: const [Position(x: 12, y: 12)]);
      for (final (zoom, images) in [for (final z in [0.5, 1.0, 1.8]) (z, false), for (final z in [0.5, 1.0, 1.8]) (z, true)]) {
        final camera = IsoCamera.atTile(10, 10, zoom: zoom, viewport: size);
        final models = painting(images: images);
        ScenePainter painter(double t) => ScenePainter(
              camera: camera,
              scene: scene,
              field: ground.field,
              // (every line runs behind buildings and units)
              overlay: const SceneOverlay(
                route: [Position(x: 6, y: 8), Position(x: 7, y: 9), Position(x: 8, y: 10), Position(x: 9, y: 11)],
                routeStops: [Position(x: 7, y: 9), Position(x: 9, y: 11)],
                goals: [Position(x: 9, y: 11)],
                exploring: [(Position(x: 6, y: 11), Position(x: 12, y: 9))],
              ),
              colors: OwnerColors.of(const []),
              models: models,
              clock: _At(t),
              onError: (e, s) => throw e,
            );
        await pixels((c) => painter(0).paint(c, size));
        final whole = await pixels((c) => painter(1.7).paint(c, size));
        final split = SceneSplit();
        final layers = await pixels((c) {
          painter(4.6).layer(ScenePass.still, split).paint(c, size);
          painter(1.7).layer(ScenePass.moving, split).paint(c, size);
        });
        var differing = 0;
        for (var i = 0; i < whole.length; i++) {
          if ((whole[i] - layers[i]).abs() > 2) differing++;
        }
        expect(differing, 0, reason: 'zoom $zoom, images $images');
        models.dispose();
      }
    });
  });

  Widget host(TileMap map, {String? selected, List<Unit> units = const [], GameMapController? controller}) => MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 600,
            child: GameMap3D(
              controller: controller,
              map: map,
              units: units,
              buildings: const [],
              selectedUnitId: selected,
              cameraPosition: const Position(x: 10, y: 10),
              onTileTap: (_) {},
              onUnitTap: (_) {},
              onBuildingTap: (_) {},
            ),
          ),
        ),
      );

  testWidgets('a tick of the clock does not paint the still map again', (tester) async {
    final map = TileMap(seed: 42);
    final units = [unit('u', 10, 10, UnitType.settler)];
    await tester.pumpWidget(host(map, units: units, selected: 'u'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('moving-layer')), findsOneWidget);
    final still = Ui3dProfile.scenePaints, moving = Ui3dProfile.movingPaints;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(Ui3dProfile.scenePaints, still);
    expect(Ui3dProfile.movingPaints - moving, inInclusiveRange(9, 11), reason: 'every 100 ms');
  });

  testWidgets('while the camera moves the map is painted in one layer, and split again once it rests', (tester) async {
    final map = TileMap(seed: 42);
    final units = [unit('u', 10, 10, UnitType.settler)];
    final controller = GameMapController();
    await tester.pumpWidget(host(map, units: units, selected: 'u', controller: controller));
    await tester.pump(const Duration(milliseconds: 300));
    controller.panBy!(const Offset(40, 0));
    await tester.pump();
    expect(find.byKey(const ValueKey('moving-layer')), findsNothing);
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byKey(const ValueKey('moving-layer')), findsOneWidget);
  });

  testWidgets('with a ship in view the clock ticks twice as often', (tester) async {
    final map = TileMap(seed: 42);
    await tester.pumpWidget(host(map, units: [unit('s', 10, 10, UnitType.warship)], selected: 's'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 100));
    final moving = Ui3dProfile.movingPaints;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(Ui3dProfile.movingPaints - moving, inInclusiveRange(18, 21));
  });
}
