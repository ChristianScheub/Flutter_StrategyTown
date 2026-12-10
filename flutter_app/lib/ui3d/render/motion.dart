import 'dart:math' as math;
import 'dart:ui';

import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import 'scene.dart';
import 'terrain_field.dart';

/// Short animations of the things on the map, worked out from what changed
/// between two looks at the game: a unit that moved glides (with a small
/// hop) from its old tile to its new one, and a unit or building that
/// appeared grows out of the ground.
///
/// Only looks: the game state already has the new place, so taps and rules
/// are not affected. Times are seconds of one clock the caller owns.
class SceneMotion {
  /// Moves of more tiles than this jump (a loaded game, a teleport).
  static const int maxTiles = 4;
  static const double appearTime = 0.38;

  static double moveTime(int tiles) => math.min(0.55, 0.2 + 0.1 * tiles);

  final Map<String, Position> _last = {};
  final Map<String, _Move> _moves = {};
  final Map<String, double> _born = {};
  bool _first = true;

  /// Takes the current units and buildings at [now].
  void update({required Iterable<Unit> units, required Iterable<Building> buildings, required double now}) {
    final seen = <String>{};
    for (final u in units) {
      seen.add(u.id);
      final prev = _last[u.id];
      if (prev == null) {
        if (!_first) _born[u.id] = now;
      } else if (prev != u.position) {
        final tiles = math.max((prev.x - u.position.x).abs(), (prev.y - u.position.y).abs());
        if (tiles <= maxTiles) {
          // Keep gliding from where it is drawn now if it was still moving.
          _moves[u.id] = _Move(prev, u.position, now, moveTime(tiles));
        } else {
          _moves.remove(u.id);
        }
      }
      _last[u.id] = u.position;
    }
    for (final b in buildings) {
      seen.add(b.id);
      if (!_last.containsKey(b.id) && !_first) _born[b.id] = now;
      _last[b.id] = b.position;
    }
    _last.removeWhere((id, _) => !seen.contains(id));
    _moves.removeWhere((id, m) => !seen.contains(id) || now >= m.end);
    _born.removeWhere((id, t) => !seen.contains(id) || now >= t + appearTime);
    _first = false;
  }

  /// Something is still animating at [now].
  bool busy(double now) =>
      _moves.values.any((m) => now < m.end) || _born.values.any((t) => now < t + appearTime);

  /// [o] where it is drawn at [now]: on its way if it is moving.
  SceneObject place(SceneObject o, double now, TerrainField field) {
    final m = _moves[o.id];
    if (m == null || o.kind != SceneKind.unit || now >= m.end) return o;
    final t = ((now - m.start) / m.duration).clamp(0.0, 1.0);
    final e = t * t * (3 - 2 * t);
    Offset at(Position p) => IsoProjection.toBase(p.x + 0.5, p.y + 0.5, field.standHeight(p.x, p.y));
    final back = (at(m.from) - at(m.to)) * (1 - e);
    final hop = (o.unit?.isNaval ?? false) || o.isAir ? 0.0 : math.sin(t * math.pi) * 5;
    return o.moved(back, lift: hop);
  }

  /// How far [id] has grown out of the ground at [now] (1: fully there).
  double grow(String id, double now) {
    final born = _born[id];
    if (born == null) return 1;
    final t = ((now - born) / appearTime).clamp(0.0, 1.0);
    // Ease out with a slight overshoot.
    const c = 1.7;
    final u = t - 1;
    return 1 + (c + 1) * u * u * u + c * u * u;
  }
}

class _Move {
  final Position from;
  final Position to;
  final double start;
  final double duration;

  _Move(this.from, this.to, this.start, this.duration);

  double get end => start + duration;
}
