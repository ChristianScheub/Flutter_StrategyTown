// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../hud/arrival_news.dart';

/// The mark of units on their way, at [at], [size] wide: enemies a red diamond, the player's own a blue circle, allies a
/// circle with a double rim, and in all of them the rounds until they come. Told apart by their form, not by colour alone.
void paintArrivalMark(Canvas canvas, Offset at, ArrivalKind kind, int rounds, double size, {bool number = true}) {
  final r = size / 2;
  final fill = Paint()
    ..color = switch (kind) {
      ArrivalKind.enemy => const Color(0xFFC23B2E),
      ArrivalKind.own => const Color(0xFF2F6FC4),
      ArrivalKind.ally => const Color(0xFF0F776F),
    };
  final rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = size * .08
    ..color = const Color(0xFFF4F1E8);
  if (kind == ArrivalKind.enemy) {
    final diamond = Path()..addPolygon([at.translate(0, -r * 1.15), at.translate(r * 1.15, 0), at.translate(0, r * 1.15), at.translate(-r * 1.15, 0)], true);
    canvas.drawPath(diamond, fill);
    canvas.drawPath(diamond, rim);
  } else {
    canvas.drawCircle(at, r, fill);
    canvas.drawCircle(at, r, rim);
    if (kind == ArrivalKind.ally) {
      canvas.drawCircle(at, r + size * .12, rim..color = const Color(0xFF1AA39A));
    }
  }
  // (too small to read on the mini map: the form is enough there)
  if (!number) return;
  final label = TextPainter(
    text: TextSpan(
        text: '$rounds',
        style: TextStyle(fontFamily: 'Roboto', fontSize: size * .55, fontWeight: FontWeight.w800, color: const Color(0xFFFFFFFF))),
    textDirection: TextDirection.ltr,
  )..layout();
  label.paint(canvas, at - Offset(label.width / 2, label.height / 2));
  label.dispose();
}
