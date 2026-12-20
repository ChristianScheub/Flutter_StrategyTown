import 'package:flutter_city_frontend/ui_scene/realistic/frame_pacer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a high pixel ratio is capped, a low one is kept', () {
    expect(capPixelRatio(3, 2.25), 2.25);
    expect(capPixelRatio(2, 2.25), 2);
    expect(capPixelRatio(1, 2.25), 1);
    expect(capPixelRatio(3, 0), 3);
  });
}
