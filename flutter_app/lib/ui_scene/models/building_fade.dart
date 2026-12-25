import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'instance_batches.dart';
import 'owner_tint.dart';

/// A building on its way to see-through and back: every part gets its own copy of its material, whose opacity can
/// change without touching other buildings; [restore] puts the shared materials back.
class BuildingFade {
  /// Seconds from opaque to see-through (as long as a unit's step).
  static const double seconds = 0.35;

  /// The opacity of each surface when the building is see-through.
  final double seeThrough;

  /// The share of its own opacity the building has now.
  double opacity = 1;

  // Each part with its shared material, its own copy and that material's colour (linear, as the engine holds it).
  final List<(MeshPrimitive, Material, PhysicallyBasedMaterial, vm.Vector4)> _parts = [];

  BuildingFade(Node model, this.seeThrough) {
    for (final node in model.meshNodes) {
      for (final p in node.mesh?.primitives ?? const <MeshPrimitive>[]) {
        final m = p.material;
        if (m is! PhysicallyBasedMaterial) continue;
        final color = m.baseColorFactor.clone();
        // (`setBaseColor` would convert the linear colour a second time and darken it)
        final copy = OwnerTint.copy(m, const Rgba(1, 1, 1))
          ..baseColorFactor = color.clone()
          ..alphaMode = AlphaMode.blend
          ..doubleSided = false;
        p.material = copy;
        _parts.add((p, m, copy, color));
      }
    }
  }

  /// One step of [dt] seconds toward [target]; true while it is not there yet.
  bool advance(double target, double dt) {
    final step = dt / seconds * (1 - seeThrough);
    opacity = opacity < target ? (opacity + step).clamp(0.0, target) : (opacity - step).clamp(target, 1.0);
    for (final (_, _, copy, color) in _parts) {
      copy.baseColorFactor = vm.Vector4(color.x, color.y, color.z, color.w * opacity);
    }
    return opacity != target;
  }

  void restore() {
    for (final (p, original, _, _) in _parts) {
      p.material = original;
    }
  }
}

/// The see-through state of the models of one layer. A still model that turns see-through leaves the shared instanced
/// meshes ([batches], [batched]) and hangs under its own node; opaque again, it goes back.
class FadeSet {
  /// The opacity of each surface when see-through.
  final double seeThrough;
  final InstanceBatches batches;
  final Map<String, List<BatchedPart>> batched;

  /// The loaded model of an id, the node in the scene it belongs under, and whether it is always drawn as its own node
  /// (moving parts).
  final Node? Function(String id) modelOf, nodeOf;
  final bool Function(String id) alwaysOwnNode;

  FadeSet(
      {required this.seeThrough,
      required this.batches,
      required this.batched,
      required this.modelOf,
      required this.nodeOf,
      this.alwaysOwnNode = _never});

  static bool _never(String id) => false;

  final Map<String, BuildingFade> _fades = {};

  /// Takes the models in [hiding] a step of [dt] seconds toward see-through and the others back; true while one is on
  /// its way. A model not loaded yet starts when it is.
  bool advance(Scene scene, Set<String> hiding, double dt) {
    for (final id in hiding) {
      if (!_fades.containsKey(id)) _start(scene, id);
    }
    var moving = false;
    for (final MapEntry(key: id, value: fade) in _fades.entries.toList()) {
      final target = hiding.contains(id) ? fade.seeThrough : 1.0;
      if (fade.opacity != target && fade.advance(target, dt)) {
        moving = true;
      } else if (target == 1) {
        _end(scene, id);
        moving = true; // one more frame shows the model back in the shared meshes
      }
    }
    return moving;
  }

  void _start(Scene scene, String id) {
    final model = modelOf(id), node = nodeOf(id);
    if (model == null || node == null) return;
    final parts = batched.remove(id);
    if (parts != null) {
      batches.remove(scene, parts);
      node.add(model);
    }
    _fades[id] = BuildingFade(model, seeThrough);
  }

  void _end(Scene scene, String id) {
    _fades.remove(id)?.restore();
    final model = modelOf(id), node = nodeOf(id);
    if (model == null || node == null || alwaysOwnNode(id) || batched.containsKey(id)) return;
    node.remove(model);
    batched[id] = batches.add(scene, id, model, node.position);
  }

  /// The model of [id] is gone from the scene.
  void forget(String id) => _fades.remove(id);

  void clear() => _fades.clear();
}
