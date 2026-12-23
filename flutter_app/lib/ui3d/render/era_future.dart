part of 'models.dart';

/// The buildings that only exist in the last eras: the data centre, the laser,
/// and (in [_SpecialModels]) the silo, the reactor, the interceptors and the
/// space centre.
extension _EraFuture on ModelPainter {
  double _dataCentreOf(Canvas canvas, _Iso o, Color owner, double t) {
    // A dark glass hall with rows of server lights, solar panels and cooling.
    _groundShadow(canvas, o, 0.34, 0.22, 17);
    _box(canvas, o, 0.34, 0.22, 15, const Color(0xFF3E4C58), top: _composite);
    for (var row = 0; row < 2; row++) {
      for (var i = 0; i < 5; i++) {
        _door(canvas, o, 0.22, -0.27 + i * 0.12, -0.2 + i * 0.12, 4 + row * 5, 7.5 + row * 5,
            i.isEven ? const Color(0xFFA9C4BC) : const Color(0xFF7F9BB0));
      }
    }
    for (final (f, half) in _faces(o, 0.34, 0.22)) {
      _panel(canvas, f, -half, half, 13.4, 15, _composite);
    }
    _door(canvas, o, 0.22, -0.04, 0.04, 0, 4, _opening);
    _fill(canvas, [o.p(0.02, 0.22, 15), o.p(0.02, -0.22, 15), o.p(0.02, -0.22, 26)], ModelPainter._shade(_composite, 0.72));
    _fill(canvas, [o.p(-0.34, -0.22, 26), o.p(0.02, -0.22, 26), o.p(0.02, 0.22, 15), o.p(-0.34, 0.22, 15)], _composite);
    _solar(canvas, o, -0.31, -0.01, -0.19, 0.18, 16.5, 25);
    for (final x in const [0.08, 0.22]) {
      final fan = _Iso(o.p(x, -0.06), o.s);
      _drum(canvas, fan, 0.06, 0.06, 15, 20, _concrete, top: _iron);
    }
    final mast = _Iso(o.p(0.27, 0.12), o.s);
    _stroke(canvas, mast.p(0, 0, 15), mast.p(0, 0, 30), _iron, 1.4);
    _oval(canvas, mast.p(0, 0, 25), 7 * o.s, 9 * o.s, _composite);
    _flag(canvas, mast.p(0, 0, 30), owner, t, height: 8);
    return 40;
  }

  double _laserOf(Canvas canvas, _Iso o, Color owner, double t) {
    // A long emitter on a turntable over a composite base, capacitors behind.
    _groundShadow(canvas, o, 0.3, 0.28, 16);
    _frustum(canvas, o, 0.32, 0.3, 0.27, 0.25, 0, 6, _composite, top: _concrete);
    _glow(canvas, o.p(-0.3, 0.28, 3), o.p(0.3, 0.28, 3));
    for (final (x, y) in const [(-0.2, -0.16), (-0.2, 0.16)]) {
      final cell = _Iso(o.p(x, y), o.s);
      _drum(canvas, cell, 0.055, 0.055, 6, 17, _glassBlue, top: _composite);
      _lines(canvas, Path()..addPolygon([cell.p(-0.039, 0.039, 11), cell.p(0.039, 0.039, 11), cell.p(0.039, -0.039, 11)], false), _lamp, 1);
    }
    _drum(canvas, o, 0.15, 0.13, 6, 10, _iron);
    _box(canvas, o, 0.085, 0.085, 8, _composite, z0: 10);
    final back = o.p(-0.14, 0, 18), tip = o.p(0.28, 0, 28);
    _stroke(canvas, back, tip, _composite, 7 * o.s);
    _stroke(canvas, back.translate(0, 2.2 * o.s), tip.translate(0, 2.2 * o.s), _concrete, 2.4 * o.s);
    for (final f in const [0.35, 0.6, 0.85]) {
      final c = Offset.lerp(back, tip, f)!;
      _stroke(canvas, c.translate(1.5 * o.s, -4 * o.s), c.translate(-1.5 * o.s, 4 * o.s), _glassBlue, 2);
    }
    _dot(canvas, tip, 4 * o.s, _iron);
    _dot(canvas, tip, 2.4 * o.s, _lamp);
    _flag(canvas, o.p(0.26, -0.24, 6), owner, t, height: 10);
    return 36;
  }
}
