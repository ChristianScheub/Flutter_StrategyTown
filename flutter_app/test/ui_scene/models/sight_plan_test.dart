import 'dart:math' as math;

import 'package:flutter_city_frontend/ui_scene/models/objects/objects_plan.dart';
import 'package:flutter_city_frontend/ui_scene/models/objects/sight_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../../ui3d/fake_map.dart';

const tile = Position(x: 10, y: 10);
const unit = SightUnit(10, 0, 10, tile);

/// A tower one tile toward the camera (straight down the screen).
CoverBox boxAt(int x, int y, {double height = 1.7, double half = 0.3}) =>
    CoverBox(x: x.toDouble(), z: y.toDouble(), bottom: 0, top: height, half: half);

void main() {
  group('stepping in front of a building', () {
    test('a unit steps forward on a building tile, never on a wall', () {
      expect(stepFor(null), 0);
      expect(stepFor('wall'), 0);
      expect(stepFor('farm'), greaterThan(0));
      expect(stepFor('cityCenter'), stepFor('farm'));
      // Still on its own tile.
      expect(stepFor('cityCenter'), lessThan(0.5));
    });

    test('several units stay on the front of their own tile', () {
      for (var count = 1; count <= 16; count++) {
        for (final o in spreadOffsets(count)) {
          final p = frontSpread(o);
          expect(buildingStep + math.max(p.x, p.y), lessThan(0.56), reason: '$count units');
          expect(buildingStep + math.min(p.x, p.y), greaterThan(0.2), reason: '$count units');
        }
      }
    });

    test('the step glides like a step to another tile', () {
      final motion = UnitMotion();
      motion.observe('u', 3, 4, 0);
      motion.observe('u', 3, 4, 1, 0.3);
      expect(motion.position('u', 1), const math.Point(3.0, 4.0));
      expect(motion.anyGliding(1.1), isTrue);
      expect(motion.position('u', 2).x, closeTo(3.3, 1e-9));
      motion.observe('u', 3, 4, 3, 0.3);
      expect(motion.anyGliding(3), isFalse);
    });
  });

  group('buildings that hide a unit', () {
    test('a tall building toward the camera does', () {
      expect(coveringBuildings([unit], {const Position(x: 11, y: 11): boxAt(11, 11)}),
          {const Position(x: 11, y: 11)});
    });

    test('a low one does not, nor one behind the unit', () {
      expect(coveringBuildings([unit], {const Position(x: 11, y: 11): boxAt(11, 11, height: 0.3)}), isEmpty);
      expect(coveringBuildings([unit], {const Position(x: 9, y: 9): boxAt(9, 9)}), isEmpty);
    });

    test('the building on the unit\'s own tile never does', () {
      expect(coveringBuildings([unit], {tile: boxAt(10, 10, half: 0.49)}), isEmpty);
    });

    test('nor does a building far off', () {
      expect(coveringBuildings([unit], {const Position(x: 14, y: 14): boxAt(14, 14)}), isEmpty);
    });

    test('toward the screen\'s edge the look is flatter and sideways: the camera\'s own place counts', () {
      final beside = {const Position(x: 11, y: 10): boxAt(11, 10, height: 1.5, half: 0.45)};
      expect(coveringBuildings([unit], beside, eye: vm.Vector3(20, 6, 10)), isNotEmpty);
      expect(coveringBuildings([unit], beside, eye: vm.Vector3(10, 20, 10)), isEmpty);
    });

    test('without a unit nothing is see-through', () {
      expect(coveringBuildings(const [], {const Position(x: 11, y: 11): boxAt(11, 11)}), isEmpty);
    });
  });

  group('the height a unit stands at', () {
    // Ground that falls away from the middle of the tile (10, 10).
    double slope(double x, double z) => -(x - 10) - (z - 10);
    final steps = {tile: buildingStep};

    test('on the front corner it is the building\'s floor, far off the ground', () {
      expect(standHeight(10.4, 10.4, steps, slope), closeTo(buildingFloor, 1e-9));
      expect(standHeight(10.4, 10.4, const {}, slope), closeTo(-0.8, 1e-9));
      expect(standHeight(12, 12, steps, slope), slope(12, 12));
    });

    test('walking up to it does not jump', () {
      var last = standHeight(11.4, 11.4, steps, slope) - slope(11.4, 11.4);
      for (var d = 11.39; d >= 10.4; d -= 0.01) {
        final above = standHeight(d, d, steps, slope) - slope(d, d);
        expect((above - last).abs(), lessThan(0.08));
        last = above;
      }
    });
  });

  group('wall pieces under a unit', () {
    Unit at(String id, int x, UnitType type) => TestUnit(id: id, position: Position(x: x, y: 0), ownerID: 'a', type: type);

    test('own units count, an opponent only in sight, aircraft never', () {
      final tiles = wallUnitTiles(
        units: [at('a', 1, UnitType.settler)],
        enemyUnits: [at('b', 2, UnitType.settler), at('c', 3, UnitType.settler)],
        inSight: (p) => p.x != 3,
      );
      expect(tiles, {const Position(x: 1, y: 0), const Position(x: 2, y: 0)});
    });
  });
}
