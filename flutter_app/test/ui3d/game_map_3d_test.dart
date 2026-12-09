// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/input/picking.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_field.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/game_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  final map = TileMap(seed: 42);

  Widget host(Widget child) => MaterialApp(home: Scaffold(body: SizedBox(width: 800, height: 600, child: child)));

  testWidgets('draws, and a tap selects the tile drawn under the finger', (tester) async {
    final taps = <Position>[];
    await tester.pumpWidget(host(GameMap3D(
      map: map,
      units: const [],
      buildings: const [],
      cameraPosition: const Position(x: 3, y: 4),
      onTileTap: taps.add,
      onUnitTap: (_) {},
      onBuildingTap: (_) {},
    )));
    await tester.pump();
    final state = tester.state<GameMap3DState>(find.byType(GameMap3D));
    final cam = state.camera;
    expect(cam.centerTile, (3, 4));

    const point = Offset(430, 280);
    final topLeft = tester.getTopLeft(find.byType(GameMap3D));
    await tester.tapAt(topLeft + point);
    await tester.pump();
    expect(taps, [TilePicker.pick(cam.screenToBase(point), TerrainField(map.getTileAt))]);
  });

  testWidgets('the controller moves and zooms the view', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(GameMap3D(
      controller: controller,
      map: map,
      units: const [],
      buildings: const [],
      cameraPosition: const Position(x: 0, y: 0),
      onTileTap: (_) {},
      onUnitTap: (_) {},
      onBuildingTap: (_) {},
    )));
    controller.setZoom!(0.5);
    controller.jumpToPosition!(const Position(x: 20, y: -5));
    await tester.pumpAndSettle();
    final cam = tester.state<GameMap3DState>(find.byType(GameMap3D)).camera;
    expect(cam.zoom, closeTo(0.5 * IsoCamera.fromFlatZoom, 1e-9));
    expect(cam.centerTile, (20, -5));
  });

  testWidgets('dragging pans and a new camera position flies there', (tester) async {
    Widget build(Position p) => host(GameMap3D(
          map: map,
          units: const [],
          buildings: const [],
          cameraPosition: p,
          onTileTap: (_) {},
          onUnitTap: (_) {},
          onBuildingTap: (_) {},
        ));
    await tester.pumpWidget(build(const Position(x: 0, y: 0)));
    final state = tester.state<GameMap3DState>(find.byType(GameMap3D));
    final before = (state.camera.centerX, state.camera.centerY);
    await tester.drag(find.byType(GameMap3D), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect((state.camera.centerX, state.camera.centerY), isNot(before));

    await tester.pumpWidget(build(const Position(x: 9, y: 9)));
    await tester.pumpAndSettle();
    expect(state.camera.centerTile, (9, 9));
  });
}
