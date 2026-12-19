import 'package:flutter_scene/scene.dart';

import '../scene_layer.dart';
import 'ground_shapes.dart';
import 'overlay_mesh.dart';
import 'overlay_plan.dart';
import 'slice_job.dart';

/// A layer that draws one [OverlayPlan] on the ground. [watch] names the inputs the
/// plan is made from (compared by identity each frame, so a frame without changes
/// is nearly free); when one changed, [planOf] makes the plan and, if it differs
/// from the one shown, the mesh is built in slices over the next frames. The old
/// mesh stays until the new one is ready.
class PlanLayer<P extends OverlayPlan> implements SceneLayer {
  @override
  final String name;

  final double renderOrder;
  final List<Object?> Function(SceneFrame frame) watch;
  final P? Function(SceneFrame frame) planOf;

  /// How long one frame may spend building (microseconds).
  final int budgetMicros;

  PlanLayer({
    required this.name,
    required this.watch,
    required this.planOf,
    this.renderOrder = 1,
    this.budgetMicros = 2500,
  });

  OverlayMesh? _mesh;
  List<Object?>? _seen;
  bool _started = false;
  P? _target;
  SliceJob? _job;
  ShapeBuffer? _buffer;

  @override
  Future<void> attach(Scene scene) async {
    _mesh = OverlayMesh(scene, overlayMaterial(renderOrder: renderOrder));
  }

  static bool _same(List<Object?> a, List<Object?>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  @override
  void update(SceneFrame frame) {
    final mesh = _mesh;
    if (mesh == null) return;
    final w = watch(frame);
    if (!_same(w, _seen)) {
      _seen = w;
      final plan = planOf(frame);
      if (!_started || plan != _target) {
        _started = true;
        _target = plan;
        if (plan == null) {
          _job = null;
          _buffer = null;
          mesh.clear();
        } else {
          final buffer = _buffer = ShapeBuffer();
          _job = SliceJob(plan.build(buffer, groundHeightFn(frame.input.map.map)));
        }
      }
    }
    final job = _job;
    if (job != null && job.step(budgetMicros)) {
      mesh.show(_buffer!);
      _job = null;
      _buffer = null;
    }
  }

  @override
  void dispose() {
    _mesh?.clear();
    _mesh = null;
    _job = null;
    _buffer = null;
    _target = null;
    _seen = null;
  }
}
