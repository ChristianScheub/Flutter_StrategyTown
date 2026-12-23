import 'package:flutter_scene/scene.dart';

import '../quality/map_quality.dart';

/// The device cannot draw the realistic map at all.
class SceneUnsupported implements Exception {
  final String reason;
  const SceneUnsupported(this.reason);

  @override
  String toString() => 'The 3D map cannot be drawn here: $reason';
}

/// The map killed the page or app even at the lightest quality level.
class SceneCrashed implements Exception {
  const SceneCrashed();

  @override
  String toString() => 'The 3D map did not survive on this device';
}

/// Whether the 3D engine can run here. The engine loads its shaders once; that
/// can fail (no Flutter GPU, a browser without WebGL2), and then the realistic
/// map is not offered and the classic one is shown. So it is when the graphics
/// card lacks what the engine draws into: it would start and show nothing.
class SceneSupport {
  SceneSupport._();

  /// How the engine is started. Tests replace it.
  static Future<void> Function() starter = Scene.initializeStaticResources;

  static Future<void>? _started;

  /// Starts the engine once; the result (also a failure) is kept.
  static Future<void> ensure() => _started ??= _start();

  /// [ensure] for showing the map: fails once when the last tries killed the app even at the lightest level.
  static Future<void> forMap() async {
    await ensure();
    final quality = MapQualityControl.instance;
    if (quality.crashedAtLightest) {
      quality.crashedAtLightest = false;
      throw const SceneCrashed();
    }
  }

  static Future<void> _start() async {
    final quality = MapQualityControl.instance;
    await quality.ensureLoaded();
    final reason = quality.hints.unsupported;
    if (reason != null) throw SceneUnsupported(reason);
    await starter();
  }

  /// Forgets the result (tests).
  static void reset() => _started = null;
}
