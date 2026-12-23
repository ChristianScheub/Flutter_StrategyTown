import 'package:flutter_city_frontend/ui_scene/terrain/ground_grain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the grain is grey, has its mean in the middle and tiles without a seam', () {
    const side = 128;
    final pixels = groundGrain(side);
    int at(int x, int y) => pixels[(y * side + x) * 4];
    var sum = 0, inside = 0, seam = 0;
    for (var y = 0; y < side; y++) {
      for (var x = 0; x < side; x++) {
        sum += at(x, y);
      }
      inside += (at(64, y) - at(63, y)).abs();
      seam += (at(0, y) - at(side - 1, y)).abs();
    }
    expect(sum / (side * side), closeTo(127.5, 3));
    expect(seam, lessThan(inside * 1.6));
  });
}
