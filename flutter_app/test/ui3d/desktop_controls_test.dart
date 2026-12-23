// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/ui3d/input/map_keys.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/map_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  final pans = <Offset>[];
  final zooms = <double>[];

  Widget keys({Widget child = const SizedBox.expand()}) => MaterialApp(
        home: Scaffold(
          body: MapKeys(
            onPan: pans.add,
            onZoom: zooms.add,
            child: Focus(autofocus: true, child: child),
          ),
        ),
      );

  setUp(() {
    pans.clear();
    zooms.clear();
  });

  testWidgets('a held arrow key moves the view until it is let go, faster with Shift', (tester) async {
    await tester.pumpWidget(keys());
    Future<double> hold() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 16));
      pans.clear();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final moved = pans.fold(Offset.zero, (a, b) => a + b);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      expect(moved.dy, 0);
      return moved.dx;
    }

    final normal = await hold();
    // The view goes right, so the content of the map goes left.
    expect(normal, closeTo(-MapKeys.speed * 0.16, 1));
    pans.clear();
    await tester.pump(const Duration(milliseconds: 100));
    expect(pans, isEmpty);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    expect(await hold(), closeTo(-MapKeys.fastSpeed * 0.16, 1));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  });

  testWidgets('plus and minus zoom, also on the number pad', (tester) async {
    await tester.pumpWidget(keys());
    // (a German keyboard has a key of its own for +; the test keyboard has none, so the physical key is named)
    await tester.sendKeyEvent(LogicalKeyboardKey.add, physicalKey: PhysicalKeyboardKey.bracketRight);
    for (final k in [LogicalKeyboardKey.numpadAdd, LogicalKeyboardKey.minus, LogicalKeyboardKey.numpadSubtract]) {
      await tester.sendKeyEvent(k);
    }
    expect(zooms, [1.25, 1.25, 0.8, 0.8]);
  });

  testWidgets('keys with Ctrl stay with the browser, a text field keeps its keys', (tester) async {
    await tester.pumpWidget(keys());
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.minus);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpWidget(keys(child: const TextField(autofocus: true)));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.minus);
    expect(pans, isEmpty);
    expect(zooms, isEmpty);
  });

  testWidgets('wheel zooms, two fingers on a touchpad move, a pinch zooms', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: GameMap3D(
          controller: controller,
          map: TileMap(seed: 42),
          units: const [],
          buildings: const [],
          cameraPosition: const Position(x: 0, y: 0),
          onTileTap: (_) {},
          onUnitTap: (_) {},
          onBuildingTap: (_) {},
        ),
      ),
    ));
    final camera = tester.state<GameMap3DState>(find.byType(GameMap3D)).camera;
    final middle = tester.getCenter(find.byType(GameMap3D));
    (double, double, double) view() => (camera.centerX, camera.centerY, camera.zoom);

    var before = view();
    await tester.sendEventToBinding(PointerScrollEvent(position: middle, scrollDelta: const Offset(0, -100)));
    await tester.pump();
    expect(camera.zoom, greaterThan(before.$3));

    before = view();
    await tester.sendEventToBinding(
        PointerScrollEvent(kind: PointerDeviceKind.trackpad, position: middle, scrollDelta: const Offset(60, 40)));
    await tester.pump();
    expect(camera.zoom, before.$3);
    expect((camera.centerX, camera.centerY), isNot((before.$1, before.$2)));

    before = view();
    await tester.sendEventToBinding(PointerScaleEvent(kind: PointerDeviceKind.trackpad, position: middle, scale: 0.8));
    await tester.pump();
    expect(camera.zoom, closeTo(before.$3 * 0.8, 1e-9));

    before = view();
    controller.panBy!(const Offset(-100, 0));
    controller.zoomBy!(1.25);
    await tester.pump();
    expect(camera.zoom, closeTo(before.$3 * 1.25, 1e-9));
    expect((camera.centerX, camera.centerY), isNot((before.$1, before.$2)));
    expect(controller.closeOverlay!(), isFalse);
    // The zoom buttons fade after a while.
    await tester.pump(const Duration(seconds: 4));
  });
}
