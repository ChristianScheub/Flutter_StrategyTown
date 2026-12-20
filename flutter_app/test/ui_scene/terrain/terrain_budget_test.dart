import 'package:flutter_city_frontend/ui_scene/terrain/terrain_layer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the work budget grows with the frame time, within limits', () {
    expect(TerrainLayer.budgetFor(0, 5000), 5000);
    expect(TerrainLayer.budgetFor(8000, 5000), 5000); // fast frames: base budget
    expect(TerrainLayer.budgetFor(40000, 5000), 10000);
    expect(TerrainLayer.budgetFor(125000, 5000), 24000);
    expect(TerrainLayer.budgetFor(1000000, 5000), 24000);
  });
}
