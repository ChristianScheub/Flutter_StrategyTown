import 'package:game_core/game_core.dart';

import 'prop_placer.dart';

/// The plants that shrink so that units stay in sight: those on a unit's tile and on a narrow strip from it toward the
/// camera (see [PropPlacer.coverScale]). They shrink to young growth and grow back smoothly, in the time a unit takes to
/// step to the next tile. Pure: the layer asks it for the size of each plant.
class PlantClearing {
  /// Seconds a plant takes to shrink or grow back (as long as a unit's step, see `UnitMotion.glideSeconds`).
  static const double seconds = 0.35;

  Set<Position> _units = const {};

  /// The tiles whose plants a unit could cover at all: the size of every other plant is 1 without looking further.
  Set<(int, int)> _near = const {};

  /// The plants on their way between two sizes, by their place: where they started and when.
  final Map<(double, double), ({double from, double start})> _moving = {};

  /// The tiles with a unit the player sees.
  Set<Position> get units => _units;

  bool get moving => _moving.isNotEmpty;

  /// The size (a factor on the plant's own) of the plant at ([x], [z]) at [time].
  double factor(double x, double z, double time) {
    final m = _moving.isEmpty ? null : _moving[(x, z)];
    if (m == null && !_near.contains((x.round(), z.round()))) return 1;
    final to = PropPlacer.coverScale(x, z, _units);
    if (m == null) return to;
    final t = ((time - m.start) / seconds).clamp(0.0, 1.0);
    return m.from + (to - m.from) * t * t * (3 - 2 * t);
  }

  /// Takes over where the units are now. [plantsNear] lists the places of the plants around the tiles that changed; those
  /// that get another size start moving there (with [jump] they are there at once). Returns the places the caller has to
  /// draw anew: those that change, and those whose movement ended here (it may not have been drawn yet).
  List<(double, double)> follow(Set<Position> units, double time,
      {required Iterable<(double, double)> Function(Set<Position> changed) plantsNear, bool jump = false}) {
    final changed = {...units.difference(_units), ..._units.difference(units)};
    if (changed.isEmpty) return const [];
    final before = {for (final at in plantsNear(changed)) at: factor(at.$1, at.$2, time)};
    _units = Set.of(units);
    _near = {
      for (final u in units)
        for (var dx = -1; dx <= 3; dx++)
          for (var dy = -1; dy <= 3; dy++) (u.x + dx, u.y + dy),
    };
    final out = <(double, double)>[];
    for (final MapEntry(key: at, value: was) in before.entries) {
      if (PropPlacer.coverScale(at.$1, at.$2, _units) == was) {
        // Arrived meanwhile (a slow frame): no step will tell it again, so it is told here.
        if (_moving.remove(at) != null) out.add(at);
        continue;
      }
      out.add(at);
      if (jump) {
        _moving.remove(at);
      } else {
        _moving[at] = (from: was, start: time);
      }
    }
    return out;
  }

  /// The places that are moving at [time]; those that have arrived are given once more and then forgotten.
  List<(double, double)> step(double time) {
    if (_moving.isEmpty) return const [];
    final out = _moving.keys.toList();
    _moving.removeWhere((_, m) => time - m.start >= seconds);
    return out;
  }

  void clear() {
    _units = const {};
    _near = const {};
    _moving.clear();
  }
}
