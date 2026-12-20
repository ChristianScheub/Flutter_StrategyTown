import 'dart:math' as math;

import 'package:flutter_city_frontend/ui_scene/look/look_applier.dart';
import 'package:flutter_city_frontend/ui_scene/look/look_preset.dart';
import 'package:flutter_scene/scene.dart' show DirectionalShadowFilter;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const p = LookPreset.day;

  test('the sun is above the horizon, shines downward and its colour is sane', () {
    expect(p.sun.direction.y, lessThan(0));
    expect(p.sun.elevationDegrees, inInclusiveRange(15, 60));
    final to = p.sun.toSun;
    expect(to.x * to.x + to.y * to.y + to.z * to.z, closeTo(1, 1e-9));
    expect(p.sun.intensity, inInclusiveRange(1, 8));
    for (final c in p.sun.color.channels) {
      expect(c, inInclusiveRange(0, 1));
    }
  });

  test('shadow settings are decent but not extreme (the web build has to run)', () {
    expect(p.sun.castsShadows, isTrue);
    expect(p.sun.shadowCascades, inInclusiveRange(2, 4));
    expect(p.sun.shadowMapResolution, inInclusiveRange(1024, 4096));
    expect(p.sun.shadowSoftness, greaterThan(0));
    expect(p.sun.shadowMaxDistance, inInclusiveRange(30, 300));
    expect(p.sun.shadowStrength, inInclusiveRange(0.5, 1));
  });

  test('the fog takes the colour of the horizon and fades far terrain softly', () {
    expect(p.fog.enabled, isTrue);
    expect(p.fog.color, p.sky.horizon);
    expect(p.fog.focusOpacity, inInclusiveRange(0.0, 0.25));
    expect(p.fog.maxOpacity, inInclusiveRange(0.5, 1));
    // Exponential fog: the share of fog at the look-at point is the configured one
    // for every camera distance, and far terrain (4 and 12 times as far) fades softly.
    for (final cam in [8.0, 30.0, 120.0]) {
      final d = p.fog.densityFor(cam);
      double fog(double dist) => 1 - math.exp(-d * dist);
      expect(fog(cam), closeTo(p.fog.focusOpacity, 1e-9));
      expect(fog(cam * 4), inInclusiveRange(0.2, 0.6));
      expect(fog(cam * 12), greaterThan(0.6));
    }
    expect(p.fog.densityFor(60), lessThan(p.fog.densityFor(20)));
  });

  test('post effects stay in sane ranges', () {
    expect(p.exposure, inInclusiveRange(0.5, 2));
    expect(p.ambientIntensity, inInclusiveRange(0.3, 2));
    expect(p.ao.radius, inInclusiveRange(0.1, 3));
    expect(p.bloom.intensity, inInclusiveRange(0, 0.6));
    expect(p.bloom.threshold, greaterThanOrEqualTo(0.8));
    expect(p.grading.saturation, inInclusiveRange(1.0, 1.4));
    expect(p.grading.contrast, inInclusiveRange(1.0, 1.3));
    expect(p.grading.temperature, inInclusiveRange(0, 0.4));
    expect(p.vignette.intensity, inInclusiveRange(0, 0.6));
  });

  test('the focus distance follows the camera distance', () {
    final f = p.focus;
    expect(f.focusDistance(40), greaterThan(f.focusDistance(20)));
    expect(f.focusDistance(20), greaterThan(f.focusDistance(10)));
    expect(f.focusDistance(30), closeTo(30 * f.distanceFactor, 1e-9));
    expect(f.focusRange(30), closeTo(f.focusDistance(30) * f.rangeFactor, 1e-9));
    // A camera at the target (or a bad value) never gives a zero or negative focus.
    expect(f.focusDistance(0), greaterThan(0));
    expect(f.focusDistance(-5), greaterThan(0));
  });

  test('the water parameters are in sane ranges', () {
    final w = p.water;
    expect(w.waveAmplitude, inInclusiveRange(0.0, 0.2));
    expect(w.shoreFadeDepth, greaterThan(0));
    expect(w.foamWidth, inInclusiveRange(0.02, 0.5));
    expect(w.deepDepth, greaterThan(w.foamWidth));
    expect(w.shallowAlpha, lessThan(w.deepAlpha));
    expect(w.reflectivity, inInclusiveRange(0, 1));
  });

  test('the shadow distance follows the camera but never exceeds the preset', () {
    final cap = p.sun.shadowMaxDistance;
    expect(LookApplier.shadowDistance(16.5, cap), closeTo(56.1, 0.01)); // closest zoom
    expect(LookApplier.shadowDistance(5, cap), 48); // very close: not below the floor
    expect(LookApplier.shadowDistance(100, cap), cap); // far out: as before
    var last = 0.0;
    for (var d = 10.0; d < 80; d += 5) {
      final v = LookApplier.shadowDistance(d, cap);
      expect(v, greaterThanOrEqualTo(last));
      last = v;
    }
  });

  test('zoomed out, the sun needs fewer shadow cascades, with a margin at the borders', () {
    expect(LookApplier.cascadeCount(16.5, 3), 3);
    expect(LookApplier.cascadeCount(30, 3), 2);
    expect(LookApplier.cascadeCount(60, 3), 1);
    expect(LookApplier.cascadeCount(30, 1), 1);
    // Just past the border the count stays, clearly past it changes.
    expect(LookApplier.cascadeCount(25, 3, was: 3), 3);
    expect(LookApplier.cascadeCount(27, 3, was: 3), 2);
    expect(LookApplier.cascadeCount(23, 3, was: 2), 2);
    expect(LookApplier.cascadeCount(20, 3, was: 2), 3);
  });

  test('the sun filters its shadow edge with the cheap bilinear grid', () {
    expect(LookApplier.shadowFilter, DirectionalShadowFilter.bilinearPcf);
  });
}
