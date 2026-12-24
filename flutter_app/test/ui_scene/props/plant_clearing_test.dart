import 'package:flutter/material.dart' show Color, Colors;
import 'package:flutter_city_frontend/ui_scene/models/objects/objects_plan.dart';
import 'package:flutter_city_frontend/ui_scene/models/objects_layer.dart';
import 'package:flutter_city_frontend/ui_scene/props/plant_clearing.dart';
import 'package:flutter_city_frontend/ui_scene/props/prop_placer.dart';
import 'package:flutter_city_frontend/ui_scene/props/props_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

const at = Position(x: 10, y: 20);

double size(double dx, double dz, [Set<Position>? units]) => PropPlacer.coverScale(10 + dx, 20 + dz, units ?? {at});

Unit unit(int x, int y, {UnitType type = UnitType.settler, String owner = 'me'}) =>
    UnitFactory.createUnit(type, Position(x: x, y: y), ownerID: owner);

void main() {
  test('plants on a unit and between it and the camera are small, the wood around keeps its size', () {
    // The camera stands toward +x and +z.
    expect(size(0, 0), PropPlacer.unitScale);
    expect(size(0.5, 0.5), PropPlacer.unitScale);
    expect(size(1, 0.6), PropPlacer.unitScale);
    // Farther in front, a tall tree would still reach over the unit: half size.
    expect(size(1.6, 1.6), PropPlacer.unitFarScale);
    // Behind the unit, beside the strip and far in front.
    expect(size(-0.5, -0.5), 1);
    expect(size(1, -1), 1);
    expect(size(-1, 1), 1);
    expect(size(2.5, 2.5), 1);
    // Near one unit and farther from another: the nearer decides.
    expect(size(1.6, 1.6, {at, const Position(x: 11, y: 21)}), PropPlacer.unitScale);
    expect(size(0, 0, {}), 1);
  });

  test('a forest tile with a unit on it keeps its trees behind the unit: it still reads as a wood with wood', () {
    final back = [for (final (dx, dz) in const [(-0.5, -0.4), (-0.3, -0.5), (-0.55, -0.25)]) size(dx, dz)];
    expect(back.where((s) => s == 1).length, greaterThanOrEqualTo(3));
  });

  test('plants shrink and grow back smoothly in the time of a step, or at once when asked', () {
    final clearing = PlantClearing();
    const plant = (10.5, 20.5);
    Iterable<(double, double)> near(Set<Position> _) => const [plant];
    expect(clearing.follow({at}, 1, plantsNear: near), [plant]);
    expect(clearing.factor(plant.$1, plant.$2, 1), 1);
    final half = clearing.factor(plant.$1, plant.$2, 1 + PlantClearing.seconds / 2);
    expect(half, inExclusiveRange(PropPlacer.unitScale, 1));
    expect(clearing.step(1.1), [plant]);
    expect(clearing.moving, isTrue);
    expect(clearing.step(2), [plant]);
    expect(clearing.moving, isFalse);
    expect(clearing.factor(plant.$1, plant.$2, 2), PropPlacer.unitScale);
    // The unit leaves: the plant grows back from its small size.
    clearing.follow({}, 3, plantsNear: near);
    expect(clearing.factor(plant.$1, plant.$2, 3), PropPlacer.unitScale);
    expect(clearing.factor(plant.$1, plant.$2, 4), 1);
    // Rounds that run on their own: everything is where it ends up.
    clearing.follow({at}, 5, plantsNear: near, jump: true);
    expect(clearing.factor(plant.$1, plant.$2, 5), PropPlacer.unitScale);
  });

  test('a step between two tiles leaves a plant both tiles cover as it is', () {
    final clearing = PlantClearing();
    const plant = (11.0, 21.0);
    Iterable<(double, double)> near(Set<Position> _) => const [plant];
    clearing.follow({at}, 0, plantsNear: near, jump: true);
    expect(clearing.follow({const Position(x: 11, y: 21)}, 1, plantsNear: near), isEmpty);
  });

  test('only units the player sees clear their place: nothing under the fog shows itself', () {
    final tiles = PropsLayer.unitTiles(
      units: [unit(1, 1)],
      enemyUnits: [unit(5, 5, owner: 'foe'), unit(9, 9, owner: 'foe')],
      inSight: (p) => p.x < 7,
    );
    expect(tiles, {const Position(x: 1, y: 1), const Position(x: 5, y: 5)});
    // Aircraft fly above the woods.
    expect(PropsLayer.unitTiles(units: [unit(1, 1, type: UnitType.fighter)], enemyUnits: const []), isEmpty);
  });

  test('the owner ring: wider, lighter than the owner colour, inside the selection ring', () {
    expect(ObjectsLayer.teamRingOuter + ObjectsLayer.teamRimWidth, lessThan(0.38));
    expect(ObjectsLayer.teamRingOuter - ObjectsLayer.teamRingInner, greaterThan(0.08));
    expect(teamRingMid, closeTo((ObjectsLayer.teamRingInner + ObjectsLayer.teamRingOuter) / 2, 0.001));
    // Contrast against the dark rim and a mid-green ground, for the darkest owner colours used.
    for (final Color own in [Colors.blue.shade800, Colors.red.shade800, Colors.purple.shade800]) {
      final ring = ObjectsLayer.teamRingColor(own).computeLuminance();
      final rim = ObjectsLayer.teamRimColor.computeLuminance();
      expect((ring + 0.05) / (rim + 0.05), greaterThan(3));
    }
  });
}
