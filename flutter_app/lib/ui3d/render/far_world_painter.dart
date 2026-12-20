import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/rendering.dart';
import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import '../theme/ui3d_theme.dart';

/// A city on the far view.
class FarCity {
  final Position at;

  /// One of the player's own cities.
  final bool own;
  const FarCity(this.at, this.own);
}

/// A name written on the far view (the countries of the Europe scenario).
class FarLabel {
  final String text;

  /// The tile it is written on, and how large the country is (the largest are written first).
  final Position at;
  final int size;
  final bool own;
  const FarLabel(this.text, this.at, this.size, {this.own = false});
}

/// The far view of the map: the picture of the whole world ([WorldPicture]), laid on the map with
/// the camera's own projection, so that it grows out of the terrain when the camera zooms out and
/// turns upright with it, and over it the cities as small marks and the names of the countries.
/// [amount] is how far the far view has faded in ([IsoCamera.farAmount]): while it is less than
/// 1 the terrain (and what stands on it) shows through.
class FarWorldPainter extends CustomPainter {
  final IsoCamera camera;
  final ui.Image? image;

  /// The tiles [image] covers.
  final Rect imageTiles;
  final double amount;
  final List<FarCity> cities;
  final List<FarLabel> labels;

  FarWorldPainter({
    required this.camera,
    required this.image,
    required this.imageTiles,
    required this.amount,
    required this.cities,
    required this.labels,
  });

  static const Color _mine = Color(0xFF5B9BE6);
  static const Color _rival = Color(0xFFE57373);
  static const Color _gold = Color(0xFFE3C27E);

  @override
  void paint(Canvas canvas, Size size) {
    if (amount <= 0) return;
    final cam = camera..viewport = size;
    if (amount >= 1) canvas.drawRect(Offset.zero & size, Paint()..color = Ui3dTheme.background);
    final alpha = amount.clamp(0.0, 1.0);

    final img = image;
    if (img != null) {
      // World tiles to screen pixels: the camera's own projection, the same as the terrain's.
      final o = cam.worldToScreen(0, 0);
      final ex = cam.worldToScreen(1, 0) - o, ey = cam.worldToScreen(0, 1) - o;
      final perTile = math.sqrt((ex.dx * ey.dy - ex.dy * ey.dx).abs());
      canvas.save();
      canvas.transform(Float64List.fromList([ex.dx, ex.dy, 0, 0, ey.dx, ey.dy, 0, 0, 0, 0, 1, 0, o.dx, o.dy, 0, 1]));
      canvas.drawImageRect(
          img,
          Offset.zero & Size(img.width.toDouble(), img.height.toDouble()),
          imageTiles,
          Paint()
            ..color = Color.fromRGBO(255, 255, 255, alpha)
            ..filterQuality = perTile < 1.5 ? FilterQuality.medium : FilterQuality.low);
      canvas.restore();
    }

    // The cities: small marks of the same size at every zoom, the player's own larger.
    final view = Offset.zero & size;
    final grown = view.inflate(12);
    final fill = Paint();
    final edge = Paint()..style = PaintingStyle.stroke;
    // Rivals first: the own cities lie over them.
    for (final own in const [false, true]) {
      for (final c in cities) {
        if (c.own != own) continue;
        final p = cam.worldToScreen(c.at.x + 0.5, c.at.y + 0.5);
        if (!grown.contains(p)) continue;
        final half = own ? 4.5 : 2.4;
        final rect = Rect.fromCenter(center: p, width: 2 * half, height: 2 * half);
        final shape = RRect.fromRectAndRadius(rect, const Radius.circular(1.5));
        fill.color = (own ? _mine : _rival).withValues(alpha: alpha);
        canvas.drawRRect(shape, fill);
        edge
          ..strokeWidth = own ? 1.4 : 0.8
          ..color = (own ? const Color(0xFFFFFFFF) : const Color(0xCC000000)).withValues(alpha: alpha * (own ? 1 : 0.8));
        canvas.drawRRect(shape, edge);
      }
    }

    // The names, once the world has turned upright (they are written upright): the own country,
    // then the largest; a name that would lie over another is left out.
    final textAlpha = alpha * cam.flatten;
    if (labels.isNotEmpty && textAlpha > 0.02) {
      final order = [...labels]..sort((a, b) => a.own != b.own ? (a.own ? -1 : 1) : b.size.compareTo(a.size));
      final taken = <Rect>[];
      for (final l in order) {
        final p = cam.worldToScreen(l.at.x + 0.5, l.at.y + 0.5);
        if (!grown.contains(p)) continue;
        final tp = TextPainter(
          text: TextSpan(
            text: l.text,
            style: TextStyle(
              color: (l.own ? _gold : const Color(0xFFFFFFFF)).withValues(alpha: textAlpha),
              fontSize: l.own ? 12 : 10,
              fontWeight: l.own ? FontWeight.w700 : FontWeight.w500,
              shadows: [Shadow(color: Color.fromRGBO(0, 0, 0, textAlpha), blurRadius: 3)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final rect = Rect.fromCenter(center: p, width: tp.width, height: tp.height);
        if (taken.any((t) => t.overlaps(rect.inflate(2)))) {
          tp.dispose();
          continue;
        }
        taken.add(rect);
        tp.paint(canvas, rect.topLeft);
        tp.dispose();
      }
    }
  }

  @override
  bool shouldRepaint(covariant FarWorldPainter old) =>
      old.camera.centerX != camera.centerX ||
      old.camera.centerY != camera.centerY ||
      old.camera.zoom != camera.zoom ||
      old.camera.viewport != camera.viewport ||
      old.image != image ||
      old.imageTiles != imageTiles ||
      old.amount != amount ||
      !identical(old.cities, cities) ||
      !identical(old.labels, labels);
}
