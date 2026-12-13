// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../services/auto_harvest/auto_harvest_runner.dart';

/// Where an own, exploring unit is heading: a flag at the target and a
/// dashed line from the unit to it.
class ExploreMark {
  final String unitId;
  final Position from;
  final Position target;
  const ExploreMark(this.unitId, this.from, this.target);

  @override
  bool operator ==(Object other) =>
      other is ExploreMark && other.unitId == unitId && other.from == from && other.target == target;

  @override
  int get hashCode => Object.hash(unitId, from, target);

  /// The marks for the units of the current player that explore now. A goal
  /// the runner still remembers for a unit whose order has ended is left out.
  static List<ExploreMark> of(GameState state, AutoHarvestRunner runner) {
    final marks = <ExploreMark>[];
    for (final e in runner.exploreTargets.entries) {
      if (runner.orderOf(e.key)?.isExplore != true) continue;
      final unit = GameState.unitById(state.units, e.key);
      if (unit == null || unit.ownerID != state.currentPlayerId || state.isEmbarked(unit.id)) continue;
      if (unit.position == e.value) continue;
      marks.add(ExploreMark(unit.id, unit.position, e.value));
    }
    return marks;
  }
}

/// The exploring units' goals on the 2D map, in the style of the travel
/// route: a dashed line and a small flag. Takes no taps.
class ExploreMarkLayer {
  ExploreMarkLayer._();

  static const Color color = Color(0xFF4DD0E1);

  static List<Widget> build(List<ExploreMark> marks, Position view, Offset center, double size, Size screen) {
    Offset at(Position p) => Offset(center.dx + (p.x - view.x) * size, center.dy + (p.y - view.y) * size);
    final area = (Offset.zero & screen).inflate(size);
    return [
      for (final m in marks)
        if (area.contains(at(m.from)) || area.contains(at(m.target))) ...[
          Positioned.fill(
            key: ValueKey('explore-line-${m.unitId}'),
            child: IgnorePointer(child: CustomPaint(painter: _LinePainter(at(m.from), at(m.target), size))),
          ),
          Positioned(
            key: ValueKey('explore-flag-${m.unitId}'),
            left: at(m.target).dx - size / 2,
            top: at(m.target).dy - size / 2,
            width: size,
            height: size,
            child: IgnorePointer(
              child: Tooltip(
                message: 'Exploring towards here',
                child: Center(child: Icon(Icons.flag_rounded, color: color, size: (size * 0.55).clamp(12.0, 36.0))),
              ),
            ),
          ),
        ],
    ];
  }
}

class _LinePainter extends CustomPainter {
  final Offset a, b;
  final double tile;
  _LinePainter(this.a, this.b, this.tile);

  @override
  void paint(Canvas canvas, Size size) {
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..strokeWidth = (tile * 0.12).clamp(2.0, 6.0)
      ..strokeCap = StrokeCap.round;
    final line = Paint()
      ..color = ExploreMarkLayer.color
      ..strokeWidth = (tile * 0.06).clamp(1.5, 3.5)
      ..strokeCap = StrokeCap.round;
    // Only the part of the line on the screen is dashed.
    final clipped = _clip(a, b, (Offset.zero & size).inflate(20));
    if (clipped == null) return;
    final (from, to) = clipped;
    final len = (to - from).distance;
    if (len < 1) return;
    final dash = (tile * 0.45).clamp(5.0, 16.0);
    final dir = (to - from) / len;
    for (var d = 0.0; d < len; d += dash * 1.9) {
      final p0 = from + dir * d, p1 = from + dir * (d + dash).clamp(0, len);
      canvas.drawLine(p0, p1, shadow);
      canvas.drawLine(p0, p1, line);
    }
  }

  /// The part of the segment [a]-[b] inside [r] (Liang-Barsky), or null.
  static (Offset, Offset)? _clip(Offset a, Offset b, Rect r) {
    var t0 = 0.0, t1 = 1.0;
    final d = b - a;
    for (final (p, q) in [
      (-d.dx, a.dx - r.left),
      (d.dx, r.right - a.dx),
      (-d.dy, a.dy - r.top),
      (d.dy, r.bottom - a.dy),
    ]) {
      if (p == 0) {
        if (q < 0) return null;
      } else {
        final t = q / p;
        if (p < 0) {
          if (t > t1) return null;
          if (t > t0) t0 = t;
        } else {
          if (t < t0) return null;
          if (t < t1) t1 = t;
        }
      }
    }
    return (a + d * t0, a + d * t1);
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.a != a || old.b != b || old.tile != tile;
}
