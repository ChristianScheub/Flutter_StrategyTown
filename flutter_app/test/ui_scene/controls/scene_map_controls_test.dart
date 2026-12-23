import 'dart:math' as math;

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui_scene/camera/map_camera.dart';
import 'package:flutter_city_frontend/ui_scene/controls/scene_map_controls.dart';
import 'package:flutter_city_frontend/ui_scene/map_render_input.dart';
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_city_frontend/widgets/map_description.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart' show ExploredArea;
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

/// A camera that records what the controls ask of it.
class FakeMapCamera implements MapCamera {
  final ChangeNotifier _notifier = ChangeNotifier();
  Position _centre;
  double _zoom;

  final List<double> zoomByCalls = [];
  final List<double> setZoomCalls = [];
  final List<Position> flights = [];

  FakeMapCamera({Position centre = const Position(x: 0, y: 0), double zoom = 1})
      : _centre = centre,
        _zoom = zoom;

  @override
  Position get centerTile => _centre;

  @override
  double get zoom => _zoom;

  @override
  Listenable get changes => _notifier;

  @override
  void flyTo(Position tile) {
    flights.add(tile);
    _centre = tile;
    _notifier.notifyListeners();
  }

  @override
  void setZoom(double zoom) {
    setZoomCalls.add(zoom);
    _zoom = zoom;
    _notifier.notifyListeners();
  }

  @override
  void zoomBy(double factor) {
    zoomByCalls.add(factor);
    _zoom *= factor;
    _notifier.notifyListeners();
  }

  @override
  Position? tileAt(Offset screenPoint) => null;

  @override
  List<Offset> get groundCorners => [
        Offset(_centre.x - 5, _centre.y - 5),
        Offset(_centre.x + 6, _centre.y - 5),
        Offset(_centre.x + 6, _centre.y + 6),
        Offset(_centre.x - 5, _centre.y + 6),
      ];

  void dispose() => _notifier.dispose();
}

ExploredArea _explored({bool any = true}) {
  final explored = ExploredArea();
  if (any) explored.restore([ExploredArea.keyOf(0, 0)]);
  return explored;
}

MapRenderInput _input({
  ExploredArea? explored,
  VoidCallback? onOverview,
  bool showPosition = true,
  EdgeInsets controlsInsets = EdgeInsets.zero,
}) {
  final map = MapDescription(
    map: TileMap(seed: 42),
    units: const [],
    buildings: const [],
    cameraPosition: const Position(x: 0, y: 0),
    onTileTap: (_) {},
    onUnitTap: (_) {},
    onBuildingTap: (_) {},
    explored: explored,
    onOverview: onOverview,
  );
  return MapRenderInput(map: map, showPosition: showPosition, controlsInsets: controlsInsets);
}

