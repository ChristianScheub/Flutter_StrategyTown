/// The look of the realistic map as one plain data object: light, sky, fog, post
/// effects and water. Nothing here touches the engine; [LookApplier] copies a
/// preset onto a scene, and a different preset later is swapped as a whole.
library;

import 'dart:math' as math;

/// A linear-light RGB triple (what the engine's lights and fog take).
class LookRgb {
  final double r;
  final double g;
  final double b;

  const LookRgb(this.r, this.g, this.b);

  List<double> get channels => [r, g, b];

  /// The colour [t] of the way from this one to [other].
  LookRgb lerp(LookRgb other, double t) {
    if (t <= 0) return this;
    if (t >= 1) return other;
    return LookRgb(r + (other.r - r) * t, g + (other.g - g) * t, b + (other.b - b) * t);
  }

  @override
  bool operator ==(Object other) => other is LookRgb && other.r == r && other.g == g && other.b == b;

  @override
  int get hashCode => Object.hash(r, g, b);

  @override
  String toString() => 'LookRgb($r, $g, $b)';
}

/// A direction or point in world space.
class LookVec3 {
  final double x;
  final double y;
  final double z;

  const LookVec3(this.x, this.y, this.z);

  @override
  bool operator ==(Object other) => other is LookVec3 && other.x == x && other.y == y && other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);
}

/// The tone mapping operators a preset can ask for.
enum LookToneMapping { pbrNeutral, aces, agx }

/// The sun: a directional light with cascaded, soft shadows.
class SunLook {
  /// The direction the light travels (from the sun toward the scene).
  final LookVec3 direction;
  final LookRgb color;
  final double intensity;
  final bool castsShadows;
  final int shadowCascades;
  final int shadowMapResolution;

  /// Softness of the shadow edge (world units of penumbra, roughly).
  final double shadowSoftness;
  final double shadowMaxDistance;
  final double shadowStrength;
  final double shadowDepthBias;
  final double shadowNormalBias;

  /// How much of the ambient light a shadow also darkens (0 keeps the sky light).
  final double shadowAmbientStrength;

  const SunLook({
    required this.direction,
    required this.color,
    required this.intensity,
    required this.castsShadows,
    required this.shadowCascades,
    required this.shadowMapResolution,
    required this.shadowSoftness,
    required this.shadowMaxDistance,
    required this.shadowStrength,
    required this.shadowDepthBias,
    required this.shadowNormalBias,
    required this.shadowAmbientStrength,
  });

  /// Direction toward the sun, unit length (what the sky disk and the water use).
  LookVec3 get toSun {
    final len = _length(direction);
    return LookVec3(-direction.x / len, -direction.y / len, -direction.z / len);
  }

  /// Height of the sun over the horizon in degrees.
  double get elevationDegrees {
    final s = toSun;
    return _asinDeg(s.y);
  }
}

/// The sky behind the map: a gradient from the horizon to the zenith, with a sun disk.
class SkyLook {
  final LookRgb zenith;

  /// Also the colour of the fog, so far terrain fades into the sky.
  final LookRgb horizon;
  final LookRgb ground;

  /// Linear HDR colour of the sun disk.
  final LookRgb sunDisk;
  final double sunSharpness;

  const SkyLook({
    required this.zenith,
    required this.horizon,
    required this.ground,
    required this.sunDisk,
    required this.sunSharpness,
  });
}

/// Distance haze.
class FogLook {
  final bool enabled;

  /// Colour of the haze (the sky horizon).
  final LookRgb color;

  /// Share of the ground that is fog at the focus distance (the look-at point), 0 to 1.
  /// The density follows the camera distance from it, so a zoomed-out view is
  /// as clear in the middle as a close one and the far terrain still fades.
  final double focusOpacity;

  /// The most opaque the fog gets (below 1 so the far ground stays readable).
  final double maxOpacity;

  /// Glow of the sun seen through the fog.
  final double sunInScatter;

  const FogLook({
    required this.enabled,
    required this.color,
    required this.focusOpacity,
    required this.maxOpacity,
    required this.sunInScatter,
  });

