import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'animation_plan.dart';

/// The animated parts of one shown model. Created once, right after the model
/// is instantiated: it finds the named nodes (and remembers their rest
/// transforms) and then [apply] writes their rotation for a given time. It holds
/// no engine resources of its own, so dropping it is enough on removal.
class AnimationRig {
  final String objectId;
  final String modelId;
  final List<_Part> _parts;
  final Node? _body;
  final vm.Vector3 _restPosition;
  final vm.Quaternion _restRotation;

  AnimationRig._(this.objectId, this.modelId, this._parts, this._body)
    : _restPosition = _body?.position ?? vm.Vector3.zero(),
      _restRotation = _body?.rotation ?? vm.Quaternion.identity();

  /// The rig of [model] (the instance root of [modelId] for the object
  /// [objectId]), or null when the model has nothing to animate.
  static AnimationRig? attach({required String objectId, required String modelId, required Node model}) {
    if (!AnimationPlan.isAnimated(modelId)) return null;
    final parts = <_Part>[];
    for (final name in AnimationPlan.partsFor(modelId)) {
      final node = findNode(model, name);
      if (node != null) parts.add(_Part(node, node.rotation));
    }
    final boat = AnimationPlan.bobs(modelId);
    if (parts.isEmpty && !boat) return null;
    return AnimationRig._(objectId, modelId, parts, boat ? model : null);
  }

  /// Depth-first search for the first node named [name] in the tree under [root].
  static Node? findNode(Node root, String name) {
    if (root.name == name) return root;
    for (final child in root.children) {
      final found = findNode(child, name);
      if (found != null) return found;
    }
    return null;
  }

  /// Writes the pose at [time] (seconds) to the animated nodes.
  void apply(double time) {
    final pose = AnimationPlan.poseFor(modelId, objectId, time);
    if (_parts.isNotEmpty) {
      final spin = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), pose.spin);
      for (final p in _parts) {
        p.node.rotation = p.rest * spin;
      }
    }
    final body = _body;
    if (body != null) {
      body.position = _restPosition + vm.Vector3(0, pose.lift, 0);
      final roll = vm.Quaternion.axisAngle(vm.Vector3(0, 0, 1), pose.roll);
      final pitch = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), pose.pitch);
      body.rotation = _restRotation * roll * pitch;
    }
  }
}

class _Part {
  final Node node;
  final vm.Quaternion rest;
  _Part(this.node, this.rest);
}