/// Runs the test as on a desktop (the test platform is Android by default,
/// where the zoom buttons are hidden). The override is reset inside the body:
/// Flutter checks at the end of a test that its debug variables are unset.
void desktopTest(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await body(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

void main() {
  late FakeMapCamera camera;

  setUp(() {
    camera = FakeMapCamera(centre: const Position(x: 3, y: 4));
  });

  tearDown(() {
    camera.dispose();
  });

  /// The controls over a 800 x 600 box, with a plain background under them
  /// that counts the taps it gets.
  Widget host(MapRenderInput input, {VoidCallback? onBackgroundTap}) => MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 600,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onBackgroundTap,
                    child: const SizedBox.expand(),
                  ),
                ),
                SceneMapControls(input: input, camera: camera),
              ],
            ),
          ),
        ),
      );

  desktopTest('the zoom buttons zoom the camera in and out', (tester) async {
    await tester.pumpWidget(host(_input(explored: _explored())));

    await tester.tap(find.byKey(const ValueKey('zoomIn')));
    await tester.pump();
    expect(camera.zoomByCalls, [SceneMapControls.zoomInFactor]);

    await tester.tap(find.byKey(const ValueKey('zoomOut')));
    await tester.pump();
    expect(camera.zoomByCalls, [SceneMapControls.zoomInFactor, SceneMapControls.zoomOutFactor]);
    expect(camera.setZoomCalls, isEmpty);
  });

  testWidgets('the zoom buttons are not shown on touch platforms', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.pumpWidget(host(_input(explored: _explored())));

    expect(find.byKey(const ValueKey('zoomIn')), findsNothing);
    expect(find.byKey(const ValueKey('zoomOut')), findsNothing);
  });

  desktopTest('the position label shows the centre tile and follows the camera', (tester) async {
    await tester.pumpWidget(host(_input(explored: _explored())));
    expect(find.text('Position: (3, 4)'), findsOneWidget);

    camera.flyTo(const Position(x: 9, y: -1));
    await tester.pump();
    expect(find.text('Position: (9, -1)'), findsOneWidget);
  });

  desktopTest('the position label can be hidden', (tester) async {
    await tester.pumpWidget(host(_input(explored: _explored(), showPosition: false)));
    expect(find.textContaining('Position:'), findsNothing);
  });

  desktopTest('the world overview button calls onOverview', (tester) async {
    var opened = 0;
    await tester.pumpWidget(host(_input(explored: _explored(), onOverview: () => opened++)));

    await tester.tap(find.byKey(const ValueKey('world-overview-open')));
    await tester.pump();
    expect(opened, 1);
  });

  desktopTest('no mini map and no overview button before anything is explored', (tester) async {
    await tester.pumpWidget(host(_input(explored: _explored(any: false), onOverview: () {})));

    expect(find.byType(MiniMap3D), findsNothing);
    expect(find.byKey(const ValueKey('world-overview-open')), findsNothing);
  });

  desktopTest('a tap on the mini map flies the camera to that tile', (tester) async {
    final explored = _explored();
    await tester.pumpWidget(host(_input(explored: explored)));

    final size = tester.getSize(find.byType(MiniMap3D));
    // The mini map frames the explored tiles and 12 tiles round the centre of the view.
    final fit = MiniMapFit.of(
        math.min(3.5 - 12, explored.minX.toDouble()) - 2,
        math.min(4.5 - 12, explored.minY.toDouble()) - 2,
        math.max(3.5 + 12, explored.maxX + 1.0) + 2,
        math.max(4.5 + 12, explored.maxY + 1.0) + 2,
        size);
    const target = Position(x: 5, y: -3);
    final local = fit.toBox(target.x + 0.5, target.y + 0.5);

    await tester.tapAt(tester.getTopLeft(find.byType(MiniMap3D)) + local);
    await tester.pump();

    expect(camera.flights, [target]);
  });

  desktopTest('taps outside the controls reach the map underneath', (tester) async {
    var background = 0;
    await tester.pumpWidget(host(_input(explored: _explored(), onOverview: () {}), onBackgroundTap: () => background++));

    await tester.tapAt(tester.getCenter(find.byType(Scaffold)));
    await tester.pump();
    expect(background, 1);
    expect(camera.zoomByCalls, isEmpty);
    expect(camera.flights, isEmpty);
  });

  desktopTest('a tap on a zoom button is not passed to the map underneath', (tester) async {
    var background = 0;
    await tester.pumpWidget(host(_input(explored: _explored()), onBackgroundTap: () => background++));

    await tester.tap(find.byKey(const ValueKey('zoomIn')));
    await tester.pump();
    expect(background, 0);
    expect(camera.zoomByCalls, [SceneMapControls.zoomInFactor]);
  });

  desktopTest('the controls keep their distance from the edges given by controlsInsets', (tester) async {
    await tester.pumpWidget(host(_input(
      explored: _explored(),
      controlsInsets: const EdgeInsets.only(left: 100, bottom: 50),
    )));

    final origin = tester.getTopLeft(find.byType(SceneMapControls));
    final bottomLeft = tester.getBottomLeft(find.byType(SceneMapControls));
    // The label's box is 10 from the edge plus the insets, and its text sits
    // 8 inside that box.
    expect(tester.getTopLeft(find.text('Position: (3, 4)')).dx, origin.dx + 100 + 10 + 8);
    expect(tester.getBottomLeft(find.text('Position: (3, 4)')).dy, bottomLeft.dy - 50 - 10 - 8);
    expect(tester.getTopLeft(find.byKey(const ValueKey('zoomIn'))).dx, origin.dx + 100 + 10);
  });

  test('the view outline on the mini map is cut to the shown world', () {
    const world = Rect.fromLTRB(0, 0, 10, 10);
    const inside = [Offset(2, 2), Offset(8, 2), Offset(8, 8), Offset(2, 8)];
    expect(MiniMapView.cut(inside, world), inside);
    final beyond = MiniMapView.cut(const [Offset(-20, -5), Offset(30, -5), Offset(14, 6), Offset(-4, 6)], world);
    expect(beyond, isNotEmpty);
    expect(beyond.every((p) => p.dx >= -1e-9 && p.dx <= 10 + 1e-9 && p.dy >= -1e-9 && p.dy <= 10 + 1e-9), isTrue);
    expect(MiniMapView.cut(const [Offset(20, 20), Offset(30, 20), Offset(30, 30)], world), isEmpty);
  });
}
