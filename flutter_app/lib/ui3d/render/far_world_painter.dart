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

  /// The level of the city: the larger the city, the further out it stays on the map.
  final int level;
  const FarCity(this.at, this.own, {this.level = 1});
}

/// A name written on the far view: the name of a piece of land (whose it is, as the map shows it close up).
class FarLabel {
  final String text;

  /// The tile it is written on, and how many tiles the land has (the largest are written first, and the larger the land, the further
  /// out its name stays on the map).
  final Position at;
  final int size;
  final bool own;
  const FarLabel(this.text, this.at, this.size, {this.own = false});
}

/// The far view of the map: the picture of the whole world ([WorldPicture]), laid on the map with
/// the camera's own projection, so that it grows out of the terrain when the camera zooms out and
/// turns upright with it, and over it the cities as small marks and the names of the lands.
/// [amount] is how far the far view has faded in ([IsoCamera.farAmount]): while it is less than
/// 1 the terrain (and what stands on it) shows through.
///
/// The same for every game and every size of world, and smooth: nothing appears or goes at one zoom. The further the camera is out the
/// less of the detail shows, each piece by its own size: the marks of the cities fade out (the smaller the city, the sooner; the player's
/// own cities stay), the names of the lands fade out (the smaller the land, the sooner), and the lands themselves are the picture.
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

    // World tiles to screen pixels: the camera's own projection, the same as the terrain's; perTile is the side of a tile on the screen.
    final o = cam.worldToScreen(0, 0);
    final ex = cam.worldToScreen(1, 0) - o, ey = cam.worldToScreen(0, 1) - o;
    final perTile = math.sqrt((ex.dx * ey.dy - ex.dy * ey.dx).abs());

    final img = image;
    if (img != null) {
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
        // A mark of a city of the others fades out with the zoom, the sooner the smaller the city; the own cities stay.
        final shown = own ? alpha : alpha * cityVisibility(perTile, c.level);
        if (shown <= 0.01) continue;
        final half = own ? 4.5 : 2.4;
        final rect = Rect.fromCenter(center: p, width: 2 * half, height: 2 * half);
        final shape = RRect.fromRectAndRadius(rect, const Radius.circular(1.5));
        fill.color = (own ? _mine : _rival).withValues(alpha: shown);
        canvas.drawRRect(shape, fill);
        edge
          ..strokeWidth = own ? 1.4 : 0.8
          ..color = (own ? const Color(0xFFFFFFFF) : const Color(0xCC000000)).withValues(alpha: shown * (own ? 1 : 0.8));
        canvas.drawRRect(shape, edge);
      }
    }

    // The names, once the world has turned upright (they are written upright): the own land, then the largest; the name of a small
    // land fades out with the zoom before that of a large one, and a name that would lie over another is left out.
    final upright = alpha * cam.flatten;
    if (labels.isNotEmpty && upright > 0.02) {
      final order = [...labels]..sort((a, b) => a.own != b.own ? (a.own ? -1 : 1) : b.size.compareTo(a.size));
      // The names that are there, with the room they take and how much of them shows.
      final taken = <(Rect, double)>[];
      TextPainter paintOf(FarLabel l, double a) => TextPainter(
            text: TextSpan(
              text: l.text,
              style: TextStyle(
                color: (l.own ? _gold : const Color(0xFFFFFFFF)).withValues(alpha: a),
                fontSize: l.own ? 12 : 10,
                fontWeight: l.own ? FontWeight.w700 : FontWeight.w500,
                shadows: [Shadow(color: Color.fromRGBO(0, 0, 0, a), blurRadius: 3)],
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
      for (final l in order) {
        final p = cam.worldToScreen(l.at.x + 0.5, l.at.y + 0.5);
        if (!grown.contains(p)) continue;
        // (the own land counts as three times as large: its name is the one the player looks for, but a small island of it is not named
        // twice with all of Europe on the screen)
        var textAlpha = upright * labelVisibility(perTile, l.own ? l.size * 3 : l.size);
        if (textAlpha <= 0.02) continue;
        final size = paintOf(l, 1);
        final room = Rect.fromCenter(center: p, width: size.width, height: size.height);
        size.dispose();
        // A name that would lie over a name that is there fades out by how much of it is covered, so that none appears or goes at one
        // zoom (the overlap and the alpha both change smoothly); a name that is hardly there covers little.
        final inflated = room.inflate(2);
        var covered = 0.0;
        for (final (t, a) in taken) {
          final cut = t.intersect(inflated);
          if (cut.width <= 0 || cut.height <= 0) continue;
          covered = math.max(covered, a * (cut.width * cut.height) / (inflated.width * inflated.height));
        }
        textAlpha *= 1 - math.min(1.0, covered * 2.5);
        if (textAlpha <= 0.02) continue;
        taken.add((room, textAlpha));
        final tp = paintOf(l, textAlpha);
        tp.paint(canvas, room.topLeft);
        tp.dispose();
      }
    }
  }

  static double _ramp(double v, double from, double to) {
    final t = ((v - from) / (to - from)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  /// How much of the mark of a city of the others shows when a tile is [perTile] pixels wide: nothing far out, all of it near by,
  /// smoothly between; a city of a higher level counts as if the map were larger (it stays visible further out).
  static double cityVisibility(double perTile, int level) => _ramp(perTile * (1 + 0.25 * (level - 1)), 1.6, 3.6);

  /// How much of the name of a land of [tiles] tiles shows when a tile is [perTile] pixels wide: the name needs about the room of the
  /// land on the screen (its area in pixels); nothing below a small land, all of it above a large one, smoothly between.
  static double labelVisibility(double perTile, int tiles) => _ramp(tiles * perTile * perTile, 600, 3000);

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
