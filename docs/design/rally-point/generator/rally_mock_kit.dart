// MOCK ONLY: the pieces of the three rally point designs, drawn with the game's own HUD style.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/model_icon.dart';
import 'package:game_core/game_core.dart';

const gold = HudStyle.gold, muted = HudStyle.muted, txt = HudStyle.text, good = HudStyle.good, bad = HudStyle.bad;
const blue = HudStyle.own, teal = Color(0xFF6FD6C8), violet = Color(0xFFC79BF2);

TextStyle ts(double s, {Color c = txt, FontWeight w = FontWeight.w400}) =>
    TextStyle(color: c, fontSize: s, fontWeight: w, fontFamily: 'Roboto', fontFamilyFallback: const ['DejaVuSans'], decoration: TextDecoration.none, height: 1.3);

// ---- the map ----------------------------------------------------------------------------

class MapFlag {
  final Offset at;
  final String? label;
  final Color color;
  final bool ghost;
  const MapFlag(this.at, {this.label, this.color = gold, this.ghost = false});
}

class MapMarks extends CustomPainter {
  final List<MapFlag> flags;
  final List<(List<Offset>, Color)> paths;
  final List<(Offset, Color)> tiles;
  final Offset tx, ty;
  MapMarks({this.flags = const [], this.paths = const [], this.tiles = const [], required this.tx, required this.ty});

  Path diamond(Offset c) {
    final a = c - (tx + ty) / 2, b = c + (tx - ty) / 2, d = c + (tx + ty) / 2, e = c - (tx - ty) / 2;
    return Path()..addPolygon([a, b, d, e], true);
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final (c, col) in tiles) {
      canvas.drawPath(diamond(c), Paint()..color = col.withValues(alpha: 0.30));
      canvas.drawPath(diamond(c), Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = col.withValues(alpha: 0.9));
    }
    for (final (pts, col) in paths) {
      for (var i = 0; i + 1 < pts.length; i++) {
        final a = pts[i], b = pts[i + 1];
        final d = b - a, len = d.distance;
        for (var s = 0.0; s < len; s += 11) {
          final p = a + d * (s / len), q = a + d * (((s + 6).clamp(0, len)) / len);
          canvas.drawLine(p, q, Paint()..color = const Color(0xAA000000)..strokeWidth = 5..strokeCap = StrokeCap.round);
          canvas.drawLine(p, q, Paint()..color = col..strokeWidth = 2.6..strokeCap = StrokeCap.round);
        }
      }
    }
    for (final f in flags) {
      final c = f.at, col = f.ghost ? f.color.withValues(alpha: 0.65) : f.color;
      canvas.drawPath(diamond(c), Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4..color = col);
      canvas.drawOval(Rect.fromCenter(center: c, width: 14, height: 7), Paint()..color = const Color(0x88000000));
      final top = c + const Offset(0, -38);
      canvas.drawLine(c, top, Paint()..color = const Color(0xFF2B1F10)..strokeWidth = 5);
      canvas.drawLine(c, top, Paint()..color = Colors.white..strokeWidth = 2.2);
      final flag = Path()..addPolygon([top, top + const Offset(24, 7), top + const Offset(0, 16)], true);
      canvas.drawPath(flag, Paint()..color = col);
      canvas.drawPath(flag, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = const Color(0xFF2B1F10));
      if (f.label != null) {
        final t = TextPainter(text: TextSpan(text: f.label, style: ts(12, w: FontWeight.w700)), textDirection: TextDirection.ltr)..layout();
        final r = Rect.fromCenter(center: c + const Offset(0, 17), width: t.width + 14, height: t.height + 6);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), Paint()..color = HudStyle.panelSolid);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(8)), Paint()..style = PaintingStyle.stroke..color = col);
        t.paint(canvas, r.topLeft + const Offset(7, 3));
      }
    }
  }

  @override
  bool shouldRepaint(MapMarks old) => true;
}

// ---- controls -----------------------------------------------------------------------------

