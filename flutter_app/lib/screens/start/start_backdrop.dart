import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The scene behind the start screens: a small settlement on an island at dusk.
/// Painted, so it needs no pictures and looks the same everywhere. It is laid out
/// on a 1280 x 720 canvas and scaled to cover the screen.
class StartBackdrop extends StatelessWidget {
  /// Which part of the scene stays in view when the screen is narrow (0 left, 1 right).
  final double focusX;

  const StartBackdrop({super.key, this.focusX = .55});

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _DioramaPainter(focusX), size: Size.infinite));
}

class _DioramaPainter extends CustomPainter {
  final double focusX;
  _DioramaPainter(this.focusX);

  static Path _poly(List<Offset> pts) => Path()..addPolygon(pts, true);

  @override
  void paint(Canvas canvas, Size size) {
    const w = 1280.0, h = 720.0;
    final scale = math.max(size.width / w, size.height / h);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate((size.width - w * scale) * focusX, (size.height - h * scale) * .5);
    canvas.scale(scale);
    final p = Paint();
    p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF101C30), Color(0xFF2D3550), Color(0xFFC47E52)],
      stops: [0, .55, 1],
    ).createShader(const Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(const Rect.fromLTWH(0, 0, w, h), p);
    p.shader = const RadialGradient(colors: [Color(0xD9FFD9A0), Color(0x00FFB070)])
        .createShader(Rect.fromCircle(center: const Offset(880, 420), radius: 320));
    canvas.drawCircle(const Offset(880, 420), 320, p);
    p.shader = null;
    canvas.drawPath(_poly(const [Offset(0, 420), Offset(140, 330), Offset(270, 400), Offset(420, 300), Offset(560, 410), Offset(700, 350), Offset(860, 420), Offset(1010, 320), Offset(1160, 400), Offset(1280, 350), Offset(1280, 470), Offset(0, 470)]), p..color = const Color(0xFF1A2A40));
    canvas.drawPath(_poly(const [Offset(0, 450), Offset(180, 385), Offset(330, 440), Offset(520, 380), Offset(700, 445), Offset(900, 390), Offset(1100, 440), Offset(1280, 400), Offset(1280, 500), Offset(0, 500)]), p..color = const Color(0xFF233A3B));
    p.shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF27506B), Color(0xFF0D1D30)])
        .createShader(const Rect.fromLTWH(0, 470, w, 250));
    canvas.drawRect(const Rect.fromLTWH(0, 470, w, 250), p);
    p.shader = null;
    // The island: two side faces and the top.
    canvas.drawPath(_poly(const [Offset(300, 470), Offset(700, 630), Offset(700, 680), Offset(300, 520)]), p..color = const Color(0xFF5D4630));
    canvas.drawPath(_poly(const [Offset(700, 630), Offset(1100, 470), Offset(1100, 520), Offset(700, 680)]), p..color = const Color(0xFF493724));
    canvas.drawPath(_poly(const [Offset(700, 310), Offset(1100, 470), Offset(700, 630), Offset(300, 470)]), p..color = const Color(0xFF4F7C45));
    canvas.drawPath(_poly(const [Offset(700, 350), Offset(880, 420), Offset(700, 490), Offset(520, 420)]), p..color = const Color(0xFF5D8D50));
    canvas.drawPath(_poly(const [Offset(820, 470), Offset(940, 518), Offset(820, 566), Offset(700, 518)]), p..color = const Color(0xFF2F5D3D));
    canvas.drawPath(_poly(const [Offset(470, 455), Offset(570, 495), Offset(470, 535), Offset(370, 495)]), p..color = const Color(0xFF2F5D3D));
    canvas.drawPath(_poly(const [Offset(640, 520), Offset(700, 544), Offset(640, 568), Offset(580, 544)]), p..color = const Color(0xFF2C6F93));
    for (final t in const [Offset(560, 400), Offset(600, 418), Offset(470, 470), Offset(510, 490), Offset(430, 487), Offset(820, 500), Offset(860, 520), Offset(780, 520), Offset(1000, 480)]) {
      _tree(canvas, t);
    }
    for (final hs in const [Offset(700, 408), Offset(738, 424), Offset(664, 426), Offset(702, 444)]) {
      _house(canvas, hs);
    }
    _tower(canvas, const Offset(790, 410));
    _flag(canvas, const Offset(702, 402));
    // Dark edges.
    p.shader = RadialGradient(radius: .75, colors: const [Color(0x0005080D), Color(0xD905080D)], stops: const [.55, 1])
        .createShader(const Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(const Rect.fromLTWH(0, 0, w, h), p);
    canvas.restore();
  }

  void _tree(Canvas c, Offset o) {
    final p = Paint();
    c.drawRect(Rect.fromLTWH(o.dx - 2, o.dy - 6, 4, 8), p..color = const Color(0xFF5A3D24));
    c.drawPath(_poly([o + const Offset(0, -24), o + const Offset(-14, -2), o + const Offset(14, -2)]), p..color = const Color(0xFF2F6B3A));
    c.drawPath(_poly([o + const Offset(0, -38), o + const Offset(-10, -18), o + const Offset(10, -18)]), p..color = const Color(0xFF3B8147));
  }

  void _house(Canvas c, Offset o) {
    final p = Paint();
    c.drawPath(_poly([o + const Offset(-14, -8), o + const Offset(0, -1), o + const Offset(0, 14), o + const Offset(-14, 7)]), p..color = const Color(0xFF7D5F40));
    c.drawPath(_poly([o + const Offset(0, -1), o + const Offset(14, -8), o + const Offset(14, 7), o + const Offset(0, 14)]), p..color = const Color(0xFFA5835C));
    c.drawPath(_poly([o + const Offset(-17, -8), o + const Offset(0, -19), o + const Offset(17, -8), o + const Offset(0, -1)]), p..color = const Color(0xFFA8483A));
    c.drawRect(Rect.fromLTWH(o.dx - 10, o.dy, 4, 5), p..color = const Color(0xFFFFD27A));
    c.drawRect(Rect.fromLTWH(o.dx + 5, o.dy - 1, 4, 5), p..color = const Color(0xFFFFD27A));
  }

  void _tower(Canvas c, Offset o) {
    final p = Paint();
    c.drawRect(Rect.fromLTWH(o.dx - 9, o.dy - 30, 18, 34), p..color = const Color(0xFF8E949D));
    c.drawRect(Rect.fromLTWH(o.dx - 11, o.dy - 38, 22, 9), p..color = const Color(0xFFB3B9C2));
    for (final x in const [-11.0, -2.5, 6.0]) {
      c.drawRect(Rect.fromLTWH(o.dx + x, o.dy - 42, 5, 5), p..color = const Color(0xFFB3B9C2));
    }
  }

  void _flag(Canvas c, Offset o) {
    final p = Paint();
    c.drawRect(Rect.fromLTWH(o.dx - 1, o.dy - 34, 2, 32), p..color = const Color(0xFFCFD3D8));
    c.drawPath(_poly([o + const Offset(1, -34), o + const Offset(17, -29), o + const Offset(1, -24)]), p..color = const Color(0xFF5B9BE6));
  }

  @override
  bool shouldRepaint(_DioramaPainter old) => old.focusX != focusX;
}
