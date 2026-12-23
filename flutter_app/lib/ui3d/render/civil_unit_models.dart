part of 'models.dart';

/// Workers, the early foot troops, the cannon and the ram, in the same sober
/// style and size as the other land units: men of seven heads in muted cloth,
/// each known by what he carries, the owner's colour only on a band, sash or
/// pennant.
extension _CivilUnitModels on ModelPainter {
  static const Color _linen = Color(0xFF9D917A);
  static const Color _wool = Color(0xFF6E5F49);
  static const Color _moss = Color(0xFF55603F);
  static const Color _rust = Color(0xFF75493A);
  static const Color _navyCloth = Color(0xFF3F4956);
  static const Color _straw = Color(0xFFB59B5E);
  static const Color _ironDark = Color(0xFF4A4F52);
  static const Color _steelLight = Color(0xFF9AA0A3);
  static const Color _bark = Color(0xFF5E4430);
  static const Color _wood = Color(0xFF7D5E3D);

  /// Draws [type] standing on [g]; returns its height.
  double _civilUnit(Canvas canvas, UnitType type, Offset g, Color owner, double t) {
    switch (type) {
      case UnitType.cannon:
        return _fieldCannon(canvas, g, owner);
      case UnitType.ram:
        return _batteringRam(canvas, g, owner);
      case UnitType.soldierTroop:
        _unitShadow(canvas, g, 11);
        for (final d in const [Offset(-6, -2.5), Offset(5, -2), Offset(-1, 2)]) {
          _spearman(canvas, g + d, owner);
        }
        return 23;
      default:
        _unitShadow(canvas, g, 7);
    }
    final sash = _LandUnitModels._cloth(owner);
    // the head of a man standing upright on g
    final head = g.translate(0.3, -15.7);
    switch (type) {
      case UnitType.settler:
        // a pack with a bedroll on his back, a staff in his hand
        _shaded(canvas, [g.translate(-6.6, -13), g.translate(-2, -13.6), g.translate(-1.8, -7.4), g.translate(-6.2, -7)],
            _linen);
        _stroke(canvas, g.translate(-6.8, -14.2), g.translate(-2, -14.8), _rust, 2.4);
        final hand = _soldier(canvas, g, _wool, owner);
        _brim(canvas, head, const Color(0xFF4A3D2C));
        _stroke(canvas, hand.translate(0.6, -6), hand.translate(1.8, 10), _bark, 0.9);
        return 21;
      case UnitType.farmer:
        final hand = _soldier(canvas, g, _linen, owner);
        _stroke(canvas, g.translate(-2, -8), g.translate(2, -8), sash, 1.2);
        _brim(canvas, head, _straw);
        final top = hand.translate(1.4, -10);
        _stroke(canvas, hand.translate(-1, 9), top, _wood, 0.9);
        _stroke(canvas, top.translate(-2, 0.4), top.translate(2.2, -0.2), _ironDark, 0.8);
        for (final dx in [-2.0, 0.1, 2.2]) {
          _stroke(canvas, top.translate(dx, 0), top.translate(dx + 0.4, -4), _ironDark, 0.8);
        }
        return 22;
      case UnitType.lumberjack:
        // a felling axe over the shoulder: drawn first, so it runs behind him
        final blade = g.translate(-6.6, -17.4);
        _stroke(canvas, g.translate(2.6, -9), blade, _wood, 1.1);
        _fill(canvas, [
          blade.translate(0.2, 0.2),
          blade.translate(-0.4, -3.4),
          blade.translate(-3.4, -1.6),
          blade.translate(-1.2, 1.4),
        ], _steelLight);
        _soldier(canvas, g, _moss, owner);
        _brim(canvas, head, const Color(0xFF3F3428), wide: false);
        return 22;
      case UnitType.miner:
        // a pickaxe over the shoulder, behind him like the axe
        final top = g.translate(-6, -17.6);
        _stroke(canvas, g.translate(2.6, -9), top, _wood, 1.1);
        _line
          ..color = _ironDark
          ..strokeWidth = 1.4;
        canvas.drawPath(
            Path()
              ..moveTo(top.dx - 3.4, top.dy + 2.6)
              ..quadraticBezierTo(top.dx - 0.2, top.dy - 1.8, top.dx + 3.6, top.dy - 2.2),
            _line);
        _soldier(canvas, g, const Color(0xFF585552), owner, helmet: const Color(0xFF6E5B38));
        _dot(canvas, head.translate(1.8, -1), 0.8, const Color(0xFFE8D27A));
        return 22;
      case UnitType.commander:
        return _commander(canvas, g, owner, t);
      case UnitType.archer:
        // a quiver at his back, the bow held out, an arrow on the string
        _stroke(canvas, g.translate(-5.4, -7.6), g.translate(-2.8, -14.6), _rust, 2.4);
        for (final dx in [-0.8, 0.6]) {
          _stroke(canvas, g.translate(-2.8 + dx, -14.6), g.translate(-1.8 + dx, -17.6), _linen, 0.7);
        }
        final hand = _soldier(canvas, g, _moss, owner);
        // a hood
        _p.color = const Color(0xFF434C32);
        canvas.drawArc(Rect.fromCircle(center: head.translate(-0.3, 0), radius: 2.2), math.pi * 0.75, math.pi * 1.2,
            true, _p);
        final bow = hand.translate(2.2, -1);
        _line
          ..color = _bark
          ..strokeWidth = 1;
        canvas.drawPath(
            Path()
              ..moveTo(bow.dx - 1.6, bow.dy - 8)
              ..quadraticBezierTo(bow.dx + 4.4, bow.dy, bow.dx - 1.6, bow.dy + 8),
            _line);
        _stroke(canvas, bow.translate(-1.6, -8), bow.translate(-3.6, 0.4), const Color(0x99E8E4D8), 0.35);
        _stroke(canvas, bow.translate(-1.6, 8), bow.translate(-3.6, 0.4), const Color(0x99E8E4D8), 0.35);
        _stroke(canvas, bow.translate(-3.6, 0.4), bow.translate(3.4, -0.6), _wood, 0.6);
        return 21;
      case UnitType.mercenary:
        final hand = _soldier(canvas, g, const Color(0xFF5A4636), owner, helmet: _ironDark);
        _stroke(canvas, hand.translate(0, 0), hand.translate(3.6, -9), _steelLight, 1.3);
        _stroke(canvas, hand.translate(-0.8, -1.4), hand.translate(2, -0.2), _bark, 1);
        // a round shield on the other side
        final shield = g.translate(-4.2, -9.4);
        _dot(canvas, shield, 3.9, _ironDark);
        _dot(canvas, shield, 3.1, _wood);
        _dot(canvas, shield, 1.1, _steelLight);
        return 21;
      case UnitType.musketeer:
        // the skirt of a long coat
        _shaded(canvas, [g.translate(-2.4, -8.6), g.translate(2.4, -8.6), g.translate(3.4, -4), g.translate(-3.6, -4)],
            _navyCloth);
        final hand = _soldier(canvas, g, _navyCloth, owner);
        _stroke(canvas, g.translate(-1.6, -13.4), g.translate(1.6, -8.4), sash, 1.2);
        _fill(canvas, [head.translate(-3.2, -0.8), head.translate(3.2, -0.8), head.translate(0, -3.6)],
            const Color(0xFF25231F));
        _stroke(canvas, hand.translate(-2.6, 4), hand.translate(0.2, -1.4), _wood, 1.7);
        _stroke(canvas, hand.translate(0.2, -1.4), hand.translate(3.4, -11), _ironDark, 1);
        return 22;
      case UnitType.paratrooper:
        // the canopy still over him
        final c = g.translate(-3, -25);
        for (final dx in [-7.0, -2.5, 2.5, 7.0]) {
          _stroke(canvas, c.translate(dx, 0), g.translate(-1, -13), const Color(0x99302E28), 0.35);
        }
        _p.color = const Color(0xFF8A8A6E);
        canvas.drawArc(Rect.fromCenter(center: c, width: 15, height: 10), math.pi, math.pi, true, _p);
        for (final w in [9.0, 3.5]) {
          _line
            ..color = const Color(0xFF6C6C54)
            ..strokeWidth = 0.5;
          canvas.drawArc(Rect.fromCenter(center: c, width: w, height: 10), math.pi, math.pi, false, _line);
        }
        final hand = _soldier(canvas, g, _moss, owner, helmet: const Color(0xFF474F38));
        _rifle(canvas, hand, length: 8);
        return 31;
      default:
        // the architect: a long coat, a rolled plan under his arm and an
        // open sheet in his hand
        _shaded(canvas, [g.translate(-2.4, -8.6), g.translate(2.4, -8.6), g.translate(3.2, -3.6), g.translate(-3.4, -3.6)],
            _wool);
        final hand = _soldier(canvas, g, _wool, owner);
        _brim(canvas, head, const Color(0xFF38332D), wide: false);
        _stroke(canvas, g.translate(-6, -9.4), g.translate(-0.6, -12), const Color(0xFFCFC7B0), 2);
        _fill(canvas, [
          hand.translate(-0.4, -4.4),
          hand.translate(5, -3.4),
          hand.translate(5, 1.6),
          hand.translate(-0.4, 0.6),
        ], const Color(0xFFD8D2BD));
        for (final dy in [-2.6, -0.8]) {
          _stroke(canvas, hand.translate(0.6, dy), hand.translate(4, dy + 0.6), const Color(0xFF4E6478), 0.5);
        }
        return 21;
    }
  }

