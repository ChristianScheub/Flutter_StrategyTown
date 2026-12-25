// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

const Color _grey = Color(0xFFC9CCD1);

/// The grey figure of a unit that is not yet the player's, standing at [at] (the ground of its tile), [size] high: a
/// ship, a cart or a man, with no colour of any side.
void paintWaitingFigure(Canvas canvas, Offset at, UnitType type, double size) {
  // (read from the table: making a unit would draw an id of the game)
  final ship = UnitSpecs.of(type).domain == UnitDomain.water;
  // A cart of any age: the icons only know the lorry.
  if (!ship && (type == UnitType.farmer || type == UnitType.settler)) return _cart(canvas, at, size);
  final icon = ship ? Icons.directions_boat_filled : Icons.person;
  final glyph = TextPainter(
    text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: size,
            color: _grey,
            shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 3)])),
    textDirection: TextDirection.ltr,
  )..layout();
  glyph.paint(canvas, at - Offset(glyph.width / 2, glyph.height * .85));
  glyph.dispose();
}

/// A covered wagon on two wheels with its shaft, standing on [at].
void _cart(Canvas canvas, Offset at, double size) {
  final u = size / 30;
  final fill = Paint()..color = _grey;
  final dark = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8 * u
    ..color = const Color(0xFF2B2F36);
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4 * u
    ..strokeCap = StrokeCap.round
    ..color = _grey;
  // the cover, then the box under it
  final cover = Path()
    ..moveTo(-12 * u, -13 * u)
    ..cubicTo(-12 * u, -27 * u, 8 * u, -27 * u, 8 * u, -13 * u)
    ..close();
  final box = Path()..addRect(Rect.fromLTRB(-13 * u, -13 * u, 9 * u, -8 * u));
  for (final path in [cover, box]) {
    canvas.drawPath(path.shift(at), fill);
    canvas.drawPath(path.shift(at), dark);
  }
  for (final x in [-6.0, -2.0, 2.0]) {
    canvas.drawLine(at + Offset(x * u, -23 * u), at + Offset(x * u, -13 * u), dark);
  }
  canvas.drawLine(at + Offset(9 * u, -10 * u), at + Offset(17 * u, -5 * u), line);
  for (final x in [-8.0, 4.0]) {
    final hub = at + Offset(x * u, -5 * u);
    canvas.drawCircle(hub, 5 * u, Paint()..color = const Color(0xFF2B2F36));
    canvas.drawCircle(hub, 5 * u, line);
    canvas.drawCircle(hub, 1.4 * u, fill);
  }
}

/// The broken line round the tile of [corners].
void paintWaitingFrame(Canvas canvas, List<Offset> corners, double width) {
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = _grey;
  for (var i = 0; i < corners.length; i++) {
    final a = corners[i], b = corners[(i + 1) % corners.length];
    for (var t = .04; t < 1; t += .25) {
      canvas.drawLine(Offset.lerp(a, b, t)!, Offset.lerp(a, b, (t + .17).clamp(0.0, 1.0))!, line);
    }
  }
}
