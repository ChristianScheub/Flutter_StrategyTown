// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/input/picking.dart';
import 'package:flutter_city_frontend/ui3d/render/terrain_field.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/map_controller.dart';
import 'package:flutter_city_frontend/widgets/map_description.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

/// The map's clock never stops (water, selection), so pumpAndSettle would
/// wait forever: pump a second of frames instead.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  var map = TileMap(seed: 42);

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
    await settle(tester);
    final cam = tester.state<GameMap3DState>(find.byType(GameMap3D)).camera;
    expect(cam.zoom, closeTo(0.5 * IsoCamera.fromControllerZoomFactor, 1e-9));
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
    await settle(tester);
    expect((state.camera.centerX, state.camera.centerY), isNot(before));

    await tester.pumpWidget(build(const Position(x: 9, y: 9)));
    await settle(tester);
    expect(state.camera.centerTile, (9, 9));
  });

  testWidgets('a quick swipe keeps the map sliding a little', (tester) async {
    await tester.pumpWidget(host(GameMap3D(
      map: map,
      units: const [],
      buildings: const [],
      cameraPosition: const Position(x: 8, y: 8),
      onTileTap: (_) {},
      onUnitTap: (_) {},
      onBuildingTap: (_) {},
    )));
    final state = tester.state<GameMap3DState>(find.byType(GameMap3D));
    await tester.fling(find.byType(GameMap3D), const Offset(-150, 0), 1500);
    final released = state.camera.centerX;
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    final gliding = state.camera.centerX;
    expect(gliding, isNot(released), reason: 'it keeps moving after the finger is gone');
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final stopped = state.camera.centerX;
    await tester.pump(const Duration(milliseconds: 200));
    expect(state.camera.centerX, stopped, reason: 'and comes to rest');

    // A slow drag does not glide.
    await tester.drag(find.byType(GameMap3D), const Offset(-60, 0));
    final after = state.camera.centerX;
    await tester.pump(const Duration(milliseconds: 200));
    expect(state.camera.centerX, after);
    await settle(tester);
  });

  testWidgets('a tap on my unit selects it, on two of my things asks', (tester) async {
    final units = <String>[];
    final buildings = <String>[];
    final tiles = <Position>[];
    final me = TestUnit(id: 'u1', position: const Position(x: 2, y: 2), ownerID: 'me');
    final farm = Farm(id: 'f1', position: const Position(x: 5, y: 2), foodPerTurn: 1, ownerID: 'me');
    final settlerOnFarm = TestUnit(id: 'u2', position: const Position(x: 5, y: 2), ownerID: 'me');
    await tester.pumpWidget(host(GameMap3D(
      map: map,
      units: [me, settlerOnFarm],
      buildings: [farm],
      cameraPosition: const Position(x: 3, y: 2),
      onTileTap: tiles.add,
      onUnitTap: units.add,
      onBuildingTap: buildings.add,
    )));
    await tester.pump();
    final state = tester.state<GameMap3DState>(find.byType(GameMap3D));
    final origin = tester.getTopLeft(find.byType(GameMap3D));
    final cam = state.camera;
    final h = TerrainField(map.getTileAt).standHeight(2, 2);
    final unitPoint = cam.worldToScreen(2.5, 2.5, h) + const Offset(0, -10);
    await tester.tapAt(origin + unitPoint);
    await tester.pump();
    expect(units, ['u1']);

    final farmPoint =
        cam.worldToScreen(5.5, 2.5, TerrainField(map.getTileAt).standHeight(5, 2)) + const Offset(-14, -30);
    await tester.tapAt(origin + farmPoint);
    await settle(tester);
    expect(find.text('What do you want to select?'), findsOneWidget);
    await tester.tap(find.text('Just the tile'));
    await settle(tester);
    expect(tiles, [const Position(x: 5, y: 2)]);
    expect(buildings, isEmpty);
  });

  testWidgets('workers with a building: no question, the kind with one ready is chosen', (tester) async {
    final troops = <(Position, UnitType)>[];
    const here = Position(x: 5, y: 2);
    final farm = Farm(id: 'f1', position: here, foodPerTurn: 1, ownerID: 'me');
    await tester.pumpWidget(host(GameMap3D(
      map: map,
      units: const [
        TestUnit(id: 's1', position: here, ownerID: 'me'),
        TestUnit(id: 's2', position: here, ownerID: 'me'),
      ],
      buildings: [farm],
      cameraPosition: const Position(x: 3, y: 2),
      onTileTap: (_) {},
      onUnitTap: (_) {},
      onBuildingTap: (_) {},
      onTroopTap: (at, type) => troops.add((at, type)),
    )));
    await tester.pump();
    final state = tester.state<GameMap3DState>(find.byType(GameMap3D));
    final origin = tester.getTopLeft(find.byType(GameMap3D));
    final farmPoint =
        state.camera.worldToScreen(5.5, 2.5, TerrainField(map.getTileAt).standHeight(5, 2)) + const Offset(-14, -30);
    await tester.tapAt(origin + farmPoint);
    await settle(tester);
    expect(find.text('What do you want to select?'), findsNothing);
    expect(troops, [(here, UnitType.settler)]);
  });

  testWidgets('a tap on a troop selects all of it; a mixed tile lists troops, not units', (tester) async {
    final troops = <(Position, UnitType)>[];
    final units = <String>[];
    const here = Position(x: 2, y: 2), mixed = Position(x: 5, y: 2);
    await tester.pumpWidget(host(GameMap3D(
      map: map,
      units: [
        for (var i = 0; i < 20; i++) TestUnit(id: 'k$i', position: here, ownerID: 'me', type: UnitType.knight),
        // Real archers: fighters, so a mixed tile asks.
        for (var i = 0; i < 12; i++) UnitFactory.createUnit(UnitType.archer, mixed, ownerID: 'me').copyWith(id: 'a$i'),
        const TestUnit(id: 'scout', position: mixed, ownerID: 'me'),
      ],
      buildings: const [],
      cameraPosition: const Position(x: 3, y: 2),
      onTileTap: (_) {},
      onUnitTap: units.add,
      onBuildingTap: (_) {},
      onTroopTap: (at, type) => troops.add((at, type)),
    )));
    await tester.pump();
    final state = tester.state<GameMap3DState>(find.byType(GameMap3D));
    final origin = tester.getTopLeft(find.byType(GameMap3D));
    Offset ground(Position p) =>
        origin + state.camera.worldToScreen(p.x + 0.5, p.y + 0.5, TerrainField(map.getTileAt).standHeight(p.x, p.y));
    await tester.tapAt(ground(here) + const Offset(0, -10));
    await settle(tester);
    expect(find.text('What do you want to select?'), findsNothing);
    expect(troops, [(here, UnitType.knight)]);

    await tester.tapAt(ground(mixed) + const Offset(0, -10));
    await settle(tester);
    expect(find.text('What do you want to select?'), findsOneWidget);
    expect(find.text('12 Archers'), findsOneWidget);
    expect(find.text('Archer'), findsNothing, reason: 'no row for each archer');
    await tester.tap(find.text('12 Archers'));
    await settle(tester);
    expect(troops.last, (mixed, UnitType.archer));
    expect(units, isEmpty);
  });

  MapDescription description({GameMapController? controller, Position at = const Position(x: 1, y: 1)}) => MapDescription(
        controller: controller,
        map: map,
        units: const [],
        buildings: const [],
        cameraPosition: at,
        onTileTap: (_) {},
        onUnitTap: (_) {},
        onBuildingTap: (_) {},
      );

  /// [times] draws in a row fail; the reported errors are taken.
  Future<void> failDraws(WidgetTester tester, GameMap3DState state, int times) async {
    for (var i = 0; i < times; i++) {
      state.debugFailDraw(StateError('broken'));
      await tester.pump();
      expect(tester.takeException(), isA<StateError>());
    }
    await tester.pump();
  }

  testWidgets('if the 3D map fails it says the device cannot show it', (tester) async {
    await tester.pumpWidget(host(GameMap3D.fromDescription(description())));
    await tester.pump();
    final state = tester.state<GameMap3DState>(find.byType(GameMap3D));
    await failDraws(tester, state, 3);
    expect(find.text('This device cannot show the 3D map.'), findsOneWidget);
  });

  testWidgets('a single failed draw is drawn again, also after many of them', (tester) async {
    await tester.pumpWidget(host(GameMap3D.fromDescription(description())));
    await tester.pump();
    final state = tester.state<GameMap3DState>(find.byType(GameMap3D));
    for (var i = 0; i < 5; i++) {
      await failDraws(tester, state, 1);
      await tester.pump();
    }
    expect(find.text('This device cannot show the 3D map.'), findsNothing);
  });

  testWidgets('another map (a loaded game) is tried again after the 3D map gave up', (tester) async {
    await tester.pumpWidget(host(GameMap3D.fromDescription(description())));
    await tester.pump();
    final state = tester.state<GameMap3DState>(find.byType(GameMap3D));
    await failDraws(tester, state, 3);
    map = TileMap(seed: map.seed);
    await tester.pumpWidget(host(GameMap3D.fromDescription(description())));
    await tester.pump();
    expect(find.text('This device cannot show the 3D map.'), findsNothing);
  });

  testWidgets('leaving the screen after the 3D map failed leaves the controller alone', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(GameMap3D.fromDescription(description(controller: controller))));
    await tester.pump();
    await failDraws(tester, tester.state<GameMap3DState>(find.byType(GameMap3D)), 3);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a map that takes over the controller gets the place of the view', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(
        host(GameMap3D.fromDescription(description(controller: controller, at: const Position(x: 0, y: 0)))));
    controller.jumpToPosition!(const Position(x: 7, y: -3));
    await settle(tester);
    final jumps = <Position>[];
    await tester.pumpWidget(host(_Successor(controller, jumps.add)));
    await tester.pump();
    expect(jumps, [const Position(x: 7, y: -3)]);
  });

  testWidgets('wild forest, wood to harvest and cut forest look different', (tester) async {
    const wild = Position(x: 2, y: 2), wood = Position(x: 3, y: 2);
    var m = TileMap(seed: 7).withTile(const Tile(position: wild, type: TileType.forest)).withTile(
        const Tile(position: wood, type: TileType.forest, resourceType: ResourceType.wood, resourceAmount: 30));
    Widget at(TileMap m) => host(GameMap3D(
          map: m,
          units: const [],
          buildings: const [],
          cameraPosition: const Position(x: 2, y: 2),
          onTileTap: (_) {},
          onUnitTap: (_) {},
          onBuildingTap: (_) {},
        ));
    await tester.pumpWidget(at(m));
    await tester.pump();
    final state = tester.state<GameMap3DState>(find.byType(GameMap3D));
    expect(state.debugLookAt(wild.x, wild.y).resourceType, isNull, reason: 'a wild forest has no wood to show');
    expect(state.debugLookAt(wood.x, wood.y).resourceType, ResourceType.wood);
    expect(state.debugLookAt(wood.x, wood.y).resourceAmount, greaterThan(0));
    // All the wood is taken: the rules leave no resource on the tile.
    m = m.withTile(const Tile(position: wood, type: TileType.forest));
    await tester.pumpWidget(at(m));
    await tester.pump();
    final cut = state.debugLookAt(wood.x, wood.y);
    expect((cut.resourceType, cut.resourceAmount), (ResourceType.wood, 0), reason: 'a cut forest: wood with none left');
    expect(state.debugLookAt(wild.x, wild.y).resourceType, isNull);
  });

  group('keeping targets clear of panels', () {
    const view = Size(1280, 800);
    final panel = const Rect.fromLTWH(260, 610, 760, 180); // wide: at the bottom
    final turn = const Rect.fromLTWH(1180, 580, 90, 210); // tall: at the side

    test('tiles under the bottom panel move up just far enough', () {
      final shift = GameMap3DState.keepClearShift(
          [const Offset(600, 650), const Offset(640, 500)], [panel], const Offset(640, 560), view);
      expect(shift, const Offset(0, 650 - (610 - 24)));
    });

    test('tiles clear of every panel do not move the map', () {
      expect(GameMap3DState.keepClearShift([const Offset(600, 400)], [panel, turn], const Offset(600, 380), view),
          Offset.zero);
    });

    test('tiles under the turn buttons move to the left', () {
      final shift = GameMap3DState.keepClearShift([const Offset(1200, 400)], [turn], const Offset(1100, 400), view);
      expect(shift, const Offset(0, 0));
      final low = GameMap3DState.keepClearShift([const Offset(1200, 700)], [turn], const Offset(1100, 650), view);
      expect(low, const Offset(1200 - (1180 - 24), 0));
    });

    test('the selected unit never leaves the view at the top', () {
      final shift =
          GameMap3DState.keepClearShift([const Offset(600, 780)], [panel], const Offset(600, 200), view);
      expect(shift.dy, 200 - 120);
    });
  });
}

/// Stands for the other map that takes the controller over when the style is switched.
class _Successor extends StatefulWidget {
  final GameMapController controller;
  final void Function(Position) onJump;
  const _Successor(this.controller, this.onJump);

  @override
  State<_Successor> createState() => _SuccessorState();
}

class _SuccessorState extends State<_Successor> {
  @override
  void initState() {
    super.initState();
    widget.controller.jumpToPosition = widget.onJump;
    widget.controller.setZoom = (_) {};
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