  /// Exponential fog density (per world unit) that gives [focusOpacity] at
  /// [cameraDistance].
  double densityFor(double cameraDistance) {
    final d = cameraDistance < 1 ? 1.0 : cameraDistance;
    return -math.log(1 - focusOpacity.clamp(0.0, 0.95)) / d;
  }
}

/// Screen-space ambient occlusion.
class AoLook {
  final bool enabled;
  final double radius;
  final double intensity;
  final double power;

  /// Ground-truth AO (better, dearer) instead of the cheap method.
  final bool groundTruth;
  final bool halfResolution;

  const AoLook({
    required this.enabled,
    required this.radius,
    required this.intensity,
    required this.power,
    required this.groundTruth,
    required this.halfResolution,
  });
}

class BloomLook {
  final bool enabled;
  final double threshold;
  final double intensity;
  final double scatter;

  const BloomLook({required this.enabled, required this.threshold, required this.intensity, required this.scatter});
}

class GradingLook {
  final bool enabled;
  final double brightness;
  final double contrast;
  final double saturation;

  /// Positive is warmer.
  final double temperature;
  final double tint;

  const GradingLook({
    required this.enabled,
    required this.brightness,
    required this.contrast,
    required this.saturation,
    required this.temperature,
    required this.tint,
  });
}

class VignetteLook {
  final bool enabled;
  final double intensity;
  final double radius;
  final double smoothness;

  const VignetteLook({required this.enabled, required this.intensity, required this.radius, required this.smoothness});
}

/// A soft tilt-shift feel: the focus follows the camera distance, so the ground
/// around the screen centre is sharp and the far distance softens.
class FocusLook {
  final bool enabled;

  /// Focus distance as a factor of the camera distance to the look-at point.
  final double distanceFactor;

  /// Half of the sharp zone, as a factor of the focus distance.
  final double rangeFactor;
  final double fStop;
  final double blurScale;
  final double maxBackgroundBlur;
  final double maxForegroundBlur;

  const FocusLook({
    required this.enabled,
    required this.distanceFactor,
    required this.rangeFactor,
    required this.fStop,
    required this.blurScale,
    required this.maxBackgroundBlur,
    required this.maxForegroundBlur,
  });

  /// The distance in focus for a camera [cameraDistance] away from its target.
  double focusDistance(double cameraDistance) => (cameraDistance * distanceFactor).clamp(1.0, 4000.0);

  /// Half-width of the sharp zone for that camera distance.
  double focusRange(double cameraDistance) => focusDistance(cameraDistance) * rangeFactor;
}

/// The surface of the sea and lakes (see `WaterMath` for what the numbers do).
class WaterLook {
  /// Colour over the shore, in linear light.
  final LookRgb shallow;

  /// Colour where the water is deep.
  final LookRgb deep;

  /// Water depth (world units below the water level) from which the colour is the deep one.
  final double deepDepth;

  /// Opacity at the shore and in deep water.
  final double shallowAlpha;
  final double deepAlpha;

  /// Height of the waves in world units (the big swell; small ripples come on top in the normals).
  final double waveAmplitude;

  /// Stretches the wavelengths (1 is the default pattern).
  final double waveScale;
  final double waveSpeed;

  /// Over this depth the waves fade out, so water never crosses the ground at the shore.
  final double shoreFadeDepth;

  /// Width of the foam band along the shore, as a water depth.
  final double foamWidth;
  final double foamStrength;

  /// How strongly the sky shows in the surface (0 to 1).
  final double reflectivity;

  /// Strength and tightness of the sun glint.
  final double glint;
  final double glintSharpness;

  const WaterLook({
    required this.shallow,
    required this.deep,
    required this.deepDepth,
    required this.shallowAlpha,
    required this.deepAlpha,
    required this.waveAmplitude,
    required this.waveScale,
    required this.waveSpeed,
    required this.shoreFadeDepth,
    required this.foamWidth,
    required this.foamStrength,
    required this.reflectivity,
    required this.glint,
    required this.glintSharpness,
  });
}