  /// A hat with a brim.
  void _brim(Canvas canvas, Offset head, Color c, {bool wide = true}) {
    final w = wide ? 3.6 : 2.6;
    _stroke(canvas, head.translate(-w, -0.9), head.translate(w, -0.9), ModelPainter._shade(c, 0.85), 0.9);
    _fill(canvas, [head.translate(-1.9, -1.1), head.translate(1.9, -1.1), head.translate(1.3, -3.2),
      head.translate(-1.3, -3.2)], c);
  }

  /// A man of the foot troop: helmet, spear upright.
  void _spearman(Canvas canvas, Offset g, Color owner) {
    final hand = _soldier(canvas, g, _rust, owner, helmet: _steelLight);
    final tip = hand.translate(1.2, -12);
    _stroke(canvas, hand.translate(-0.6, 9.4), tip, _wood, 0.8);
    _fill(canvas, [tip.translate(-1, 0), tip.translate(1.1, 0.1), tip.translate(0.3, -3.2)], _steelLight);
  }

  /// An officer in cuirass and cloak beside the owner's waving banner.
  double _commander(Canvas canvas, Offset g, Color owner, double t) {
    final sash = _LandUnitModels._cloth(owner);
    _stroke(canvas, g.translate(-6.4, -0.6), g.translate(-6.4, -29), _bark, 1);
    _dot(canvas, g.translate(-6.4, -29.4), 1, _LandUnitModels._bronze);
    _officerFlag(canvas, g.translate(-6.4, -28), owner, t);
    _shaded(canvas, [g.translate(-4.6, -13.4), g.translate(-0.4, -13.8), g.translate(-1, -5), g.translate(-5.6, -4.4)],
        sash);
    final hand = _soldier(canvas, g, _navyCloth, owner, helmet: _steelLight);
    _shaded(canvas, [g.translate(-1.9, -13.2), g.translate(2.3, -13.2), g.translate(1.9, -8.6), g.translate(-1.5, -8.6)],
        _steelLight);
    // a short plume on the crown of the helmet
    _stroke(canvas, g.translate(0.2, -17.7), g.translate(-0.5, -18.6), _LandUnitModels._iron, 1.6);
    _dot(canvas, g.translate(-0.7, -18.9), 0.9, _rust);
    _stroke(canvas, hand, hand.translate(4.4, -4.6), _steelLight, 1.1);
    return 31;
  }

