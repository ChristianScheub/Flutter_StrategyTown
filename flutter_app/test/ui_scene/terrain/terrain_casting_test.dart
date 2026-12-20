import 'package:flutter_city_frontend/ui_scene/terrain/terrain_layer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only near chunks cast shadows, with a margin', () {
    expect(TerrainLayer.castsAt(0, was: true), isTrue);
    expect(TerrainLayer.castsAt(60, was: true), isFalse);
    expect(TerrainLayer.castsAt(43, was: true), isTrue);
    expect(TerrainLayer.castsAt(43, was: false), isFalse);
    expect(TerrainLayer.castsAt(35, was: false), isTrue);
  });
}