/// Everything that makes up the look, in one object.
class LookPreset {
  final String name;
  final SunLook sun;
  final SkyLook sky;

  /// Strength of the ambient light from the sky.
  final double ambientIntensity;
  final LookToneMapping toneMapping;
  final double exposure;
  final FogLook fog;
  final AoLook ao;
  final BloomLook bloom;
  final GradingLook grading;
  final VignetteLook vignette;
  final FocusLook focus;
  final WaterLook water;

  const LookPreset({
    required this.name,
    required this.sun,
    required this.sky,
    required this.ambientIntensity,
    required this.toneMapping,
    required this.exposure,
    required this.fog,
    required this.ao,
    required this.bloom,
    required this.grading,
    required this.vignette,
    required this.focus,
    required this.water,
  });

  /// A warm, clear day with a low sun: long soft shadows, a deep blue sky that
  /// turns pale and hazy at the horizon, turquoise shallows and a bright glint.
  static const LookPreset day = LookPreset(
    name: 'day',
    sun: SunLook(
      // (turned with the camera by [ViewGeometry.yaw]: the light keeps coming from the same side of the screen)
      direction: LookVec3(-0.78, -0.52, 0.10),
      color: LookRgb(1.0, 0.86, 0.68),
      intensity: 3.6,
      castsShadows: true,
      shadowCascades: 3,
      // 1024 px per cascade: half the resolution of 2048 is not seen under the soft edge (0.05 % of the pixels clearly
      // differ at the default zoom, 0.00 % close up) and takes 204 MB less graphics memory.
      shadowMapResolution: 1024,
      shadowSoftness: 0.9,
      shadowMaxDistance: 110,
      shadowStrength: 0.9,
      shadowDepthBias: 0.02,
      shadowNormalBias: 0.04,
      shadowAmbientStrength: 0.0,
    ),
    sky: SkyLook(
      zenith: LookRgb(0.07, 0.22, 0.62),
      horizon: LookRgb(0.62, 0.74, 0.88),
      ground: LookRgb(0.34, 0.38, 0.40),
      sunDisk: LookRgb(6.0, 4.6, 3.2),
      sunSharpness: 500,
    ),
    ambientIntensity: 1.0,
    toneMapping: LookToneMapping.aces,
    exposure: 1.0,
    fog: FogLook(
      enabled: true,
      color: LookRgb(0.62, 0.74, 0.88),
      focusOpacity: 0.08,
      maxOpacity: 0.92,
      sunInScatter: 0.25,
    ),
    ao: AoLook(enabled: true, radius: 0.9, intensity: 1.1, power: 1.6, groundTruth: false, halfResolution: true),
    bloom: BloomLook(enabled: true, threshold: 1.1, intensity: 0.22, scatter: 0.7),
    grading: GradingLook(
      enabled: true,
      brightness: 1.0,
      contrast: 1.08,
      saturation: 1.06,
      temperature: 0.12,
      tint: 0.0,
    ),
    vignette: VignetteLook(enabled: true, intensity: 0.32, radius: 0.85, smoothness: 0.6),
    focus: FocusLook(
      enabled: true,
      distanceFactor: 1.0,
      rangeFactor: 0.9,
      fStop: 2.0,
      blurScale: 0.9,
      maxBackgroundBlur: 8,
      maxForegroundBlur: 3,
    ),
    water: WaterLook(
      shallow: LookRgb(0.045, 0.23, 0.23),
      deep: LookRgb(0.008, 0.048, 0.125),
      deepDepth: 0.62,
      shallowAlpha: 0.30,
      deepAlpha: 0.93,
      waveAmplitude: 0.05,
      waveScale: 1.0,
      waveSpeed: 1.0,
      shoreFadeDepth: 0.22,
      foamWidth: 0.07,
      foamStrength: 0.55,
      reflectivity: 0.8,
      glint: 1.0,
      glintSharpness: 1.0,
    ),
  );
}

double _length(LookVec3 v) {
  final l = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z);
  return l == 0 ? 1 : l;
}

double _asinDeg(double s) => math.asin(s.clamp(-1.0, 1.0)) * 180 / math.pi;
