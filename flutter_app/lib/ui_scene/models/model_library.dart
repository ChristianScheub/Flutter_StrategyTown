import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'model_manifest.dart';

const double _degreesToRadians = 0.017453292519943295;

/// Gives a fresh scene node for a model id.
abstract interface class ModelLibrary {
  /// A new node for [modelId], placed with the manifest's scale, yaw and ground
  /// offset. Returns null for an unknown id or a model that cannot be loaded; the
  /// caller then falls back to its own look. Never throws for a missing file.
  Future<Node?> instantiate(String modelId);
}

/// Loads the glb files of a [ModelManifest] with the scene engine.
///
/// Each file is loaded once and cached; every [instantiate] call returns a
/// `clone()` of the cached template, wrapped in a parent node that carries the
/// scale, yaw and ground offset from the manifest.
class SceneModelLibrary implements ModelLibrary {
  SceneModelLibrary(this.manifest, {Future<Node> Function(String path)? loader})
      : _loader = loader ?? loadScene;

  /// Manifest that says which file, scale and placement each id uses.
  final ModelManifest manifest;

  final Future<Node> Function(String path) _loader;

  // Loaded templates by model id. A failed load is cached as null, so a broken
  // file is not retried on every call.
  final Map<String, Future<Node?>> _templates = {};

  /// Load errors by model id, for diagnostics (empty when all loads worked).
  final Map<String, Object> loadErrors = {};

  @override
  Future<Node?> instantiate(String modelId) async {
    final entry = manifest.byId(modelId);
    if (entry == null) return null;
    final template = await (_templates[modelId] ??= _load(modelId, entry.file));
    if (template == null) return null;

    // Scale first, then yaw, then lift to the ground offset.
    final placement = vm.Matrix4.identity()
      ..translateByDouble(0, entry.groundOffset, 0, 1)
      ..rotateY(entry.yawDegrees * _degreesToRadians)
      ..scaleByDouble(entry.scale, entry.scale, entry.scale, 1);
    final wrapper = Node(name: modelId, localTransform: placement);
    wrapper.add(template.clone());
    return wrapper;
  }

  Future<Node?> _load(String modelId, String file) async {
    try {
      return await _loader('assets/models/$file');
    } on Object catch (error) {
      loadErrors[modelId] = error;
      return null;
    }
  }
}

/// Test double: no engine, no assets. Known ids return an empty node; every
/// request is recorded in [requested].
class FakeModelLibrary implements ModelLibrary {
  FakeModelLibrary({Iterable<String> known = const []}) : _known = {...known};

  final Set<String> _known;

  /// Ids asked for, in call order (also the unknown ones).
  final List<String> requested = [];

  /// Makes [modelId] known: later calls return a node for it.
  void add(String modelId) => _known.add(modelId);

  @override
  Future<Node?> instantiate(String modelId) async {
    requested.add(modelId);
    if (!_known.contains(modelId)) return null;
    return Node(name: modelId);
  }
}
