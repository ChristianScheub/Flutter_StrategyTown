import 'package:flutter_city_frontend/ui_scene/props/prop_placer.dart';
import 'package:flutter_city_frontend/ui_scene/props/props_layer.dart';
import 'package:flutter_city_frontend/ui_scene/props/vegetation_table.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  final screens = {Position(x: 10, y: 20): PropPlacer.centreSight};
  double at(double dx, double dz) => PropPlacer.treeScale(10 + dx, 20 + dz, screens);

  test('trees between the camera and a building are lowered, others keep their size', () {
    // The camera stands toward +x and +z.
    expect(at(1, 1), PropPlacer.sightScale);
    expect(at(1, 0.2), PropPlacer.sightScale);
    expect(at(1.6, 1.6), PropPlacer.sightScale);
    // Behind, beside and far in front.
    expect(at(-1, -1), 1);
    expect(at(2, -2), 1);
    expect(at(-2, 2), 1);
    expect(at(3, 3), 1);
    expect(PropPlacer.treeScale(11, 21, const {}), 1);
  });

  test('every tree of the vegetation table is known as a tree', () {
    final table = VegetationTable.standard;
    for (final v in table.variantsById.values) {
      final tree = ['spruce', 'pine', 'oak', 'birch'].any(v.file.startsWith);
      expect(PropsLayer.treeKinds.contains(v.id), tree, reason: v.id);
    }
  });
}
