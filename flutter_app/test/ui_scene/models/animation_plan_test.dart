import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_city_frontend/ui_scene/models/objects/animation_plan.dart';

void main() {
  const twoPi = 2 * math.pi;

  group('which models move', () {
    test('the mill turns its sails, aircraft turn propellers', () {
      expect(AnimationPlan.partsFor('mill'), ['sails']);
      expect(AnimationPlan.partsFor('bomber'), AnimationPlan.propellerParts);
      expect(AnimationPlan.partsFor('fighter'), AnimationPlan.propellerParts);
      for (final id in ['attack_helicopter', 'transport_helicopter', 'asw_helicopter']) {
        expect(AnimationPlan.partsFor(id), AnimationPlan.propellerParts);
      }
      expect(AnimationPlan.partsFor('farm'), isEmpty);
    });

    test('boats bob, other models do not', () {
      expect(AnimationPlan.bobs('galleon'), isTrue);
      expect(AnimationPlan.bobs('fishing_boat'), isTrue);
      for (final id in ['carrier', 'destroyer', 'galley', 'submarine', 'nuclear_submarine', 'missile_submarine', 'unmanned_submarine', 'sea_drone']) {
        expect(AnimationPlan.bobs(id), isTrue, reason: id);
      }
      expect(AnimationPlan.bobs('mill'), isFalse);
      expect(AnimationPlan.bobs('bomber'), isFalse);
    });

    test('isAnimated is false for a plain model (nothing to do per frame)', () {
      expect(AnimationPlan.isAnimated('tower'), isFalse);
      expect(AnimationPlan.isAnimated('lighthouse'), isFalse);
      expect(AnimationPlan.isAnimated('mill'), isTrue);
      expect(AnimationPlan.isAnimated('cruiser'), isTrue);
    });
  });

  group('speeds', () {
    test('the sails make one turn in about 10 seconds', () {
      expect(AnimationPlan.turnsPerSecondFor('mill'), closeTo(0.1, 1e-12));
      // Half a turn after 5 s, from the same starting phase.
      const id = 'mill-1';
      final a = AnimationPlan.poseFor('mill', id, 0).spin;
      final half = AnimationPlan.poseFor('mill', id, 5).spin;
      final full = AnimationPlan.poseFor('mill', id, 10).spin;
      expect(_angleDiff(half, a), closeTo(math.pi, 1e-9));
      expect(_angleDiff(full, a), closeTo(0, 1e-9));
    });

    test('propellers turn 2 times per second', () {
      expect(AnimationPlan.turnsPerSecondFor('bomber'), 2.0);
      const id = 'plane-7';
      final a = AnimationPlan.poseFor('bomber', id, 0).spin;
      final quarter = AnimationPlan.poseFor('bomber', id, 0.25).spin;
      expect(_angleDiff(quarter, a), closeTo(math.pi, 1e-9)); // half a turn in a quarter second
    });
  });

  group('phase', () {
    test('phaseOf is in [0, 1) and stable for the same id', () {
      for (final id in ['a', 'b', 'unit_12', 'mill-9', '', 'ü']) {
        final p = AnimationPlan.phaseOf(id);
        expect(p, greaterThanOrEqualTo(0));
        expect(p, lessThan(1));
        expect(AnimationPlan.phaseOf(id), p);
      }
    });

    test('different ids get different phases', () {
      final phases = {for (var i = 0; i < 50; i++) AnimationPlan.phaseOf('unit_$i')};
      expect(phases.length, 50);
    });

    test('the same id gives the same pose for the same time (deterministic)', () {
      final a = AnimationPlan.poseFor('galleon', 'ship-3', 12.345);
      final b = AnimationPlan.poseFor('galleon', 'ship-3', 12.345);
      expect(b.lift, a.lift);
      expect(b.roll, a.roll);
      expect(b.pitch, a.pitch);
      expect(b.spin, a.spin);
    });

    test('two windmills are not in step', () {
      final a = AnimationPlan.poseFor('mill', 'mill-1', 3).spin;
      final b = AnimationPlan.poseFor('mill', 'mill-2', 3).spin;
      expect(a, isNot(closeTo(b, 1e-6)));
    });
  });

  group('bobbing', () {
    test('lift, roll and pitch stay inside their amplitude bounds', () {
      for (var i = 0; i < 400; i++) {
        final pose = AnimationPlan.poseFor('warship', 'ship_$i', i * 0.37);
        expect(pose.lift.abs(), lessThanOrEqualTo(AnimationPlan.bobLift + 1e-12));
        expect(pose.roll.abs(), lessThanOrEqualTo(AnimationPlan.bobRoll + 1e-12));
        expect(pose.pitch.abs(), lessThanOrEqualTo(AnimationPlan.bobPitch + 1e-12));
      }
    });

    test('the bob amplitudes are small and gentle', () {
      expect(AnimationPlan.bobLift, lessThanOrEqualTo(0.05)); // a tile is one unit
      expect(AnimationPlan.bobRoll, lessThanOrEqualTo(_deg(5)));
      expect(AnimationPlan.bobPitch, lessThanOrEqualTo(_deg(5)));
    });

    test('the bob moves: lift is not constant over one period', () {
      const id = 'boat-1';
      final lifts = [for (var t = 0.0; t < AnimationPlan.bobPeriod; t += 0.1) AnimationPlan.poseFor('galleon', id, t).lift];
      final lo = lifts.reduce(math.min), hi = lifts.reduce(math.max);
      expect(hi - lo, greaterThan(AnimationPlan.bobLift));
    });

    test('a boat is still when the model has no motion', () {
      final pose = AnimationPlan.poseFor('tower', 'x', 4);
      expect(pose.spin, 0);
      expect(pose.lift, 0);
      expect(pose.roll, 0);
      expect(pose.pitch, 0);
    });
  });

  test('spin is always inside [0, 2π)', () {
    for (var i = 0; i < 200; i++) {
      final s = AnimationPlan.poseFor('bomber', 'p$i', i * 1.7).spin;
      expect(s, greaterThanOrEqualTo(0));
      expect(s, lessThan(twoPi));
    }
  });
}

double _deg(double d) => d * math.pi / 180;

/// The smallest absolute difference between two angles, in [0, π].
double _angleDiff(double a, double b) {
  const twoPi = 2 * math.pi;
  var d = (a - b) % twoPi;
  if (d > math.pi) d = twoPi - d;
  return d;
}
