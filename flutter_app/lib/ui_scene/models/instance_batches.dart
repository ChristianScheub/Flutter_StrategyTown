import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../realistic/scene_debug.dart';

/// Draws still models through shared instanced meshes: every part with the same
/// geometry and material (all farms of one owner, all wall pieces of one kind)
/// is one draw call, however many objects use it. The engine culls single
/// instances. Models with moving parts are not put in here.
class InstanceBatches {
  final Map<(Geometry, Material), _Batch> _batches = {};

  /// Number of shared meshes (draw calls per pass).
  int get drawCalls => _batches.length;

  /// Adds the parts of [model] (the root of its tree, not in a scene), placed at
  /// [position], and returns what [move] and [remove] need. [unit] marks batches whose
  /// shadows [setUnitShadows] switches.
  List<BatchedPart> add(Scene scene, String id, Node model, vm.Vector3 position, {bool unit = false, bool unitShadows = true}) {
    final placed = <BatchedPart>[];
    var n = 0;
    for (final node in model.meshNodes) {
      final mesh = node.mesh;
      if (mesh == null) continue;
      final offset = _offsetFromRoot(node);
      for (final primitive in mesh.primitives) {
        final batch = _batches.putIfAbsent((primitive.geometry, primitive.material), () {
          final instanced = InstancedMesh(geometry: primitive.geometry, material: primitive.material, cullInstances: true);
          final batchNode = Node(name: 'batch')..addComponent(InstancedMeshComponent(instanced));
          batchNode.shadowCastingMode = unit && !unitShadows ? ShadowCastingMode.off : ShadowCastingMode.on;
          // Buildings and wall pieces change rarely; units walk every round, and any change of a static
          // caster makes the engine draw its tiles again, so units stay dynamic.
          batchNode.shadowStatic = !unit && SceneDebug.staticShadows;
          scene.add(batchNode);
          return _Batch(instanced, batchNode, unit);
        });
        final slot = '$id#${n++}';
        batch.index[slot] = batch.mesh.addInstance(vm.Matrix4.translation(position) * offset);
        placed.add(BatchedPart._(batch, slot, offset, (primitive.geometry, primitive.material)));
      }
    }
    return placed;
  }

  /// Moves the object's parts to [position].
  void move(List<BatchedPart> parts, vm.Vector3 position) {
    final base = vm.Matrix4.translation(position);
    for (final p in parts) {
      final i = p._batch.index[p.slot];
      if (i != null) p._batch.mesh.setInstanceTransform(i, base * p.offset);
    }
  }

  /// Removes the parts of one object; a mesh without instances leaves the scene.
  void remove(Scene scene, List<BatchedPart>? parts) {
    if (parts == null) return;
    for (final p in parts) {
      final batch = p._batch;
      final i = batch.index.remove(p.slot);
      if (i == null) continue;
      batch.mesh.removeInstanceAt(i);
      for (final e in batch.index.entries.toList()) {
        if (e.value > i) batch.index[e.key] = e.value - 1;
      }
      if (batch.index.isEmpty) {
        scene.remove(batch.node);
        _batches.remove(p.key);
      }
    }
  }

  /// Switches the shadows of the batches added with `unit: true`.
  void setUnitShadows(bool on) {
    for (final b in _batches.values) {
      if (b.unit) b.node.shadowCastingMode = on ? ShadowCastingMode.on : ShadowCastingMode.off;
    }
  }

  /// Takes every mesh out of the scene.
  void clear(Scene? scene) {
    if (scene != null) {
      for (final b in _batches.values) {
        scene.remove(b.node);
      }
    }
    _batches.clear();
  }

  /// The transform of [node] inside its tree (all parents up to the root).
  static vm.Matrix4 _offsetFromRoot(Node node) {
    var m = vm.Matrix4.identity();
    Node? cur = node;
    while (cur != null) {
      m = cur.localTransform * m;
      cur = cur.parent;
    }
    return m;
  }
}

class _Batch {
  final InstancedMesh mesh;
  final Node node;
  final bool unit;
  final Map<String, int> index = {};

  _Batch(this.mesh, this.node, this.unit);
}

/// A part of one object inside a shared mesh.
class BatchedPart {
  final _Batch _batch;
  final String slot;
  final vm.Matrix4 offset;
  final (Geometry, Material) key;

  BatchedPart._(this._batch, this.slot, this.offset, this.key);
}
