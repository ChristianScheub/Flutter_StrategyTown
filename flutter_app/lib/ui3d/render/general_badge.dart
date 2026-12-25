import 'package:flutter/rendering.dart';

import '../theme/ui3d_theme.dart';

/// The crown that marks the enemy general of a great battle, drawn flat round the origin in screen pixels (both map
/// styles).
abstract final class GeneralBadge {
  static const double radius = 11;

  static void paint(Canvas canvas) {
    canvas.drawCircle(Offset.zero, radius, Paint()..color = const Color(0xF2131A24));
    canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Ui3dTheme.selection);
    final crown = Path()
      ..addPolygon(const [
        Offset(-7, 4), Offset(-8, -4), Offset(-3, 0), Offset(0, -6), Offset(3, 0), Offset(8, -4), Offset(7, 4), //
      ], true);
    canvas.drawPath(crown, Paint()..color = Ui3dTheme.selection);
  }
}
