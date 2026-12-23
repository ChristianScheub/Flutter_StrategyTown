part of 'models.dart';

/// The sailing ships: planked hulls with a raised stern and canvas on yards.
/// Each kind has its own rig. They are drawn anew every frame like all ships,
/// so the fine lines are gathered into few paths.
extension _SailingShips on ModelPainter {
  static const Color _hull = Color(0xFF5F452E);
  static const Color _deck = Color(0xFF93764F);
  static const Color _spar = Color(0xFF3F3022);
  static const Color _canvas = Color(0xFFD3C9AE);

  double _sailingShip(Canvas canvas, UnitType type, Offset g, Color owner, double t) {
    final (len, wid) = switch (type) {
      UnitType.galleon => (0.34, 0.11),
      UnitType.warship => (0.32, 0.095),
      UnitType.fishingBoat => (0.19, 0.08),
      _ => (0.22, 0.065),
    };
    final o = _Iso(g);
    _p.color = const Color(0x55FFFFFF);
    canvas.drawOval(Rect.fromCenter(center: g.translate(-4, 2), width: len * 90, height: 7), _p);
    // Hull, pointed towards +x.
    final bow = o.p(len + 0.09, 0, 4), keel = o.p(len + 0.06, 0, 0);
    final sl = o.p(-len, wid, 4), sr = o.p(-len, -wid, 4);
    final ml = o.p(len * 0.55, wid, 4), mr = o.p(len * 0.55, -wid, 4);
    _fill(canvas, [o.p(-len * 0.92, wid, -1), o.p(len * 0.55, wid * 0.8, -1), keel, bow, ml, sl], _hull);
    _fill(canvas, [o.p(len * 0.55, -wid * 0.8, -1), keel, bow, mr], ModelPainter._shade(_hull, 0.7));
    _fill(canvas, [sl, ml, bow, mr, sr], _deck);
    if (_fine) {
      final wales = Path();
      _segment(wales, o.p(-len * 0.95, wid, 1.6), o.p(len * 0.57, wid, 1.6));
      _segment(wales, o.p(len * 0.57, wid, 1.6), o.p(len + 0.07, 0, 2));
      _lines(canvas, wales, const Color(0xFF39291B), 0.7);
      _stroke(canvas, sl, ml, const Color(0xFFB39A6E), 0.7);
    }

    final big = type == UnitType.warship || type == UnitType.galleon;
    if (big) {
      // Stern castle (two decks on the galleon) and gun ports.
      final castle = _Iso(o.p(-len * 0.76, 0));
      final high = type == UnitType.galleon ? 8.0 : 5.0;
      _box(canvas, castle, len * 0.22, wid * 0.85, high, _hull, z0: 3, top: _deck);
      _door(canvas, castle, wid * 0.85, -len * 0.16, len * 0.16, high - 0.5, high + 1, const Color(0xFFB39A6E));
      final ports = Path();
      for (var i = 0; i < (type == UnitType.galleon ? 6 : 4); i++) {
        final x = -len * 0.5 + i * len * 0.19;
        _segment(ports, o.p(x, wid, 0.2), o.p(x + 0.022, wid, 0.2));
      }
      if (_fine) _lines(canvas, ports, const Color(0xFF15120F), 1.3);
    }
    final spars = Path(), sails = Path();
    _segment(spars, bow, o.p(len + 0.22, 0, 9)); // bowsprit

    final billow = 0.6 * math.sin(t * 1.3);
    var top = 0.0;
    void mast(double x, double h) {
      _segment(spars, o.p(x, 0, 4), o.p(x, 0, 4 + h));
      top = math.max(top, h + 4);
    }

    /// A square sail below the yard at height [z], [half] wide to each side.
    void square(double x, double z, double drop, double half) {
      final a = o.p(x, -half, z), b = o.p(x, half, z);
      final c = o.p(x, half * 0.9, z - drop), d = o.p(x, -half * 0.9, z - drop);
      final belly = Offset(3.5 + billow, 1.5);
      sails
            ..moveTo(a.dx, a.dy)
            ..lineTo(b.dx, b.dy)
            ..quadraticBezierTo((b.dx + c.dx) / 2 + belly.dx, (b.dy + c.dy) / 2 + belly.dy, c.dx, c.dy)
            ..quadraticBezierTo((c.dx + d.dx) / 2 + belly.dx, (c.dy + d.dy) / 2 + belly.dy, d.dx, d.dy)
            ..quadraticBezierTo((d.dx + a.dx) / 2 + belly.dx, (d.dy + a.dy) / 2 + belly.dy, a.dx, a.dy)
            ..close();
      _segment(spars, a, b);
    }

    switch (type) {
      case UnitType.galleon:
        for (final (x, h) in [(-len * 0.45, 20.0), (len * 0.05, 26.0), (len * 0.55, 21.0)]) {
          mast(x, h);
          square(x, 4 + h - 2, h * 0.34, wid * 1.25);
          square(x, 4 + h * 0.54, h * 0.34, wid * 1.5);
        }
      case UnitType.warship:
        for (final (x, h) in [(-len * 0.3, 21.0), (len * 0.4, 18.0)]) {
          mast(x, h);
          square(x, 4 + h - 2, h * 0.62, wid * 1.6);
        }
      case UnitType.fishingBoat:
        // A short mast with a small brown sail; crates and the net.
        mast(len * 0.25, 13);
        square(len * 0.25, 15, 7, wid * 1.3);
        _box(canvas, _Iso(o.p(-len * 0.45, 0)), 0.045, 0.045, 3.5, _SailingShips._spar, z0: 4, top: _deck);
        // The net hanging over the side, its floats along the water.
        final a = o.p(-len * 0.25, wid, 4), b = o.p(len * 0.45, wid, 4);
        final c = o.p(len * 0.35, wid + 0.08, -1), d = o.p(-len * 0.15, wid + 0.08, -1);
        _fill(canvas, [a, b, c, d], const Color(0x668A8268));
        if (_fine) {
          final mesh = Path();
          for (var i = 1; i < 5; i++) {
            _segment(mesh, Offset.lerp(a, b, i / 5)!, Offset.lerp(d, c, (i - 1) / 5)!);
            _segment(mesh, Offset.lerp(a, b, (i - 1) / 5)!, Offset.lerp(d, c, i / 5)!);
          }
          _lines(canvas, mesh, const Color(0xB33A352C), 0.5);
        }
        _stroke(canvas, d, c, const Color(0xFFB39A6E), 0.9);
      default:
        // One slanting yard with a triangular sail.
        mast(0.02, 16);
        final high = o.p(-len * 0.45, 0, 22), low = o.p(len * 0.75, 0, 7), foot = o.p(-len * 0.5, 0, 7);
        sails
              ..moveTo(high.dx, high.dy)
              ..quadraticBezierTo((high.dx + low.dx) / 2 + billow, (high.dy + low.dy) / 2, low.dx, low.dy)
              ..lineTo(foot.dx, foot.dy)
              ..close();
        _segment(spars, high, low);
    }
    _path(canvas, sails, _canvas);
    _lines(canvas, spars, _spar, 1);
    final head = o.p(type == UnitType.galleon ? len * 0.05 : (type == UnitType.warship ? -len * 0.3 : 0.02), 0, top);
    final tip = type == UnitType.fishingBoat ? o.p(len * 0.25, 0, top) : head;
    _fill(canvas, [tip, tip.translate(7, 1.5), tip.translate(0, 3.5)], owner);
    return top + 4;
  }
}
