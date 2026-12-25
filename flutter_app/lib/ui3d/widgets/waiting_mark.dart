// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

const Color _grey = Color(0xFFC9CCD1);

/// The grey figure of a unit that is not yet the player's, standing at [at] (the ground of its tile), [size] high: a
/// ship, a cart or a man, with no colour of any side.
void paintWaitingFigure(Canvas canvas, Offset at, UnitType type, double size) {
  final ship = UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: '', currentTurn: 0).isNaval;
  final icon = ship
      ? Icons.directions_boat_filled
      : type == UnitType.farmer || type == UnitType.settler
          ? Icons.local_shipping
          : Icons.person;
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

/// The broken line round the tile of [corners].
void paintWaitingFrame(Canvas canvas, List<Offset> corners, double width) {
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = _grey;
  for (var i = 0; i < corners.length; i++) {
    final a = corners[i], b = corners[(i + 1) % corners.length];
    for (var t = 0.0; t < 1; t += .4) {
      canvas.drawLine(Offset.lerp(a, b, t)!, Offset.lerp(a, b, (t + .24).clamp(0.0, 1.0))!, line);
    }
  }
}
