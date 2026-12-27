import 'dart:math' as math;
import 'dart:ui';

import 'defense_view.dart';
import 'reach_style.dart';

/// Paints one reach: [area] is the ground it covers and [rim] its outer edge,
/// both already on the canvas. [outlineOnly] leaves the ground free.
void paintReach(Canvas canvas, ReachKind kind, bool enemy, Path area, Path rim, {bool outlineOnly = false}) {
  final color = ReachStyle.color(kind, enemy);
  if (!outlineOnly && kind != ReachKind.radar) {
    canvas.save();
    canvas.clipPath(area);
    final b = area.getBounds();
    if (kind == ReachKind.air) {
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = color.withValues(alpha: 0.75);
      // One's own hatching rises, the enemy's falls, so they cross where both lie.
      for (var x = (b.left - b.height).floorToDouble(); x < b.right; x += 9) {
        canvas.drawLine(
            Offset(x, enemy ? b.top : b.bottom), Offset(x + b.height, enemy ? b.bottom : b.top), line);
      }
    } else {
      canvas.drawRect(b, Paint()..color = color.withValues(alpha: enemy ? 0.12 : 0.22));
      if (enemy) {
        final dots = <Offset>[];
        var row = 0;
        for (var y = (b.top / 7).floor() * 7.0; y < b.bottom; y += 7, row++) {
          for (var x = (b.left / 8).floor() * 8.0 + (row.isOdd ? 4 : 0); x < b.right; x += 8) {
            dots.add(Offset(x, y));
          }
        }
        canvas.drawPoints(
            PointMode.points,
            dots,
            Paint()
              ..strokeCap = StrokeCap.round
              ..strokeWidth = 2.2
              ..color = color);
      }
    }
    canvas.restore();
  }
  if (kind == ReachKind.radar) {
    _marks(canvas, rim, enemy, color);
    return;
  }
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  if (enemy) {
    // A dark double rim.
    canvas.drawPath(rim, line..color = ReachStyle.dark..strokeWidth = 6);
    canvas.drawPath(rim, line..color = color..strokeWidth = 2.4);
  } else {
    canvas.drawPath(rim, line..color = ReachStyle.dark.withValues(alpha: 0.45)..strokeWidth = 2.8);
    canvas.drawPath(rim, line..color = color..strokeWidth = 1.4);
  }
}

/// Radar: dots along the edge, diamonds for the enemy's, each with a dark rim.
void _marks(Canvas canvas, Path rim, bool enemy, Color color) {
  final at = <Offset>[];
  for (final m in rim.computeMetrics()) {
    final n = math.max(1, (m.length / 11).round());
    for (var i = 0; i < n; i++) {
      final t = m.getTangentForOffset(m.length * (i + 0.5) / n);
      if (t != null) at.add(t.position);
    }
  }
  final dark = Paint()..color = ReachStyle.dark;
  final fill = Paint()..color = color;
  for (final c in at) {
    if (enemy) {
      canvas.drawPath(_diamond(c, 4.8), dark);
      canvas.drawPath(_diamond(c, 3.2), fill);
    } else {
      canvas.drawCircle(c, 3.6, dark);
      canvas.drawCircle(c, 2.3, fill);
    }
  }
}

Path _diamond(Offset c, double r) => Path()
  ..addPolygon([c.translate(0, -r), c.translate(r, 0), c.translate(0, r), c.translate(-r, 0)], true);
