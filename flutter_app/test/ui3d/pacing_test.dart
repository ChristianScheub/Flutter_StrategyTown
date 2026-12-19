// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/render/profile.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/widgets/game_map.dart';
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

  /// Scene paints in [frames] frames of 16 ms after the unit moved a tile.
  Future<int> glidePaints(WidgetTester tester, double zoom, {int frames = 12}) async {
    final controller = GameMapController();
    await tester.pumpWidget(host(controller, [unitAt(10, 10)]));
    controller.setZoom!(zoom / 1.8);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(host(controller, [unitAt(11, 10)]));
    final before = Ui3dProfile.scenePaints;
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 16));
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

  testWidgets('the clock ticks at half the rate far out', (tester) async {
    Future<int> ticks(double zoom) async {
      final controller = GameMapController();
      await tester.pumpWidget(host(controller, [unitAt(10, 10)], selected: 'u'));
      controller.setZoom!(zoom / 1.8);
      await tester.pump(const Duration(milliseconds: 300));
      final before = Ui3dProfile.scenePaints;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      return Ui3dProfile.scenePaints - before;
    }

    final near = await ticks(1.2);
    final far = await ticks(0.3);
    expect(near, inInclusiveRange(17, 21));
    expect(far, inInclusiveRange(8, 11));
  });
}
