import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/ui_scene/camera/camera_handover.dart';
import 'package:flutter_city_frontend/ui_scene/camera/map_camera.dart';
import 'package:flutter_city_frontend/ui_scene/quality/device_hints.dart';
import 'package:flutter_city_frontend/ui_scene/quality/map_quality.dart';
import 'package:flutter_city_frontend/ui_scene/realistic/scene_gate.dart';
import 'package:flutter_city_frontend/ui_scene/realistic/scene_support.dart';
import 'package:flutter_city_frontend/widgets/map_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What SceneMapView does with the camera, without the 3D engine (which a test cannot start).
class _StandIn extends StatefulWidget {
  final GameMapController controller;
  const _StandIn(this.controller);

  @override
  State<_StandIn> createState() => _StandInState();
}

class _StandInState extends State<_StandIn> {
  final SceneMapCamera camera = SceneMapCamera()..setControllerZoom(1);
  late final CameraHandover link = CameraHandover(widget.controller, camera);

  @override
  void initState() {
    super.initState();
    link;
  }

  @override
  void dispose() {
    link.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        camera.setView(box.biggest, EdgeInsets.zero);
        return const SizedBox.expand();
      });
}

Offset _tile(Position p) => Offset(p.x.toDouble(), p.y.toDouble());

/// Lets the classic map's flight run to its end.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  final original = SceneSupport.starter;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    MapQualityControl.instance = MapQualityControl(probe: () => const DeviceHints());
  });
  tearDown(() {
    SceneSupport.starter = original;
    SceneSupport.reset();
  });

  testWidgets('place and size stay when the map is switched to realistic and back', (tester) async {
    final controller = GameMapController();
    final engine = Completer<void>();
    SceneSupport.starter = () => engine.future;
    SceneSupport.reset();
    Widget app(bool realistic) => MaterialApp(
          home: Scaffold(
            body: realistic
                ? SceneGate(builder: (_) => _StandIn(controller), fallback: (_) => const SizedBox())
                : GameMap3D(
                    controller: controller,
                    map: TileMap(seed: 42),
                    units: const [],
                    buildings: const [],
                    cameraPosition: const Position(x: 0, y: 0),
                    onUnitTap: (_) {},
                    onBuildingTap: (_) {},
                    onTileTap: (_) {},
                  ),
          ),
        );

    await tester.pumpWidget(app(false));
    controller.jumpToPosition!(const Position(x: 12, y: 7));
    await settle(tester);
    controller.setZoom!(0.8);
    await settle(tester);

    await tester.pumpWidget(app(true));
    await tester.pump(); // the classic map is gone, the engine still starts
    expect(find.byType(_StandIn), findsNothing);
    engine.complete();
    await tester.pump();
    await tester.pump();
    final state = tester.state<_StandInState>(find.byType(_StandIn));
    expect((_tile(state.camera.centerTile) - const Offset(12, 7)).distance, lessThanOrEqualTo(1));
    expect(state.camera.controllerZoom, closeTo(0.8, 0.01));
    expect(controller.leftView, isNull);

    // Move and zoom there, then back.
    state.camera.jumpTo(const Position(x: -9, y: 15));
    state.camera.setControllerZoom(1.3);
    await tester.pumpWidget(app(false));
    await settle(tester);
    await settle(tester);
    final box = tester.getCenter(find.byType(GameMap3D));
    expect((controller.screenOf!(const Position(x: -9, y: 15))! - box).distance, lessThan(60));
    // Once more: the zoom the classic map passes on is the one it was given.
    await tester.pumpWidget(app(true));
    await tester.pump();
    await tester.pump();
    final again = tester.state<_StandInState>(find.byType(_StandIn));
    expect(again.camera.controllerZoom, closeTo(1.3, 0.01));
    expect((_tile(again.camera.centerTile) - const Offset(-9, 15)).distance, lessThanOrEqualTo(1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
