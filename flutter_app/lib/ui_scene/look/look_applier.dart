import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../quality/quality_profile.dart';
import '../realistic/scene_debug.dart';
import 'look_preset.dart';

/// Applies a [LookPreset] to a [Scene]: sun with shadows, sky, fog, tone mapping,
/// ambient occlusion, bloom, grading, vignette and the focus blur. A different
/// preset is swapped by calling [apply] again with another applier.
///
/// The water is not part of the scene settings; the water layer reads
/// [LookPreset.water] itself.
class LookApplier {
  final LookPreset preset;

  /// Which parts of the preset the device draws, and how finely its shadows are (see [QualityProfile]).
  QualityProfile quality;

  GradientSkySource? _sky;

  LookApplier(this.preset, {this.quality = QualityProfile.high});

  /// Sets everything on [scene]. Call once, after the engine runs.
  void apply(Scene scene) {
    final s = preset.sun;
    final k = preset.sky;
    final f = preset.fog;
    final ao = preset.ao;
    final bl = preset.bloom;
    final gr = preset.grading;
    final vg = preset.vignette;
    final fo = preset.focus;

    // The settings go first: assigning them also resets what they carry (sky,
    // environment), which is set again below.
    scene.environmentSettings = EnvironmentSettings(
      toneMapping: _toneMapping(preset.toneMapping),
      exposure: preset.exposure,
      environmentIntensity: preset.ambientIntensity,
      fogEnabled: f.enabled && !SceneDebug.off('nofog'),
      fogMode: FogMode.exponential,
      fogColor: _v(f.color),
      fogDensity: f.densityFor(30),
      fogMaxOpacity: f.maxOpacity,
      fogSunInScatter: f.sunInScatter,
      ambientOcclusionEnabled: ao.enabled && quality.ambientOcclusion && !SceneDebug.off('noao'),
      ambientOcclusionMethod: ao.groundTruth ? AmbientOcclusionMethod.groundTruth : AmbientOcclusionMethod.obscurance,
      ambientOcclusionRadius: ao.radius,
      ambientOcclusionIntensity: ao.intensity,
      ambientOcclusionPower: ao.power,
      ambientOcclusionHalfResolution: ao.halfResolution,
      bloomEnabled: bl.enabled && quality.bloom && !SceneDebug.off('nobloom'),
      bloomThreshold: bl.threshold,
      bloomIntensity: bl.intensity,
      bloomScatter: bl.scatter,
      colorGradingEnabled: gr.enabled && !SceneDebug.off('nograde'),
      brightness: gr.brightness,
      contrast: gr.contrast,
      saturation: gr.saturation,
      temperature: gr.temperature,
      tint: gr.tint,
      vignetteEnabled: vg.enabled && quality.vignette && !SceneDebug.off('novig'),
      vignetteIntensity: vg.intensity,
      vignetteRadius: vg.radius,
      vignetteSmoothness: vg.smoothness,
      depthOfFieldEnabled: fo.enabled && quality.depthOfField && !SceneDebug.off('nofocus'),
      depthOfFieldFStop: fo.fStop,
      depthOfFieldBlurScale: fo.blurScale,
      depthOfFieldMaxBackgroundBlur: fo.maxBackgroundBlur,
      depthOfFieldMaxForegroundBlur: fo.maxForegroundBlur,
      depthOfFieldQuality: DepthOfFieldQuality.low,
    );

    final aoSettings = scene.ambientOcclusion;
    if (SceneDebug.aoSamples != null) aoSettings.sampleCount = SceneDebug.aoSamples!;
    if (SceneDebug.aoHalf != null) aoSettings.halfResolution = SceneDebug.aoHalf!;
    if (SceneDebug.aoDetail != null) aoSettings.detail = SceneDebug.aoDetail!;
    if (SceneDebug.aoDirect != null) aoSettings.directLightAffect = SceneDebug.aoDirect!;
    if (SceneDebug.aoMethod == 'groundtruth') aoSettings.method = AmbientOcclusionMethod.groundTruth;

    // Below the high level the engine's own automatic choices go down too (the high one is the platform's default).
    scene.renderQuality.tier = switch (quality.tier) {
      QualityTier.high => null,
      QualityTier.medium => RenderQualityTier.medium,
      QualityTier.low => RenderQualityTier.low,
    };
    // FXAA instead of MSAA: four samples per pixel of a floating point picture are the largest render target on a phone.
    scene.antiAliasingMode = quality.fxaaOnly ? AntiAliasingMode.fxaa : AntiAliasingMode.auto;

    final toSun = s.toSun;
    final sky = GradientSkySource(
      zenithColor: _v(k.zenith),
      horizonColor: _v(k.horizon),
      groundColor: _v(k.ground),
      sunDirection: vm.Vector3(toSun.x, toSun.y, toSun.z),
      sunColor: _v(k.sunDisk),
      sunSharpness: k.sunSharpness,
    );
    _sky = sky;
    scene.skybox = Skybox(sky);
    scene.skyEnvironment = SkyEnvironment(sky);

    scene.directionalLight = DirectionalLight(
      direction: vm.Vector3(s.direction.x, s.direction.y, s.direction.z),
      color: _v(s.color),
      intensity: s.intensity,
      castsShadow: s.castsShadows && !SceneDebug.off('noshadow'),
      shadowStrength: s.shadowStrength,
      shadowCascadeCount: SceneDebug.cascades ?? math.min(s.shadowCascades, quality.shadowCascades),
      shadowMapResolution: SceneDebug.shadowRes ?? math.min(s.shadowMapResolution, quality.shadowResolution),
      shadowSoftness: s.shadowSoftness,
      shadowMaxDistance: math.min(s.shadowMaxDistance, quality.shadowDistance),
      shadowDepthBias: s.shadowDepthBias,
      shadowNormalBias: s.shadowNormalBias,
      shadowAmbientStrength: s.shadowAmbientStrength,
    );
    scene.directionalLight!.shadowFilter = shadowFilter;
    final filter = SceneDebug.shadowFilter;
    if (filter != null) {
      for (final f in DirectionalShadowFilter.values) {
        if (f.name == filter) scene.directionalLight!.shadowFilter = f;
      }
    }
  }

