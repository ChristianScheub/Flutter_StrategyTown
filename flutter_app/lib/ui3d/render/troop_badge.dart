import 'dart:math' as math;

// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../hud/rank_widgets.dart' show RankPainter;

/// The count of a troop on the map, the same on both 3D maps: a small figure and the number on the owner's colour, and
/// in gold how many of my own can still act when not all of them can. When none of mine can act it is greyed.
class TroopBadge {
  final int count;

  /// How many of the counted units can still act.
  final int ready;
  final bool own;

  const TroopBadge({required this.count, required this.ready, required this.own});

  /// The height of a badge (and of the drawing around the origin).
  static const double height = 15;

  static const double _figure = 6.0, _pad = 4.0, _gap = 2.5;
  static const Color _readyGold = Color(0xFFFFD54F);

  /// Found for every badge in every frame, laid out once: by the two numbers.
  static final Map<int, Size> _sizes = {};
  static final Map<String, TextPainter> _text = {};

  /// About 16 px high on the screen at zoom 1: a little smaller zoomed out, a little larger zoomed in, never too small
  /// to read.
  static double screenHeight(double zoom) => (16 * math.pow(zoom, 0.35)).clamp(13.0, 20.0).toDouble();

  Size get size {
    final showsReady = own && ready < count && ready != 0;
    final key = count * 100003 + (showsReady ? ready : 0);
    final known = _sizes[key];
    if (known != null) return known;
    if (_sizes.length > 300) _sizes.clear();
    final number = _label('$count', const Color(0xFFFFFFFF), 10.5);
    final gold = _readyLabel();
    final w = _pad + _figure + _gap + number.width + (gold == null ? 0 : _gap + gold.width + 4) + _pad;
    return _sizes[key] = Size(w, height);
  }

  /// The badge around the origin, [height] high.
  void paint(Canvas canvas, Color owner, {bool faded = false}) {
    final spent = own && ready == 0;
    final number = _label('$count', const Color(0xFFFFFFFF), 10.5);
    final gold = _readyLabel();
    final size = this.size;
    final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: size.width, height: size.height), const Radius.circular(4));
    final fill = spent ? Color.lerp(owner, const Color(0xFF5A6270), 0.65)! : owner;
    canvas.drawRRect(r.shift(const Offset(0, 1.2)), Paint()..color = const Color(0x77000000));
    canvas.drawRRect(r, Paint()..color = faded ? fill.withValues(alpha: 0.6) : fill);
    canvas.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = spent ? const Color(0x99FFFFFF) : const Color(0xE6FFFFFF));
    var x = r.left + _pad;
    // A little standing figure: head and shoulders.
    final white = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawCircle(Offset(x + _figure / 2, -2.6), 1.9, white);
    canvas.drawPath(
        Path()
          ..moveTo(x, 4.6)
          ..quadraticBezierTo(x, -0.6, x + _figure / 2, -0.6)
          ..quadraticBezierTo(x + _figure, -0.6, x + _figure, 4.6)
          ..close(),
        white);
    x += _figure + _gap;
    number.paint(canvas, Offset(x, -number.height / 2));
    x += number.width + _gap;
    if (gold != null) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, -5.5, gold.width + 4, 11), const Radius.circular(3)),
          Paint()..color = const Color(0xB3000000));
      gold.paint(canvas, Offset(x + 2, -gold.height / 2));
    }
  }

  /// The sign of the front unit at the badge's corner, for veterans and elites only (recruits have none).
  void paintRank(Canvas canvas, Unit? unit) {
    final rank = unit == null || !VeteranRules.canRank(unit) ? UnitRank.recruit : VeteranRules.rankOf(unit);
    if (rank == UnitRank.recruit) return;
    final size = this.size;
    final sign = Rect.fromCenter(center: Offset(size.width / 2 + 1, -size.height / 2 - 3), width: 15, height: 15);
    canvas.drawCircle(sign.center, 8.5, Paint()..color = const Color(0xE6101620));
    canvas.save();
    canvas.translate(sign.left, sign.top);
    RankPainter.paintSign(canvas, sign.size, rank);
    canvas.restore();
  }

  /// Where the badges go: [wanted] (the more important first) as (place above the troop, size), each moved up by at
  /// most two steps off those placed before and off [keepClear]. Further away it would no longer read as this troop's
  /// count (then it overlaps, the more important on top).
  static List<Offset> place(List<(Offset, Size)> wanted, {List<Rect> keepClear = const [], double k = 1}) {
    final placed = [...keepClear];
    final out = <Offset>[];
    for (final (home, size) in wanted) {
      var c = home;
      for (var tries = 0; tries < 2; tries++) {
        final r = Rect.fromCenter(center: c, width: size.width, height: size.height).deflate(1.5 * k);
        if (!placed.any((p) => p.overlaps(r))) break;
        c = c.translate(0, -size.height * 0.85);
      }
      placed.add(Rect.fromCenter(center: c, width: size.width, height: size.height));
      out.add(c);
    }
    return out;
  }

  /// The thin line a badge that was moved up keeps down to its troop.
  static void paintStem(Canvas canvas, Offset at, Offset home, double k) {
    if (at == home) return;
    canvas.drawLine(
        at,
        home.translate(0, height * k / 2),
        Paint()
          ..color = const Color(0xCCFFFFFF)
          ..strokeWidth = 1.2 * k);
  }

  TextPainter? _readyLabel() => !own || ready >= count || ready == 0 ? null : _label('$ready', _readyGold, 10);

  static TextPainter _label(String text, Color color, double size) {
    if (_text.length > 300) {
      _text.clear();
      _sizes.clear();
    }
    return _text.putIfAbsent(
        '$text|${color.toARGB32()}|$size',
        () => TextPainter(
              text: TextSpan(
                  text: text, style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w800, height: 1)),
              textDirection: TextDirection.ltr,
            )..layout());
  }
}
