import '../models/objects/sight_plan.dart';

/// How far down each wall tile is (pure): 0 full height, 1 a parapet; it goes there over the time of a unit's step.
class WallLowering {
  static const double seconds = 0.35;

  final Map<String, double> _down = {};

  /// Takes the walls in [manned] a step of [dt] seconds down and the others up; [built] are those that can be drawn.
  /// The ids whose height changed.
  List<String> advance(Set<String> manned, Iterable<String> built, double dt) {
    final changed = <String>[];
    for (final id in built) {
      final now = _down[id] ?? 0, target = manned.contains(id) ? 1.0 : 0.0;
      if (now == target) continue;
      final step = dt / seconds;
      final next = now < target ? (now + step).clamp(0.0, 1.0) : (now - step).clamp(0.0, 1.0);
      if (next == now) continue;
      next == 0 ? _down.remove(id) : _down[id] = next;
      changed.add(id);
    }
    return changed;
  }

  /// Whether [id] has arrived: down if it is to be [lowered], else up.
  bool atRest(String id, {required bool lowered}) => (_down[id] ?? 0) == (lowered ? 1 : 0);

  /// The factor on the height of a model of [id] that stands [top] high.
  double scaleOf(String id, double top) {
    final down = _down[id];
    if (down == null || top <= parapetHeight) return 1;
    return 1 + (parapetHeight / top - 1) * down;
  }

  /// The wall of [id] is gone from the scene.
  void forget(String id) => _down.remove(id);

  void clear() => _down.clear();
}
