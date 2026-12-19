import 'package:flutter_scene/scene.dart';

/// Whether the 3D engine can run here. The engine loads its shaders once; that
/// can fail (no Flutter GPU, a browser without WebGL2), and then the realistic
/// map is not offered and the classic one is shown.
class SceneSupport {
  SceneSupport._();

  /// How the engine is started. Tests replace it.
  static Future<void> Function() starter = Scene.initializeStaticResources;

  static Future<void>? _started;

  /// Starts the engine once; the result (also a failure) is kept.
  static Future<void> ensure() => _started ??= starter();

  /// Forgets the result (tests).
  static void reset() => _started = null;
}