Widget btn(String label, {bool primary = false, Color? color, IconData? icon, bool small = false, bool off = false}) => Opacity(
      opacity: off ? 0.4 : 1,
      child: Container(
        constraints: BoxConstraints(minHeight: small ? 36 : 44, minWidth: 56),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: primary ? gold : const Color(0xFF2A3546),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: HudStyle.rim),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: primary ? const Color(0xFF241A08) : color ?? gold), const SizedBox(width: 6)],
          Text(label, style: ts(13.5, c: primary ? const Color(0xFF241A08) : color ?? txt, w: FontWeight.w700)),
        ]),
      ),
    );

Widget chip(String label, {bool on = false, bool off = false}) => Opacity(
      opacity: off ? 0.45 : 1,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: on ? const Color(0x55E3C27E) : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? gold : HudStyle.rim),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (on) ...[const Icon(Icons.check, size: 15, color: gold), const SizedBox(width: 5)],
          Text(label, style: ts(13, c: on ? gold : txt, w: FontWeight.w600)),
        ]),
      ),
    );

Widget box({required Widget child, Color border = HudStyle.rim, EdgeInsets pad = const EdgeInsets.all(10), Color? fill}) => Container(
      width: double.infinity,
      padding: pad,
      decoration: BoxDecoration(
          color: fill ?? const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(10), border: Border.all(color: border)),
      child: child,
    );

/// A bottom sheet over the map, as the game's windows on a phone.
Widget sheet(String title, List<Widget> children, {String? sub, double dim = 0.45}) => Stack(children: [
      Positioned.fill(child: ColoredBox(color: Color.fromRGBO(0, 0, 0, dim))),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
          decoration: const BoxDecoration(
            color: HudStyle.panelSolid,
            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
            border: Border(top: BorderSide(color: HudStyle.rim)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Container(width: 36, height: 4, margin: const EdgeInsets.only(bottom: 8), color: const Color(0x55FFFFFF))),
            Row(children: [
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ts(17, w: FontWeight.w700)),
                if (sub != null) Text(sub, style: ts(12.5, c: muted)),
              ])),
              const Icon(Icons.close, color: txt),
            ]),
            const SizedBox(height: 10),
            ...children,
          ]),
        ),
      ),
    ]);

/// The bar at the bottom while a tile is picked on the map (the action panel is away).
Widget pickBar(String title, String detail, List<Widget> buttons, {Color border = gold}) => Positioned(
      left: 8,
      right: 8,
      bottom: 90,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: HudStyle.box(color: HudStyle.panelSolid).copyWith(border: Border.all(color: border, width: 1.5)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: ts(15, w: FontWeight.w700)),
          Text(detail, style: ts(12.5, c: muted)),
          const SizedBox(height: 8),
          Row(children: [
            for (var i = 0; i < buttons.length; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: buttons[i])],
          ]),
        ]),
      ),
    );

/// A short notice under the top bar, where the game's snack bars appear.
Widget notice(String text, {String? action, Color border = HudStyle.rim}) => Positioned(
      left: 12,
      right: 12,
      top: 72,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        decoration: HudStyle.box(color: HudStyle.panelSolid).copyWith(border: Border.all(color: border, width: 1.5)),
        child: Row(children: [
          Expanded(child: Text(text, style: ts(13.5))),
          if (action != null) Padding(padding: const EdgeInsets.only(left: 8), child: btn(action, color: gold, small: true)),
        ]),
      ),
    );

/// A line of a report or a list.
Widget line(String title, String detail, {Widget? leading, List<Widget> buttons = const [], Color? mark}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: box(
        border: mark ?? HudStyle.rim,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (leading != null) ...[leading, const SizedBox(width: 10)],
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ts(14, w: FontWeight.w700)),
              Text(detail, style: ts(12.5, c: muted)),
            ])),
          ]),
          if (buttons.isNotEmpty) ...[const SizedBox(height: 8), Wrap(spacing: 8, runSpacing: 8, children: buttons)],
        ]),
      ),
    );

Widget head(String s, {Color c = gold}) =>
    Padding(padding: const EdgeInsets.only(bottom: 6, top: 2), child: Text(s, style: ts(12, c: c, w: FontWeight.w800)));

Widget icon(UnitType t, [double s = 36]) => ModelIcon.unit(t, owner: blue, size: s);
