/// What is known about the device, and which quality level follows from it.
library;

import 'quality_profile.dart';

/// Facts about the device; null where the platform does not tell.
class DeviceHints {
  /// The browser (or build) can give a WebGL2 context. Always true outside the web.
  final bool webgl2;

  /// The graphics card can draw into floating point targets, which the engine's colour and shadow maps need.
  final bool floatTargets;

  final int? maxTextureSize;

  /// The name of the graphics card (web only).
  final String? renderer;

  final double? memoryGb;
  final int? cores;

  /// A phone or tablet.
  final bool mobile;

  /// The shorter side of the screen in device pixels.
  final double? screenShortSide;

  const DeviceHints({
    this.webgl2 = true,
    this.floatTargets = true,
    this.maxTextureSize,
    this.renderer,
    this.memoryGb,
    this.cores,
    this.mobile = false,
    this.screenShortSide,
  });

  /// Why the 3D engine cannot draw here at all, or null. Without these it would run and show an empty picture.
  String? get unsupported {
    if (!webgl2) return 'no WebGL2';
    if (!floatTargets) return 'no floating point render targets (EXT_color_buffer_float)';
    if (maxTextureSize != null && maxTextureSize! < 2048) return 'textures only up to $maxTextureSize px';
    return null;
  }

  static final RegExp _software = RegExp(r'swiftshader|llvmpipe|softpipe|software|basic render', caseSensitive: false);
  // Graphics cards of phones about five years old and older, and the cheapest current ones. The model numbers must end
  // where the pattern ends: a Mali-G51 is weak, a Mali-G510 or G710 is not. Of PowerVR only the old series (SGX, Rogue);
  // the current ones are in strong phones.
  static final RegExp _weakGpu = RegExp(
      r'mali-(4\d\d|t\d\d\d|g31|g51|g52)\b|adreno (\(tm\) )?[345]\d\d\b|powervr (sgx|rogue)|\bge8\d\d\d\b|videocore|'
      r'apple a[789]\b|\bgma \d',
      caseSensitive: false);
  static final RegExp _middleGpu = RegExp(
      r'mali-(g57|g68|g71|g72|g76|g310|g510)\b|adreno (\(tm\) )?6[012]\d\b|hd graphics( [2345]\d\d\d)?\)?$|hd graphics [2345]\d\d\d\b',
      caseSensitive: false);

  /// The level to start with.
  QualityTier get suggestedTier {
    final name = renderer ?? '';
    final memory = memoryGb;
    if (_software.hasMatch(name) || _weakGpu.hasMatch(name)) return QualityTier.low;
    if (maxTextureSize != null && maxTextureSize! < 4096) return QualityTier.low;
    if (memory != null && memory < 3) return QualityTier.low;
    if (_middleGpu.hasMatch(name)) return QualityTier.medium;
    // A "4 GB" phone reports about 3.7, the browser says 4.
    if (memory != null && memory < 5) return QualityTier.medium;
    if (cores != null && cores! <= 2) return QualityTier.medium;
    // Apple tells neither memory nor model in a browser: recent iPhones and iPads have a fine screen.
    if (mobile && memory == null && (screenShortSide == null || screenShortSide! < 1170)) return QualityTier.medium;
    return QualityTier.high;
  }

  @override
  String toString() => 'DeviceHints(webgl2: $webgl2, float: $floatTargets, maxTexture: $maxTextureSize, gpu: $renderer, '
      'memory: $memoryGb, cores: $cores, mobile: $mobile, screen: $screenShortSide)';
}