  /// How the sun's shadow edge is filtered. The engine's default (a rotated Poisson disk, 16 taps
  /// and a per-pixel rotation) costs about 15 ms of a 80 ms frame on a laptop GPU at 2560x1326; the
  /// 4-tap bilinear grid gives the same soft edge (a little smoother, without the dither).
  static const DirectionalShadowFilter shadowFilter = DirectionalShadowFilter.bilinearPcf;

  /// Moves the sharp zone of the focus blur and the fog density to the camera's
  /// distance from its target; call every frame.
  void updateFocus(Scene scene, double cameraDistance) {
    final sun = scene.directionalLight;
    if (sun != null && preset.sun.castsShadows) {
      sun.shadowMaxDistance = shadowDistance(cameraDistance, math.min(preset.sun.shadowMaxDistance, quality.shadowDistance));
      if (SceneDebug.cascades == null) {
        _cascades = cascadeCount(cameraDistance, math.min(preset.sun.shadowCascades, quality.shadowCascades), was: _cascades);
        sun.shadowCascadeCount = _cascades;
      }
    }
    if (preset.fog.enabled) scene.fog.density = preset.fog.densityFor(cameraDistance);
    final dof = scene.depthOfField;
    if (!preset.focus.enabled || !quality.depthOfField) return;
    dof.focusDistance = preset.focus.focusDistance(cameraDistance);
    dof.focusRange = preset.focus.focusRange(cameraDistance);
  }

  /// How far from the camera the sun's shadows reach: the view reaches about
  /// 3.4 camera distances, so a closer camera needs less. The cascades then cover
  /// a shorter stretch with the same maps (sharper shadows near the camera) and
  /// fewer plants are drawn into them. [cap] is the preset's distance, used when
  /// the camera is far out (as before).
  static double shadowDistance(double cameraDistance, double cap) =>
      (cameraDistance * 3.4).clamp(math.min(48.0, cap), cap).toDouble();

  int _cascades = 0;

  /// How many shadow cascades the sun needs at [cameraDistance]: the preset's
  /// number close up (sharp shadows near the camera), fewer when zoomed out,
  /// where the whole view is far away and one map is as sharp as the eye can see.
  /// [was] (0 = none yet) gives a margin so the count does not flip at a border.
  static int cascadeCount(double cameraDistance, int preset, {int was = 0}) {
    int want(double d) => d <= 24 ? preset : (d <= 44 ? math.min(2, preset) : 1);
    final wanted = want(cameraDistance);
    if (was == 0 || wanted == was) return wanted;
    // Change only once clearly past the border (10 %).
    final shifted = wanted > was ? cameraDistance * 1.1 : cameraDistance / 1.1;
    return want(shifted) == wanted ? wanted : was;
  }

  /// The sky source in use (null before [apply]).
  GradientSkySource? get sky => _sky;

  static ToneMappingMode _toneMapping(LookToneMapping m) => switch (m) {
        LookToneMapping.pbrNeutral => ToneMappingMode.pbrNeutral,
        LookToneMapping.aces => ToneMappingMode.aces,
        LookToneMapping.agx => ToneMappingMode.agx,
      };

  static vm.Vector3 _v(LookRgb c) => vm.Vector3(c.r, c.g, c.b);
}
