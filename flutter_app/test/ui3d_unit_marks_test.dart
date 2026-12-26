import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:flutter_city_frontend/ui3d/render/models.dart';
import 'package:flutter_city_frontend/ui3d/render/scene.dart';
import 'package:flutter_city_frontend/ui3d/render/scene_painter.dart';

void main() {
  test('action dots: one row up to six, two centred rows up to ten', () {
    expect(ModelPainter.actionDots(0), isEmpty);
    expect(ModelPainter.actionDots(11), isEmpty);
    expect(ModelPainter.actionDots(6).map((d) => d.dy).toSet(), {0.0});
    for (var n = 7; n <= 10; n++) {
      final dots = ModelPainter.actionDots(n);
      expect(dots, hasLength(n));
      final top = dots.where((d) => d.dy == 0), rest = dots.where((d) => d.dy > 0);
      expect(top, hasLength(5));
      for (final row in [top, rest]) {
        expect(row.fold(0.0, (sum, Offset d) => sum + d.dx), closeTo(0, 1e-9));
      }
    }
  });

  test('the faded look of a flying unit holds its model and the ground below', () {
    const ground = Offset(100, 200);
    const lift = 40.0;
    final o = SceneObject(
      kind: SceneKind.unit,
      id: 'u',
      position: const Position(x: 0, y: 0),
      own: true,
      ground: ground,
      lift: lift,
      // (as SceneLayout builds it: already at the height it flies)
      hitBox: Rect.fromLTRB(ground.dx - 16, ground.dy - lift - 20, ground.dx + 16, ground.dy - lift + 6),
      order: 0,
    );
    final box = ScenePainter.fadeBounds(o);
    for (final at in [o.hitBox.topLeft, o.hitBox.bottomRight, ground, ground.translate(0, 5)]) {
      expect(box.contains(at), isTrue, reason: '$at');
    }
  });
}
