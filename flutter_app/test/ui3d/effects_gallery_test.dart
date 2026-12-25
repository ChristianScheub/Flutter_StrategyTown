import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/motion.dart';
import 'package:flutter_city_frontend/ui3d/theme/ui3d_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

/// The effects at a few moments, one row each. Set `UI3D_EFFECTS=<file.png>`
/// to look at them.
void main() {
  test('every effect can be drawn at any moment', () async {
    final field = FakeMap().field;
    final models = ModelPainter();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 900, 420), Paint()..color = Ui3dTheme.grass);
    const moments = [0.05, 0.15, 0.3, 0.5, 0.8];
    for (var col = 0; col < moments.length; col++) {
      SceneMotion scene({required bool dies}) {
        final m = SceneMotion();
        final a = TestUnit(id: 'a', position: const Position(x: 0, y: 0), ownerID: 'me', type: UnitType.knight);
        final b = TestUnit(id: 'b', position: const Position(x: 1, y: 0), ownerID: 'ai', type: UnitType.archer, hp: 20);
        m.update(units: [a, b], buildings: const [], now: 0, own: (id) => id == 'me');
        final hurt =
            TestUnit(id: 'b', position: const Position(x: 1, y: 0), ownerID: 'ai', type: UnitType.archer, hp: 8);
        final city = Building.create(BuildingType.cityCenter, const Position(x: 2, y: -1), ownerID: 'me');
        // A hit and a new city; or the archer dies.
        m.update(units: [a, if (!dies) hurt], buildings: [if (!dies) city], now: 1, own: (id) => id == 'me');
        return m;
      }

      canvas.save();
      canvas.translate(70 + col * 170.0, 90);
      for (final (row, dies) in [(0, false), (1, true)]) {
        canvas.save();
        canvas.translate(0, row * 180.0);
        scene(dies: dies).paintEffects(canvas, 1 + moments[col] * SceneMotion.deathTime, field, models,
            (id, own) => own ? Ui3dTheme.ownColor : Ui3dTheme.enemyColors.first);
        canvas.restore();
      }
      canvas.restore();
    }
    final picture = recorder.endRecording();
    final out = Platform.environment['UI3D_EFFECTS'];
    if (out != null) {
      final image = await picture.toImage(900, 420);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(out).writeAsBytesSync(png!.buffer.asUint8List());
    }
    picture.dispose();
    models.dispose();
  });
}
