import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/motion.dart';
import 'package:flutter_city_frontend/ui3d/theme/ui3d_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

void main() {
  test('effects off the screen are left out: the screen shows exactly the same', () async {
    final field = FakeMap().field;
    final m = SceneMotion();
    // Units all over a wide area: some die, some move (dust), some lose health.
    final before = [
      for (var i = 0; i < 40; i++)
        TestUnit(id: 'u$i', position: Position(x: (i % 8) * 3, y: (i ~/ 8) * 3), ownerID: i.isEven ? 'me' : 'ai',
            type: UnitType.knight),
    ];
    m.update(units: before, buildings: const [], now: 0);
    final after = [
      for (var i = 0; i < 40; i++)
        if (i % 5 != 0)
          TestUnit(
              id: 'u$i',
              position: Position(x: (i % 8) * 3 + (i % 3 == 0 ? 1 : 0), y: (i ~/ 8) * 3),
              ownerID: i.isEven ? 'me' : 'ai',
              type: UnitType.knight,
              hp: i % 4 == 0 ? 20 : null),
    ];
    m.update(units: after, buildings: [Building.create(BuildingType.cityCenter, const Position(x: 6, y: 6), ownerID: 'me')], now: 1);
    final models = ModelPainter();
    Color colorOf(String id, bool own) => own ? Ui3dTheme.ownColor : Ui3dTheme.enemyColors.first;

    // Screens over several parts of the area (in base pixels), at several times.
    for (final view in [
      const Rect.fromLTWH(-200, 0, 300, 250),
      const Rect.fromLTWH(-60, 120, 220, 160),
      const Rect.fromLTWH(100, 200, 260, 200),
    ]) {
      for (final now in [1.05, 1.3, 1.6]) {
        Future<List<int>> shot({required bool cull}) async {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          canvas.clipRect(Offset.zero & view.size);
          canvas.translate(-view.left, -view.top);
          m.paintEffects(canvas, now, field, models, colorOf, view: cull ? view : null);
          final picture = recorder.endRecording();
          final image = await picture.toImage(view.width.toInt(), view.height.toInt());
          final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
          picture.dispose();
          image.dispose();
          return bytes!.buffer.asUint8List();
        }

        final all = await shot(cull: false);
        expect(all.any((b) => b != 0), isTrue, reason: 'something shows in $view at $now');
        expect(await shot(cull: true), all, reason: '$view at $now');
      }
    }
    models.dispose();
  });
}
