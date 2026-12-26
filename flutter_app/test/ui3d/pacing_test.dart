// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/render/profile.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/map_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

/// How often the map is repainted: far out the frames come at half the rate
/// (a gliding unit moves a pixel or two a frame there; the small movements of
/// the clock are a pixel or less), close up at every frame.
void main() {
  final map = TileMap(seed: 42);

  Widget host(GameMapController controller, List<Unit> units, {String? selected}) => MaterialApp(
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

  TestUnit unitAt(int x, int y) =>
      TestUnit(id: 'u', position: Position(x: x, y: y), ownerID: 'me', type: UnitType.knight);

  /// Scene paints in [frames] frames of [gap] after the unit moved a tile.
  Future<int> glidePaints(WidgetTester tester, double zoom,
      {int frames = 12, Duration gap = const Duration(milliseconds: 16)}) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller, [unitAt(10, 10)]));
    controller.setZoom!(zoom / 1.8);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(host(controller, [unitAt(11, 10)]));
    final before = Ui3dProfile.scenePaints;
    for (var i = 0; i < frames; i++) {
      await tester.pump(gap);
    }
    return Ui3dProfile.scenePaints - before;
  }

  testWidgets('close up a gliding unit is repainted at every frame', (tester) async {
    expect(await glidePaints(tester, 1.2), greaterThanOrEqualTo(11));
  });

  testWidgets('far out a gliding unit is repainted every other frame, and still ends where it goes', (tester) async {
    final paints = await glidePaints(tester, 0.3);
    expect(paints, inInclusiveRange(4, 8));
    final glided = Ui3dProfile.scenePaints;
    // The glide is over after its time (the map keeps its own, real clock);
    // then one more frame shows where it ended, and nothing keeps repainting.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1300)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final settled = Ui3dProfile.scenePaints;
    expect(settled, greaterThan(glided), reason: 'the end of the glide is painted');
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(Ui3dProfile.scenePaints, settled);
  });

  testWidgets('on a 120 Hz screen a gliding unit is repainted at about 60 frames a second, close up too', (tester) async {
    // 60 frames of 8.3 ms: half a second. The ticker shows the screen's gaps
    // for a few frames, then the timer paces the map to every other frame.
    // (Zoom 0.5: close enough for the ticker, too far out for the water's
    // clock, which would add paints of its own.)
    final paints = await glidePaints(tester, 0.5, frames: 60, gap: const Duration(microseconds: 8333));
    expect(paints, inInclusiveRange(30, 38), reason: 'every frame would be 60');
  });

  testWidgets('on a 144 Hz screen too (72 frames a second, every other frame after the first)', (tester) async {
    final paints = await glidePaints(tester, 0.5, frames: 72, gap: const Duration(microseconds: 6944));
    expect(paints, inInclusiveRange(36, 46), reason: 'every frame would be 72');
  });

  testWidgets('on a 90 Hz screen the map keeps every frame (a pace of 60 would cost it a third)', (tester) async {
    final paints = await glidePaints(tester, 0.5, frames: 45, gap: const Duration(microseconds: 11111));
    expect(paints, greaterThanOrEqualTo(43));
  });

  testWidgets('on a 60 Hz screen the map keeps every frame', (tester) async {
    final paints = await glidePaints(tester, 0.5, frames: 30);
    expect(paints, greaterThanOrEqualTo(28));
  });

  testWidgets('a screen that falls from 120 to 90 Hz gets every frame again', (tester) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller, [unitAt(10, 10)]));
    controller.setZoom!(0.5 / 1.8);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(host(controller, [unitAt(11, 10)]));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(microseconds: 8333));
    }
    // Now at 11.1 ms a frame: the pace lands every other frame (22 ms) until
    // enough of them show the screen is no longer fast.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(microseconds: 11111));
    }
    final before = Ui3dProfile.scenePaints;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(microseconds: 11111));
    }
    expect(Ui3dProfile.scenePaints - before, greaterThanOrEqualTo(19), reason: 'every frame of a 90 Hz screen');
  });

  testWidgets('a fast screen glide still ends where it goes', (tester) async {
    final paints = await glidePaints(tester, 0.5, frames: 40, gap: const Duration(microseconds: 8333));
    expect(paints, lessThan(32), reason: 'paced: every frame would be 40');
    final glided = Ui3dProfile.scenePaints;
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1300)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final settled = Ui3dProfile.scenePaints;
    expect(settled, greaterThan(glided), reason: 'the end of the glide is painted');
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(microseconds: 8333));
    }
    expect(Ui3dProfile.scenePaints, settled, reason: 'nothing keeps repainting once it is over');
  });

  testWidgets('the clock ticks ten times a second, close up and far out', (tester) async {
    Future<int> ticks(double zoom) async {
      final controller = GameMapController();
      await tester.pumpWidget(host(controller, [unitAt(10, 10)], selected: 'u'));
      controller.setZoom!(zoom / 1.8);
      await tester.pump(const Duration(milliseconds: 300));
      // (the map is at rest and split: a tick paints the moving layer only)
      final before = Ui3dProfile.movingPaints;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      return Ui3dProfile.movingPaints - before;
    }

    final near = await ticks(1.2);
    final far = await ticks(0.3);
    expect(near, inInclusiveRange(8, 11));
    expect(far, inInclusiveRange(8, 11));
  });
}
