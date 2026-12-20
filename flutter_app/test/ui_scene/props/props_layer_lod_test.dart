import 'package:flutter_city_frontend/ui_scene/props/props_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  test('close to the camera is near, far from it is far', () {
    expect(PropsLayer.isFar(0, 16, wasFar: false), isFalse);
    expect(PropsLayer.isFar(60, 16, wasFar: false), isTrue);
    expect(PropsLayer.isFar(0, 60, wasFar: false), isTrue);
  });

  test('a chunk on the border keeps its state (margin)', () {
    // 40 * 1.12 = 44.8 to turn far, 40 * 0.88 = 35.2 to turn near again.
    expect(PropsLayer.isFar(40, 0, wasFar: false), isFalse);
    expect(PropsLayer.isFar(40, 0, wasFar: true), isTrue);
    expect(PropsLayer.isFar(36, 0, wasFar: true), isTrue);
    expect(PropsLayer.isFar(30, 0, wasFar: true), isFalse);
  });

  test('grass and the other small plants are shown one ring of chunks around the centre', () {
    expect(PropsLayer.detailRadiusFor(28), 1);
    expect(PropsLayer.detailRadiusFor(50), 1);
    expect(PropsLayer.detailRadiusFor(200), 1);
  });

  test('zoomed out, the plants are thinned in two steps with a margin', () {
    expect(PropsLayer.thinLevelFor(28, was: 0), 0);
    expect(PropsLayer.thinLevelFor(50, was: 0), 0);
    expect(PropsLayer.thinLevelFor(51, was: 0), 1);
    expect(PropsLayer.thinLevelFor(70, was: 1), 1);
    expect(PropsLayer.thinLevelFor(71, was: 1), 2);
    // Back in: a level only drops once the view is 8 % inside its limit.
    expect(PropsLayer.thinLevelFor(49, was: 1), 1);
    expect(PropsLayer.thinLevelFor(46, was: 1), 0);
    expect(PropsLayer.thinLevelFor(66, was: 2), 2);
    expect(PropsLayer.thinLevelFor(64, was: 2), 1);
  });

  test('the same plants stay, and a plant kept at a low share is kept at a high one', () {
    final placed = [
      for (var i = 0; i < 400; i++) vm.Matrix4.translation(vm.Vector3(i * 0.37, 0, (i * 7 % 53) * 1.13)),
    ];
    final low = placed.where((m) => PropsLayer.keeps(m, PropsLayer.smallKeep[2])).toList();
    final mid = placed.where((m) => PropsLayer.keeps(m, PropsLayer.smallKeep[1])).toList();
    expect(placed.every((m) => PropsLayer.keeps(m, 1.0)), isTrue);
    expect(low.every(mid.contains), isTrue);
    expect(low.length / placed.length, closeTo(PropsLayer.smallKeep[2], 0.1));
    expect(mid.length / placed.length, closeTo(PropsLayer.smallKeep[1], 0.1));
    expect(low.map((m) => m.getTranslation()), placed.where((m) => PropsLayer.keeps(m, PropsLayer.smallKeep[2])).map((m) => m.getTranslation()));
  });
}
