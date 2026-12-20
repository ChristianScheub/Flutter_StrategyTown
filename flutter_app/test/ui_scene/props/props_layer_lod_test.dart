import 'package:flutter_city_frontend/ui_scene/props/props_layer.dart';
import 'package:flutter_test/flutter_test.dart';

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

  test('zoomed out, only the chunks around the centre get grass', () {
    expect(PropsLayer.detailRadiusFor(28), 2);
    expect(PropsLayer.detailRadiusFor(50), 2);
    expect(PropsLayer.detailRadiusFor(51), 1);
    expect(PropsLayer.detailRadiusFor(200), 1);
  });
}
