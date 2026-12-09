import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:game_core/game_core.dart';

import '../theme/ui3d_theme.dart';

/// Draws the models of buildings, units and mines in base pixels.
/// Keeps a small cache of laid out labels; owned by the map widget.
class ModelPainter {
  final Map<String, TextPainter> _labels = {};

  TextPainter _label(String text, double size, [Color color = const Color(0xFF000000)]) {
    final key = '$text|$size|${color.toARGB32()}';
    return _labels[key] ??= TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: size, color: color, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  void _shadow(Canvas canvas, Offset ground, double w) {
    canvas.drawOval(
      Rect.fromCenter(center: ground + Offset(w * 0.35, 1), width: w * 2.2, height: w * 0.9),
      Paint()..color = Ui3dTheme.shadow,
    );
  }

  void _token(Canvas canvas, Offset at, double r, Color owner, String emoji) {
    canvas.drawCircle(at, r, Paint()..color = owner);
    canvas.drawCircle(at, r * 0.82, Paint()..color = const Color(0xFFF7F3E8));
    final l = _label(emoji, r * 1.1);
    l.paint(canvas, at - Offset(l.width / 2, l.height / 2));
  }

  void building(Canvas canvas, Building b, Offset ground, Color owner, double t) {
    _shadow(canvas, ground, 18);
    _token(canvas, ground.translate(0, -16), 15, owner, b.emoji);
  }

  void unit(Canvas canvas, Unit u, Offset ground, double lift, Color owner, double t) {
    _shadow(canvas, ground, 8);
    _token(canvas, ground.translate(0, -12 - lift), 10, owner, u.emoji);
  }

  void seaMine(Canvas canvas, Offset ground, double t) {
    final p = ground.translate(0, -3 - 1.2 * math.sin(t * 2));
    canvas.drawCircle(p, 4, Paint()..color = const Color(0xFF30302E));
  }

  void dispose() {
    for (final l in _labels.values) {
      l.dispose();
    }
    _labels.clear();
  }
}
