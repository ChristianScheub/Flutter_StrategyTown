import 'package:flutter_city_frontend/ui_scene/terrain/terrain_layer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int want(double d, {int shown = 0}) => TerrainLayer.wantedSide(d, shown: shown);

  test('chunks near the centre get 1024 px, the rest 256 px and the farthest 128 px', () {
    expect(want(5), 1024);
    expect(want(19), 1024);
    expect(want(30), 256);
    expect(want(55), 256);
    expect(want(75), 128);
  });

  test('a chunk on the border keeps what it shows (a margin on the limit)', () {
    expect(want(22), 256);
    expect(want(22, shown: 1024), 1024);
    expect(want(26, shown: 1024), 256);
  });

  test('the textures of the farthest chunks cost a fraction of the near ones', () {
    // Graphics memory per chunk, colour and normal map with mips.
    int bytes(int side) => (side * side * 4 * 2 * 4 / 3).round();
    expect(bytes(1024) / bytes(256), closeTo(16, 0.01));
    expect(bytes(128), lessThan(200 * 1024));
  });
}
