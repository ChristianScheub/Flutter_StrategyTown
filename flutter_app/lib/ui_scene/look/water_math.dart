import 'dart:math' as math;

import 'look_preset.dart';

/// The pure rules of the water surface: depth to colour, foam from depth and the
/// wave function. The shader in `assets/water.fmat` repeats the wave table and the
/// shape of these functions; keep the two in step.
///
/// "Depth" is how far the ground lies below the water level (world units); it is
/// zero at the shore, negative on land and positive in the water.
class WaterMath {
  final WaterLook look;

  const WaterMath(this.look);

  /// The swell: direction (unit), wavelength in world units, share of the
  /// amplitude and speed factor. The shares add up to 1, so the height never
  /// exceeds the amplitude.
  static const List<WaveTerm> swell = [
    WaveTerm(0.8, 0.6, 9.0, 0.5, 0.9),
    WaveTerm(-0.5, 0.866, 5.5, 0.3, 1.1),
    WaveTerm(0.2, -0.98, 3.1, 0.2, 1.4),
  ];

  /// Small ripples that only bend the surface normal (the shader adds them).
  static const List<WaveTerm> ripples = [
    WaveTerm(-0.7, 0.714, 1.3, 0.5, 1.8),
    WaveTerm(0.95, 0.31, 0.8, 0.3, 2.2),
    WaveTerm(0.1, 1.0, 0.5, 0.2, 2.6),
  ];

  static double smoothstep(double a, double b, double x) {
    final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  /// 0 (shallow colour) to 1 (deep colour) at [depth].
  double depthFactor(double depth) => smoothstep(0, look.deepDepth, depth);

  /// The colour of the water over ground [depth] below the surface.
  LookRgb colorAt(double depth) => look.shallow.lerp(look.deep, depthFactor(depth));

  /// How opaque the water is at [depth]: nearly clear at the shore, dense when deep.
  double alphaAt(double depth) =>
      look.shallowAlpha + (look.deepAlpha - look.shallowAlpha) * smoothstep(0, look.deepDepth * 0.8, depth);

  /// Foam strength (0 to [WaterLook.foamStrength]) at [depth]: only in a band at the
  /// shore, strongest where the water meets the ground, none in open water.
  double foamAt(double depth) {
    final band = 1 - smoothstep(look.foamWidth * 0.3, look.foamWidth, depth);
    final edge = smoothstep(-0.04, 0.0, depth);
    return band * edge * look.foamStrength;
  }

  /// How much of the wave height is kept at [depth]: none at the shore, all from
  /// [WaterLook.shoreFadeDepth] on.
  double shoreDamp(double depth) => smoothstep(0, look.shoreFadeDepth, depth);

  /// The height of the water surface above the water level at (x, z) and time [t]
  /// seconds, over ground [depth] below. Deterministic and bounded by
  /// [WaterLook.waveAmplitude].
  double waveHeight(double x, double z, double t, double depth) {
    var h = 0.0;
    for (final w in swell) {
      final k = 2 * math.pi / (w.wavelength * look.waveScale);
      h += w.share * math.sin(k * (w.dx * x + w.dz * z) + k * 2.0 * look.waveSpeed * w.speed * t);
    }
    return h * look.waveAmplitude * shoreDamp(depth);
  }
}

/// One directional sine of the wave sum.
class WaveTerm {
  final double dx;
  final double dz;
  final double wavelength;
  final double share;
  final double speed;

  const WaveTerm(this.dx, this.dz, this.wavelength, this.share, this.speed);
}
