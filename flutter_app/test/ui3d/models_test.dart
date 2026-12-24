import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/theme/ui3d_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

/// Every model on one sheet. Set `UI3D_GALLERY=<file.png>` to look at it.
void main() {
  test('every building and unit type can be drawn', () async {
    final models = ModelPainter();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 1000, 720), Paint()..color = Ui3dTheme.grass);
    const cell = 100.0;
    var i = 0;
    for (final type in BuildingType.values) {
      for (final level in [1, 4]) {
        var b = Building.create(type, const Position(x: 0, y: 0), ownerID: 'me');
        b = b.copyWith(level: level, currentHealth: level == 4 ? (b.maxHealth * 0.6).round() : null);
        final at = Offset(50 + (i % 10) * cell, 80 + (i ~/ 10) * cell * 0.9);
        models.building(canvas, b, at, level == 1 ? Ui3dTheme.ownColor : Ui3dTheme.enemyColors.first, 1.3);
        i++;
      }
    }
    var k = 0;
    for (final type in UnitType.values) {
      if (type == UnitType.virtualTower) continue;
      final u = TestUnit(id: 'u$k', position: const Position(x: 0, y: 0), ownerID: 'me', type: type);
      final at = Offset(30 + (k % 16) * 60, 480 + (k ~/ 16) * 110);
      models.unit(canvas, u, at, u.isAir ? 26 : 0, k.isEven ? Ui3dTheme.ownColor : Ui3dTheme.enemyColors[1], 0.7);
      k++;
    }
    models.seaMine(canvas, const Offset(960, 680), 0.3);
    final picture = recorder.endRecording();
    final out = Platform.environment['UI3D_GALLERY'];
    if (out != null) {
      final image = await picture.toImage(1000, 720);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(out).writeAsBytesSync(png!.buffer.asUint8List());
    }
    picture.dispose();
    models.dispose();
  });
}
