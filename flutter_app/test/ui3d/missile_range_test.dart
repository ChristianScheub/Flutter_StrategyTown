import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/camera/iso_camera.dart';
import 'package:flutter_city_frontend/ui3d/render/ambient_clock.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

void main() {
  testWidgets('the ICBM range costs one outline regardless of radius', (
    _,
  ) async {
    const size = Size(520, 420);
    const center = Position(x: 0, y: 0);
    final models = ModelPainter();
    final clock = AmbientClock();
    addTearDown(models.dispose);
    addTearDown(clock.dispose);

    List<RecordedInvocation> paths((Position, int)? ring) {
      final canvas = TestRecordingCanvas();
      ScenePainter(
        camera: IsoCamera.atTile(48, 0, zoom: 1.0, viewport: size),
        scene: const [],
        field: FakeMap().field,
        overlay: SceneOverlay(missileRange: ring),
        colors: OwnerColors.of(const []),
        models: models,
        clock: clock,
        onError: (e, s) => throw e,
      ).paint(canvas, size);
      return canvas.invocations
          .where((entry) => entry.invocation.memberName == #drawPath)
          .toList();
    }

    final baseline = paths(null).length;
    final radius = UnitSpecs.of(UnitType.icbm).range;
    expect(radius, 50);
    final ring = paths((center, radius));
    expect(ring, hasLength(baseline + 1));
    expect(
      (ring.last.invocation.positionalArguments[1] as Paint).style,
      PaintingStyle.stroke,
    );
  });
}