  /// The cloth of the commander's banner (it moves, the rest stands still).
  void _officerFlag(Canvas canvas, Offset top, Color owner, double t) {
    if (_recording(canvas, t, (c, t) => _officerFlag(c, top, owner, t))) return;
    final wave = math.sin(t * 4) * 0.9;
    _fill(canvas, [
      top,
      top.translate(8.4, 0.8 + wave),
      top.translate(6.4, 3.4 + wave),
      top.translate(8.4, 6.2 + wave),
      top.translate(0, 6),
    ], _LandUnitModels._cloth(owner));
  }

  /// A spoked wooden wheel with an iron tyre.
  void _cartWheel(Canvas canvas, Offset c, double r) {
    _line
      ..color = const Color(0xFF332C24)
      ..strokeWidth = 1.2;
    canvas.drawCircle(c, r, _line);
    if (_far) return;
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 4 + 0.2;
      final d = Offset(math.cos(a), math.sin(a)) * r;
      _stroke(canvas, c - d, c + d, _wood, 0.8);
    }
    _dot(canvas, c, r * 0.3, _bark);
  }

  /// A bronze barrel on a wooden carriage with its trail, shot beside it.
  double _fieldCannon(Canvas canvas, Offset g, Color owner) {
    _unitShadow(canvas, g, 11);
    final o = _Iso(g.translate(0, -1));
    _cartWheel(canvas, o.p(0.02, -0.11, 4), 4.2);
    _stroke(canvas, o.p(0.02, 0, 5), o.p(-0.27, 0.02, 0.6), _bark, 2.4);
    _tube(canvas, o.p(-0.1, 0, 7), o.p(0.26, 0, 10), 3.6, const Color(0xFF6E5A34));
    _tube(canvas, o.p(0.23, 0, 9.75), o.p(0.27, 0, 10.1), 4.6, const Color(0xFF6E5A34));
    _dot(canvas, o.p(-0.11, 0, 7), 2.2, const Color(0xFF5A4A2C));
    _dot(canvas, o.p(0.275, 0, 10.1), 1.1, const Color(0xFF1E1C18));
    _stroke(canvas, o.p(0.0, 0, 3.6), o.p(0.06, 0, 8.4), _wood, 2.6);
    _cartWheel(canvas, o.p(0.02, 0.12, 4), 4.4);
    for (final (x, y) in const [(0.18, 0.03), (0.23, 0.0), (0.21, 0.07)]) {
      _dot(canvas, o.p(x, y, 1), 1.4, const Color(0xFF34373A));
    }
    _pennon(canvas, o.p(-0.25, 0.03, 1), 13, owner);
    return 17;
  }

  /// A timber shed on wheels, roofed with hides, the iron-headed beam out in
  /// front.
  double _batteringRam(Canvas canvas, Offset g, Color owner) {
    _unitShadow(canvas, g, 12);
    final o = _Iso(g.translate(0, -1));
    for (final x in [-0.13, 0.11]) {
      _cartWheel(canvas, o.p(x, -0.1, 3), 3);
    }
    _prism(canvas, o, const [(-0.19, 3), (-0.19, 5), (0.15, 5), (0.15, 3)], -0.09, 0.09, _bark);
    for (final x in [-0.16, 0.12]) {
      _stroke(canvas, o.p(x, -0.08, 5), o.p(x, -0.08, 11), _bark, 1.4);
    }
    _tube(canvas, o.p(-0.14, 0, 6.6), o.p(0.3, 0, 6.6), 3, _wood);
    _tube(canvas, o.p(0.28, 0, 6.6), o.p(0.34, 0, 6.6), 3.8, _ironDark);
    for (final x in [-0.16, 0.12]) {
      _stroke(canvas, o.p(x, 0.08, 5), o.p(x, 0.08, 11), _bark, 1.4);
    }
    // the roof: two slopes of hide over the frame
    const hide = Color(0xFF7A6248);
    _fill(canvas, [o.p(-0.19, -0.1, 11), o.p(0.15, -0.1, 11), o.p(0.15, 0, 17), o.p(-0.19, 0, 17)],
        ModelPainter._shade(hide, 0.8));
    _fill(canvas, [o.p(0.15, -0.1, 11), o.p(0.15, 0.1, 11), o.p(0.15, 0, 17)], ModelPainter._shade(hide, 0.62));
    _shaded(canvas, [o.p(-0.19, 0.11, 10.4), o.p(0.15, 0.11, 10.4), o.p(0.15, 0, 17), o.p(-0.19, 0, 17)], hide);
    for (final x in [-0.1, -0.01, 0.08]) {
      _stroke(canvas, o.p(x, 0.11, 10.6), o.p(x, 0, 16.8), ModelPainter._shade(hide, 0.68), 0.5);
    }
    _stroke(canvas, o.p(-0.19, 0, 17), o.p(0.15, 0, 17), _bark, 1.1);
    for (final x in [-0.13, 0.11]) {
      _cartWheel(canvas, o.p(x, 0.11, 3), 3.2);
    }
    _pennon(canvas, o.p(-0.19, 0, 17), 8, owner);
    return 23;
  }
}
