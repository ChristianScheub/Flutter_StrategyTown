/// What the realistic map draws at each quality level, as plain data.
///
/// [QualityProfile.high] is the look of the map as designed; the two lower levels exist so that weak devices can show it at
/// all. What each one costs and saves is in `docs/realistic-map/PERFORMANCE.md` (quality levels).
library;

import 'dart:math' as math;

/// The quality levels, best first.
enum QualityTier {
  high,
  medium,
  low;

  /// The next lighter level (the lightest one stays).
  QualityTier get lower => values[math.min(index + 1, values.length - 1)];

  /// The lighter of this level and [other].
  QualityTier lighter(QualityTier other) => index >= other.index ? this : other;

  static QualityTier? byName(String? name) => values.where((t) => t.name == name).firstOrNull;
}

/// The numbers of one quality level.
class QualityProfile {
  final QualityTier tier;

  /// The most device pixels per logical pixel the scene renders with, and the most pixels of a whole frame (0: no limit).
  /// A large window gets a lower ratio, but never below [minPixelRatio].
  final double maxPixelRatio;
  final int pixelBudget;
  final double minPixelRatio;

  /// Share of that ratio while the camera moves (1: no second set of render targets, which saves their memory).
  final double moveScale;

  /// Screen effects. FXAA instead of the platform's anti-aliasing (MSAA on phones) with [fxaaOnly].
  final bool fxaaOnly;
  final bool ambientOcclusion;
  final bool depthOfField;
  final bool bloom;
  final bool vignette;

  /// The sun: at most this many shadow cascades of this size, reaching this far. With [plantShadows] off trees and bushes
  /// throw none, with [unitShadows] off units throw none.
  final int shadowCascades;
  final int shadowResolution;
  final double shadowDistance;
  final bool plantShadows;
  final bool unitShadows;

  /// Ground textures: the sharp ones near the camera (within [fineRadius] tiles), the coarse ones further out, and the
  /// memory kept for sharp ones that are not shown.
  final int groundTexture;
  final int groundCoarse;
  final double fineRadius;
  final int groundCacheBytes;

  /// Plants: the distance from which trees use their far models (0: everywhere), and the share of the small plants and of
  /// the bushes that is kept.
  final double farPlantDistance;
  final double smallPlants;
  final double bushes;

  /// Frames per second of a still map, and of one where nothing moves by itself.
  final double idleFps;
  final double staticFps;

  /// Whether all building models are loaded while the menus are shown (else each when the map first needs it).
  final bool preloadModels;

  const QualityProfile({
    required this.tier,
    required this.maxPixelRatio,
    required this.pixelBudget,
    required this.minPixelRatio,
    required this.moveScale,
    required this.fxaaOnly,
    required this.ambientOcclusion,
    required this.depthOfField,
    required this.bloom,
    required this.vignette,
    required this.shadowCascades,
    required this.shadowResolution,
    required this.shadowDistance,
    required this.plantShadows,
    required this.unitShadows,
    required this.groundTexture,
    required this.groundCoarse,
    required this.fineRadius,
    required this.groundCacheBytes,
    required this.farPlantDistance,
    required this.smallPlants,
    required this.bushes,
    required this.idleFps,
    required this.staticFps,
    required this.preloadModels,
  });

  /// The designed look; strong devices keep it unchanged.
  static const QualityProfile high = QualityProfile(
    tier: QualityTier.high,
    maxPixelRatio: 2.25,
    pixelBudget: 0,
    minPixelRatio: 1,
    moveScale: 0.75,
    fxaaOnly: false,
    ambientOcclusion: true,
    depthOfField: true,
    bloom: true,
    vignette: true,
    shadowCascades: 3,
    shadowResolution: 1024,
    shadowDistance: 110,
    plantShadows: true,
    unitShadows: true,
    groundTexture: 1024,
    groundCoarse: 256,
    fineRadius: 20,
    groundCacheBytes: 48 * 1024 * 1024,
    farPlantDistance: 40,
    smallPlants: 1,
    bushes: 1,
    idleFps: 10,
    staticFps: 3,
    preloadModels: true,
  );

  static const QualityProfile medium = QualityProfile(
    tier: QualityTier.medium,
    maxPixelRatio: 1.5,
    pixelBudget: 2200000,
    minPixelRatio: 1,
    moveScale: 1,
    fxaaOnly: true,
    ambientOcclusion: false,
    depthOfField: false,
    bloom: true,
    vignette: true,
    shadowCascades: 2,
    shadowResolution: 1024,
    shadowDistance: 80,
    plantShadows: true,
    unitShadows: true,
    groundTexture: 512,
    groundCoarse: 256,
    fineRadius: 20,
    groundCacheBytes: 12 * 1024 * 1024,
    farPlantDistance: 28,
    smallPlants: 0.6,
    bushes: 0.75,
    idleFps: 10,
    staticFps: 3,
    preloadModels: true,
  );

  static const QualityProfile low = QualityProfile(
    tier: QualityTier.low,
    maxPixelRatio: 1,
    pixelBudget: 900000,
    minPixelRatio: 0.75,
    moveScale: 1,
    fxaaOnly: true,
    ambientOcclusion: false,
    depthOfField: false,
    bloom: false,
    vignette: false,
    shadowCascades: 1,
    shadowResolution: 1024,
    shadowDistance: 48,
    plantShadows: false,
    unitShadows: false,
    groundTexture: 512,
    groundCoarse: 128,
    fineRadius: 16,
    groundCacheBytes: 0,
    farPlantDistance: 0,
    smallPlants: 0.3,
    bushes: 0.55,
    idleFps: 6,
    staticFps: 2,
    preloadModels: false,
  );

  static QualityProfile of(QualityTier tier) => switch (tier) {
        QualityTier.high => high,
        QualityTier.medium => medium,
        QualityTier.low => low,
      };

  /// The pixel ratio for a view of [width] x [height] logical pixels on a screen with [deviceRatio]. [cap] replaces
  /// [maxPixelRatio] (the measuring switch `?pixelratio`; 0 or less: no limit).
  double pixelRatio(double deviceRatio, double width, double height, {double? cap}) {
    final most = cap ?? maxPixelRatio;
    var ratio = most > 0 && deviceRatio > most ? most : deviceRatio;
    final area = width * height;
    if (pixelBudget > 0 && area > 0 && area * ratio * ratio > pixelBudget) {
      ratio = math.max(math.min(ratio, minPixelRatio), math.sqrt(pixelBudget / area));
    }
    return ratio;
  }
}
