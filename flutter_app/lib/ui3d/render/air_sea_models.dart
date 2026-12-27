part of 'models.dart';

/// The planes and the small warships, each with an outline of its own, in the
/// sober style of the land units: muted paint and the owner's colour only on a
/// fin, roundel or pennant. They fly and sail towards +x (down right).
extension _AirSeaModels on ModelPainter {
  static const Color _olive = Color(0xFF5E6448);
  static const Color _silver = Color(0xFFA9AFB2);
  static const Color _airGrey = Color(0xFF828C92);
  static const Color _slate = Color(0xFF555E66);
  static const Color _black = Color(0xFF2C3034);
  static const Color _white = Color(0xFFD5D8D6);
  static const Color _navy = Color(0xFF737C82);
  static const Color _deck = Color(0xFF9AA0A0);
  static const Color _oak = Color(0xFF6B4A30);
  static const Color _glass = Color(0xFF34505E);

  // Aircraft -------------------------------------------------------------------

  /// Draws the plane [type] [lift] pixels above [g]; returns its height.
  double _plane(Canvas canvas, UnitType type, Offset g, double lift, Color owner, double t, double heading) {
    final o = _Iso(g.translate(0, -lift), 1, heading);
    if (lift > 0) {
      // soft and round: a sharp shape behind a plane reads as a part of it
      final (l, s) = _planeShadow(type);
      _p
        ..style = PaintingStyle.fill
        ..color = const Color(0x1C000000);
      canvas.drawOval(
          Rect.fromCenter(center: g.translate(lift * 0.5, 0), width: (l + s) * 30, height: (l + s) * 11), _p);
    }
    switch (type) {
      case UnitType.scoutPlane:
        _scoutPlane(canvas, o, owner, t);
      case UnitType.fighter:
        _propFighter(canvas, o, owner, t);
      case UnitType.jetFighter:
        _jetFighter(canvas, o, owner, t);
      case UnitType.strikeFighter:
        _strikeFighter(canvas, o, owner, t);
      case UnitType.stealthFighter:
        _stealthFighter(canvas, o, owner);
      case UnitType.bomber:
        _propBomber(canvas, o, owner, t);
      case UnitType.jetBomber:
        _jetBomber(canvas, o, owner);
      case UnitType.heavyBomber:
        _heavyBomber(canvas, o, owner, t);
      case UnitType.stealthBomber:
        _flyingWing(canvas, o, owner);
      case UnitType.patrolBomber:
        _flyingBoat(canvas, o, owner, t);
      case UnitType.transportPlane:
        _transport(canvas, o, owner, t);
      case UnitType.awacs:
        _awacsPlane(canvas, o, owner);
      case UnitType.reconDrone:
        _reconDrone(canvas, o, owner, t);
      case UnitType.combatDrone:
        _combatDrone(canvas, o, owner);
      default:
        _swarm(canvas, o, owner, t);
    }
    return lift + 8;
  }

  /// Half length and half span of the shadow of [type].
  static (double, double) _planeShadow(UnitType type) => switch (type) {
        UnitType.heavyBomber || UnitType.transportPlane => (0.48, 0.48),
        UnitType.stealthBomber => (0.28, 0.5),
        UnitType.bomber || UnitType.jetBomber || UnitType.patrolBomber || UnitType.awacs => (0.4, 0.48),
        UnitType.reconDrone => (0.2, 0.45),
        UnitType.droneSwarm => (0.15, 0.15),
        _ => (0.3, 0.3),
      };

  /// A wing or tailplane: [half] is its outline (x, y) on one side. With
  /// [far] the side away from the viewer is drawn, else the near one.
  void _wing(Canvas canvas, _Iso o, List<(double, double)> half, double z, Color c, {required bool far}) {
    final m = (far ? -1.0 : 1.0) * o.nearSide;
    _fill(canvas, [for (final (x, y) in half) o.p(x, m * y, z - 1)], ModelPainter._shade(c, 0.55));
    final top = [for (final (x, y) in half) o.p(x, m * y, z)];
    _fill(canvas, top, ModelPainter._shade(c, far ? 0.94 : 1.08));
    _stroke(canvas, top[0], top[1], ModelPainter._shade(c, 1.35), 0.5);
  }

  /// A round body from tail to nose with the light on top.
  void _fuselage(Canvas canvas, _Iso o, double tail, double nose, double z, double w, Color c, {double? canopy}) {
    final a = o.p(tail, 0, z), b = o.p(nose, 0, z);
    final mid = Offset.lerp(a, b, 0.3)!;
    _stroke(canvas, a, mid, ModelPainter._shade(c, 0.82), w * 0.55);
    _stroke(canvas, mid, b, ModelPainter._shade(c, 0.86), w);
    _stroke(canvas, mid.translate(0, -w * 0.22), b.translate(0, -w * 0.22), ModelPainter._shade(c, 1.2), w * 0.32);
    if (canopy != null) {
      _stroke(canvas, o.p(canopy, 0, z + w * 0.42), o.p(canopy + 0.07, 0, z + w * 0.42), _glass, w * 0.55);
    }
  }

  /// An upright fin at the tail, its tip in the owner's colour.
  void _fin(Canvas canvas, _Iso o, double x, double y, double z, double h, Color c, Color owner) {
    _fill(canvas, [o.p(x, y, z), o.p(x + 0.11, y, z), o.p(x + 0.02, y, z + h), o.p(x - 0.04, y, z + h)],
        ModelPainter._shade(c, 0.85));
    _fill(canvas, [
      o.p(x - 0.025, y, z + h * 0.65),
      o.p(x + 0.05, y, z + h * 0.65),
      o.p(x + 0.02, y, z + h),
      o.p(x - 0.04, y, z + h),
    ], _LandUnitModels._cloth(owner));
  }

  void _roundel(Canvas canvas, _Iso o, double x, double y, double z, Color owner) {
    final c = o.p(x, y, z + 0.3);
    _dot(canvas, c, 1.5, _white);
    _dot(canvas, c, 1, _LandUnitModels._cloth(owner));
  }

  /// A turning propeller: a faint disc and a blade.
  void _prop(Canvas canvas, Offset c, double r, double t) {
    _p
      ..style = PaintingStyle.fill
      ..color = const Color(0x33E8ECEF);
    canvas.drawOval(Rect.fromCenter(center: c, width: r, height: r * 2), _p);
    final a = (t * 14) % math.pi;
    final d = Offset(math.sin(a) * r * 0.45, math.cos(a) * r);
    _stroke(canvas, c - d, c + d, const Color(0x99404448), 0.7);
    _dot(canvas, c, 0.8, _black);
  }

  /// High parasol wing on struts, fixed wheels: slow and light.
  void _scoutPlane(Canvas canvas, _Iso o, Color owner, double t) {
    const c = Color(0xFF8A805C);
    const half = [(0.1, 0.02), (0.1, 0.36), (0.01, 0.36), (-0.02, 0.02)];
    for (final y in [-0.06, 0.06]) {
      _stroke(canvas, o.p(0.04, y * 0.6, -2), o.p(0.06, y * 1.5, -6), _black, 0.7);
      _dot(canvas, o.p(0.06, y * 1.5, -6), 1.3, _black);
    }
    _fuselage(canvas, o, -0.28, 0.2, 0, 3.6, c);
    _wing(canvas, o, const [(-0.2, 0.01), (-0.24, 0.13), (-0.3, 0.13), (-0.29, 0.01)], 0, c, far: true);
    _wing(canvas, o, const [(-0.2, 0.01), (-0.24, 0.13), (-0.3, 0.13), (-0.29, 0.01)], 0, c, far: false);
    _fin(canvas, o, -0.3, 0, 0, 6, c, owner);
    for (final y in [-0.18, 0.18]) {
      _stroke(canvas, o.p(0.04, y, 5), o.p(0.04, y * 0.1, 0), _black, 0.5);
    }
    _wing(canvas, o, half, 5, c, far: true);
    _wing(canvas, o, half, 5, c, far: false);
    _roundel(canvas, o, 0.05, 0.27, 5, owner);
    _prop(canvas, o.p(0.23, 0, 0), 4, t);
  }

  /// Low rounded wings and a long nose with a propeller.
  void _propFighter(Canvas canvas, _Iso o, Color owner, double t) {
    const half = [(0.11, 0.02), (0.07, 0.24), (0.02, 0.34), (-0.05, 0.32), (-0.09, 0.02)];
    const tail = [(-0.2, 0.01), (-0.24, 0.14), (-0.29, 0.12), (-0.29, 0.01)];
    _wing(canvas, o, half, -1, _olive, far: true);
    _wing(canvas, o, tail, 0, _olive, far: true);
    _roundel(canvas, o, 0.01, -0.22, -1, owner);
    _fuselage(canvas, o, -0.3, 0.26, 0, 4.4, _olive, canopy: -0.06);
    _wing(canvas, o, half, -1, _olive, far: false);
    _wing(canvas, o, tail, 0, _olive, far: false);
    _roundel(canvas, o, 0.01, 0.22, -1, owner);
    _fin(canvas, o, -0.31, 0, 1, 6.5, _olive, owner);
    _dot(canvas, o.p(0.27, 0, 0), 2, _LandUnitModels._gunMetal);
    _prop(canvas, o.p(0.3, 0, 0), 5.5, t);
  }

  /// Swept wings, a pointed nose, one glowing exhaust.
  void _jetFighter(Canvas canvas, _Iso o, Color owner, double t) {
    const half = [(0.09, 0.02), (-0.14, 0.33), (-0.2, 0.33), (-0.12, 0.02)];
    const tail = [(-0.2, 0.01), (-0.33, 0.16), (-0.37, 0.15), (-0.31, 0.01)];
    _wing(canvas, o, half, 0, _silver, far: true);
    _wing(canvas, o, tail, 0, _silver, far: true);
    _exhaust(canvas, o, -0.33, 0, 0, t);
    _fuselage(canvas, o, -0.33, 0.3, 0, 4, _silver, canopy: 0.07);
    _stroke(canvas, o.p(0.28, 0, 0), o.p(0.4, 0, 0), _LandUnitModels._gunMetal, 1.1);
    _wing(canvas, o, half, 0, _silver, far: false);
    _wing(canvas, o, tail, 0, _silver, far: false);
    _roundel(canvas, o, -0.11, 0.2, 0, owner);
    _fin(canvas, o, -0.33, 0, 1, 8, _silver, owner);
  }

  void _exhaust(Canvas canvas, _Iso o, double x, double y, double z, double t) {
    final k = 0.05 + 0.02 * math.sin(t * 22);
    _stroke(canvas, o.p(x, y, z), o.p(x - k, y, z), const Color(0xCCE8934A), 2.2);
  }

  /// A broad delta with bombs under it and two fins.
  void _strikeFighter(Canvas canvas, _Iso o, Color owner, double t) {
    const half = [(0.16, 0.03), (-0.2, 0.34), (-0.26, 0.32), (-0.25, 0.03)];
    _wing(canvas, o, half, 0, _slate, far: true);
    for (final y in [-0.22, -0.13]) {
      _stroke(canvas, o.p(-0.17, y, -3), o.p(-0.06, y, -3), _black, 2);
    }
    for (final y in [-0.045, 0.045]) {
      _exhaust(canvas, o, -0.31, y, 0, t);
    }
    _fin(canvas, o, -0.29, -0.07, 1, 7, _slate, owner);
    _fuselage(canvas, o, -0.31, 0.33, 0, 5, _slate, canopy: 0.1);
    _wing(canvas, o, half, 0, _slate, far: false);
    for (final y in [0.13, 0.22]) {
      _stroke(canvas, o.p(-0.17, y, -3), o.p(-0.06, y, -3), _black, 2);
      _dot(canvas, o.p(-0.055, y, -3), 0.8, const Color(0xFFB9A85A));
    }
    _roundel(canvas, o, -0.16, 0.2, 0, owner);
    _fin(canvas, o, -0.29, 0.07, 1, 7, _slate, owner);
  }

  /// A faceted diamond in dark paint with two canted fins.
  void _stealthFighter(Canvas canvas, _Iso o, Color owner) {
    Offset p(double x, double y, [double z = 0]) => o.p(x, y, z);
    _fill(canvas, [p(0.4, 0), p(0.08, -0.08), p(-0.14, -0.33), p(-0.2, -0.3), p(-0.17, -0.1), p(-0.33, -0.17), p(-0.3, 0)],
        ModelPainter._shade(_black, 1.25));
    _fill(canvas, [p(0.4, 0), p(0.08, 0.08), p(-0.14, 0.33), p(-0.2, 0.3), p(-0.17, 0.1), p(-0.33, 0.17), p(-0.3, 0)],
        ModelPainter._shade(_black, 1.55));
    // (dark on a dark sea: the owner's colour along the leading edges)
    for (final m in const [-1.0, 1.0]) {
      _stroke(canvas, p(0.4, 0), p(-0.14, 0.33 * m), ModelPainter.edgeColor(owner), 1.5);
    }
    _fill(canvas, [p(0.4, 0), p(0.02, -0.06, 2.5), p(-0.28, 0, 1), p(0.02, 0.06, 2.5)], ModelPainter._shade(_black, 1.9));
    _stroke(canvas, p(0.08, 0, 3), p(0.18, 0, 2), const Color(0xFF8A7A45), 2);
    _fin(canvas, o, -0.27, -0.09, 1, 6, ModelPainter._shade(_black, 1.4), owner);
    _fin(canvas, o, -0.27, 0.09, 1, 6, ModelPainter._shade(_black, 1.4), owner);
    _roundel(canvas, o, -0.1, 0.19, 0, owner);
  }

  void _engine(Canvas canvas, _Iso o, double x, double y, double z, Color c) {
    _stroke(canvas, o.p(x - 0.08, y, z), o.p(x + 0.06, y, z), ModelPainter._shade(c, 0.75), 3.2);
    _dot(canvas, o.p(x + 0.065, y, z), 1.3, _LandUnitModels._gunMetal);
  }

  /// Two piston engines, straight wings, a glazed nose.
  void _propBomber(Canvas canvas, _Iso o, Color owner, double t) {
    const half = [(0.12, 0.03), (0.05, 0.48), (-0.04, 0.48), (-0.1, 0.03)];
    const tail = [(-0.3, 0.01), (-0.34, 0.2), (-0.41, 0.2), (-0.4, 0.01)];
    _wing(canvas, o, half, 0, _olive, far: true);
    _engine(canvas, o, 0.1, -0.17, -1, _olive);
    _prop(canvas, o.p(0.18, -0.17, -1), 4.5, t);
    _roundel(canvas, o, 0.0, -0.34, 0, owner);
    _wing(canvas, o, tail, 1, _olive, far: true);
    _fin(canvas, o, -0.4, -0.19, 1, 5.5, _olive, owner);
    _fuselage(canvas, o, -0.4, 0.34, 0, 5.4, _olive, canopy: 0.12);
    _dot(canvas, o.p(0.35, 0, 0), 2, _glass);
    _wing(canvas, o, half, 0, _olive, far: false);
    _engine(canvas, o, 0.1, 0.17, -1, _olive);
    _prop(canvas, o.p(0.18, 0.17, -1), 4.5, t);
    _roundel(canvas, o, 0.0, 0.34, 0, owner);
    _wing(canvas, o, tail, 1, _olive, far: false);
    _fin(canvas, o, -0.4, 0.19, 1, 5.5, _olive, owner);
  }

  /// Long thin swept wings with podded engines.
  void _jetBomber(Canvas canvas, _Iso o, Color owner) {
    const half = [(0.1, 0.02), (-0.24, 0.5), (-0.3, 0.5), (-0.1, 0.02)];
    const tail = [(-0.28, 0.01), (-0.43, 0.19), (-0.47, 0.18), (-0.4, 0.01)];
    _engine(canvas, o, -0.04, -0.19, -2, _airGrey);
    _wing(canvas, o, half, 0, _airGrey, far: true);
    _wing(canvas, o, tail, 0, _airGrey, far: true);
    _fuselage(canvas, o, -0.44, 0.45, 0, 4.4, _airGrey, canopy: 0.27);
    _wing(canvas, o, half, 0, _airGrey, far: false);
    _engine(canvas, o, -0.04, 0.19, -2.5, _airGrey);
    _roundel(canvas, o, -0.19, 0.34, 0, owner);
    _wing(canvas, o, tail, 0, _airGrey, far: false);
    _fin(canvas, o, -0.43, 0, 1, 9, _airGrey, owner);
  }

  /// Huge: a very wide wing with four engines and twin fins.
  void _heavyBomber(Canvas canvas, _Iso o, Color owner, double t) {
    const half = [(0.14, 0.04), (0.03, 0.54), (-0.06, 0.54), (-0.14, 0.04)];
    const tail = [(-0.34, 0.02), (-0.38, 0.25), (-0.47, 0.25), (-0.46, 0.02)];
    const c = Color(0xFF4A5046);
    _wing(canvas, o, half, 0, c, far: true);
    for (final y in [-0.33, -0.17]) {
      _engine(canvas, o, 0.1, y, -1, c);
      _prop(canvas, o.p(0.18, y, -1), 4, t);
    }
    _wing(canvas, o, tail, 1, c, far: true);
    _fin(canvas, o, -0.46, -0.24, 1, 7, c, owner);
    _fuselage(canvas, o, -0.48, 0.44, 0, 6.4, c, canopy: 0.24);
    _dot(canvas, o.p(0.45, 0, 0), 2.4, _glass);
    _dot(canvas, o.p(-0.05, 0, 4), 2, _LandUnitModels._gunMetal);
    _wing(canvas, o, half, 0, c, far: false);
    for (final y in [0.17, 0.33]) {
      _engine(canvas, o, 0.1, y, -1, c);
      _prop(canvas, o.p(0.18, y, -1), 4, t);
    }
    _roundel(canvas, o, -0.01, 0.42, 0, owner);
    _wing(canvas, o, tail, 1, c, far: false);
    _fin(canvas, o, -0.46, 0.24, 1, 7, c, owner);
  }

  /// A flat tailless wing with a saw-tooth back edge. Drawn mirrored about the
  /// flight axis on the screen (not in the map's projection, in which the far
  /// half stands up like a fin).
  void _flyingWing(Canvas canvas, _Iso o, Color owner) {
    final centre = o.p(0, 0);
    final ahead = o.ahead, across = o.across;
    Offset p(double a, double b) => centre + (ahead * a + across * b) * 0.85;
    List<Offset> half(double m) => [
          p(12, 0),
          p(-4, m * 19),
          p(-7.5, m * 17.5),
          p(-3.5, m * 11),
          p(-9, m * 7),
          p(-5.5, m * 3.5),
          p(-10, 0),
        ];
    for (final m in [-1.0, 1.0]) {
      _fill(canvas, half(m), ModelPainter._shade(_black, m < 0 ? 1.5 : 1.3));
      _stroke(canvas, p(12, 0), p(-4, m * 19), ModelPainter.edgeColor(owner), 1.5);
    }
    _fill(canvas, [p(11, 0), p(1, -3.4), p(-9, 0), p(1, 3.4)], ModelPainter._shade(_black, 1.75));
    _stroke(canvas, p(6.5, -1.6), p(6.5, 1.6), _glass, 1.8);
    for (final m in [-1.0, 1.0]) {
      _stroke(canvas, p(0.5, m * 5), p(-3.5, m * 5), ModelPainter._shade(_black, 0.6), 1.6);
    }
    final mark = p(-3, 11.5);
    _dot(canvas, mark, 1.5, _white);
    _dot(canvas, mark, 1, _LandUnitModels._cloth(owner));
  }

  /// A patrol flying boat: deep white hull, high wing with floats, tail boom.
  void _flyingBoat(Canvas canvas, _Iso o, Color owner, double t) {
    const half = [(0.1, 0.02), (0.07, 0.48), (-0.03, 0.48), (-0.09, 0.02)];
    const c = Color(0xFF7E8E96);
    _fuselage(canvas, o, -0.42, 0.3, -3, 5.6, _white);
    _stroke(canvas, o.p(-0.26, 0, -5.5), o.p(0.27, 0, -5.5), _slate, 2);
    _stroke(canvas, o.p(-0.4, 0, -2), o.p(-0.52, 0, -1), _slate, 1);
    _stroke(canvas, o.p(0.16, 0, -0.4), o.p(0.23, 0, -0.6), _glass, 2.6);
    _fin(canvas, o, -0.42, 0, -1, 9, c, owner);
    _stroke(canvas, o.p(0, 0, -1), o.p(0, 0, 4), _black, 1.6);
    for (final m in [-1.0, 1.0]) {
      final y = m * 0.36;
      _stroke(canvas, o.p(0.02, y, 4), o.p(0.02, y, -4), _black, 0.6);
      _stroke(canvas, o.p(-0.03, y, -4.5), o.p(0.09, y, -4.5), _white, 2.2);
      _wing(canvas, o, half, 4, c, far: m < 0);
      _engine(canvas, o, 0.1, m * 0.15, 4, c);
      _prop(canvas, o.p(0.18, m * 0.15, 4), 4, t);
    }
    _roundel(canvas, o, 0.02, 0.38, 4, owner);
  }

  /// A fat hold under a high wing, four propellers, a tall tail.
  void _transport(Canvas canvas, _Iso o, Color owner, double t) {
    const half = [(0.1, 0.04), (0.05, 0.52), (-0.04, 0.52), (-0.1, 0.04)];
    const tail = [(-0.36, 0.02), (-0.42, 0.24), (-0.5, 0.24), (-0.47, 0.02)];
    const c = Color(0xFF7D8268);
    _wing(canvas, o, tail, 3, c, far: true);
    _fuselage(canvas, o, -0.48, 0.38, 0, 8, c);
    _stroke(canvas, o.p(0.34, 0, 2.2), o.p(0.4, 0, 1.6), _glass, 2.6);
    _wing(canvas, o, half, 5, c, far: true);
    _wing(canvas, o, half, 5, c, far: false);
    for (final y in [-0.34, -0.18, 0.18, 0.34]) {
      _engine(canvas, o, 0.09, y, 4, c);
      _prop(canvas, o.p(0.17, y, 4), 4, t);
    }
    _roundel(canvas, o, 0.01, 0.42, 5, owner);
    _wing(canvas, o, tail, 3, c, far: false);
    _fin(canvas, o, -0.48, 0, 3, 11, c, owner);
  }

  /// An airliner that carries a big radar dish on two struts.
  void _awacsPlane(Canvas canvas, _Iso o, Color owner) {
    const half = [(0.08, 0.02), (-0.2, 0.46), (-0.27, 0.46), (-0.11, 0.02)];
    const tail = [(-0.28, 0.01), (-0.42, 0.18), (-0.46, 0.17), (-0.4, 0.01)];
    _engine(canvas, o, -0.03, -0.17, -2, _white);
    _wing(canvas, o, half, 0, _airGrey, far: true);
    _wing(canvas, o, tail, 0, _airGrey, far: true);
    _fuselage(canvas, o, -0.44, 0.42, 0, 5.2, _white, canopy: 0.27);
    _wing(canvas, o, half, 0, _airGrey, far: false);
    _engine(canvas, o, -0.03, 0.17, -2.5, _white);
    _roundel(canvas, o, -0.17, 0.33, 0, owner);
    _wing(canvas, o, tail, 0, _airGrey, far: false);
    _fin(canvas, o, -0.43, 0, 1, 8, _white, owner);
    for (final x in [-0.14, -0.04]) {
      _stroke(canvas, o.p(x, 0, 1), o.p(x, 0, 8), _black, 1);
    }
    final dish = o.p(-0.09, 0, 9);
    _p
      ..style = PaintingStyle.fill
      ..color = _black;
    canvas.drawOval(Rect.fromCenter(center: dish.translate(0, 1.2), width: 17, height: 7), _p);
    _p.color = _slate;
    canvas.drawOval(Rect.fromCenter(center: dish, width: 17, height: 7), _p);
    _stroke(canvas, dish.translate(-7, -1), dish.translate(7, 1), _white, 1.4);
  }

  /// Very long slender wings, a bulbous nose, a V tail, a pusher propeller.
  void _reconDrone(Canvas canvas, _Iso o, Color owner, double t) {
    const half = [(0.05, 0.02), (0.0, 0.5), (-0.035, 0.5), (-0.05, 0.02)];
    _wing(canvas, o, half, 0, _white, far: true);
    _prop(canvas, o.p(-0.27, 0, 0), 3.5, t);
    _fuselage(canvas, o, -0.25, 0.16, 0, 2.6, _white);
    _dot(canvas, o.p(0.16, 0, 0.4), 2.4, _white);
    _dot(canvas, o.p(0.14, 0, -2.4), 1.3, _black);
    _wing(canvas, o, half, 0, _white, far: false);
    _fill(canvas, [o.p(-0.18, 0, 0), o.p(-0.28, -0.13, 6), o.p(-0.31, -0.13, 6), o.p(-0.25, 0, 0)],
        ModelPainter._shade(_white, 0.8));
    _fill(canvas, [o.p(-0.18, 0, 0), o.p(-0.28, 0.13, 6), o.p(-0.31, 0.13, 6), o.p(-0.25, 0, 0)],
        _LandUnitModels._cloth(owner));
  }

  /// A slim dark body with long straight wings, a V tail and two missiles
  /// slung under each wing.
  void _combatDrone(Canvas canvas, _Iso o, Color owner) {
    const half = [(0.06, 0.02), (0.01, 0.4), (-0.05, 0.4), (-0.07, 0.02)];
    void missiles(double m) {
      for (final y in [0.14, 0.25]) {
        _stroke(canvas, o.p(-0.08, m * y, -3), o.p(0.07, m * y, -3), _white, 1.2);
        _dot(canvas, o.p(0.075, m * y, -3), 0.8, const Color(0xFF8E3B32));
      }
    }

    void tail(double m, Color c) => _fill(
        canvas, [o.p(-0.2, 0, 0), o.p(-0.31, m * 0.15, 6.5), o.p(-0.36, m * 0.15, 6.5), o.p(-0.29, 0, 0)], c);

    // (the owner's colour along the leading edge, as on the stealth planes)
    void edge(double m) => _stroke(
        canvas, o.p(half[0].$1, m * half[0].$2), o.p(half[1].$1, m * half[1].$2), ModelPainter.edgeColor(owner), 1.3);

    missiles(-1);
    _wing(canvas, o, half, 0, _slate, far: true);
    edge(-1);
    tail(-1, ModelPainter._shade(_slate, 0.8));
    _fuselage(canvas, o, -0.3, 0.22, 0, 2.8, _slate);
    _dot(canvas, o.p(0.2, 0, 0.6), 2.3, ModelPainter._shade(_slate, 1.1));
    _dot(canvas, o.p(0.16, 0, -2.2), 1.2, _black);
    _wing(canvas, o, half, 0, _slate, far: false);
    edge(1);
    missiles(1);
    tail(1, ModelPainter._shade(_slate, 1.1));
    _roundel(canvas, o, -0.02, 0.33, 0, owner);
  }

  /// Five small four-rotor drones.
  void _swarm(Canvas canvas, _Iso o, Color owner, double t) {
    const spots = [(-0.2, -0.15, 3.0), (0.05, -0.25, -2.0), (0.02, 0.02, 5.0), (-0.18, 0.2, -1.0), (0.2, 0.17, 1.0)];
    for (var i = 0; i < spots.length; i++) {
      final (x, y, z) = spots[i];
      final c = o.p(x, y, z + 1.2 * math.sin(t * 3 + i * 1.7));
      for (final arm in const [Offset(4, 1.8), Offset(4, -1.8)]) {
        _stroke(canvas, c - arm, c + arm, _black, 0.8);
        for (final end in [c - arm, c + arm]) {
          _p
            ..style = PaintingStyle.fill
            ..color = const Color(0x66E8ECEF);
          canvas.drawOval(Rect.fromCenter(center: end.translate(0, -0.8), width: 4, height: 1.8), _p);
        }
      }
      _dot(canvas, c, 1.7, _black);
      _dot(canvas, c.translate(0, -0.9), 0.8, _LandUnitModels._cloth(owner));
    }
  }

  // Ships ----------------------------------------------------------------------

  /// Draws the ship [type] if it is drawn here; its height above [g], or null.
  double? _ownShip(Canvas canvas, UnitType type, Offset g, Color owner, double t) {
    final o = _Iso(g);
    switch (type) {
      case UnitType.galley:
        return _galley(canvas, o, owner, t);
      case UnitType.destroyer:
        return _destroyer(canvas, o, owner);
      case UnitType.cruiser:
        return _cruiser(canvas, o, owner);
      case UnitType.flakCruiser:
        return _flakCruiser(canvas, o, owner);
      case UnitType.minelayer:
        return _minelayer(canvas, o, owner);
      case UnitType.minesweeper:
        return _minesweeper(canvas, o, owner);
      case UnitType.seaDrone:
        return _seaDrone(canvas, o, owner);
      default:
        return null;
    }
  }

  /// A hull from stern to bow with its wake; the deck lies at height [z].
  void _hull(Canvas canvas, _Iso o, double aft, double fore, double w, double z, Color c) {
    final c0 = o.p((aft + fore) / 2 - 0.06, 0, -1);
    _p
      ..style = PaintingStyle.fill
      ..color = const Color(0x50FFFFFF);
    canvas.save();
    canvas.translate(c0.dx, c0.dy);
    canvas.rotate(0.4636);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: (fore - aft) * 46, height: w * 90), _p);
    canvas.restore();
    final shoulder = fore - (fore - aft) * 0.28;
    _fill(canvas, [o.p(aft, -w, 0), o.p(aft, -w, z), o.p(shoulder, -w, z), o.p(fore, 0, z), o.p(shoulder, -w * 0.7, 0)],
        ModelPainter._shade(c, 0.62));
    _fill(canvas, [o.p(aft, -w, z), o.p(shoulder, -w, z), o.p(fore, 0, z), o.p(shoulder, w, z), o.p(aft, w, z)],
        ModelPainter._shade(c, 1.22));
    _shaded(canvas, [
      o.p(aft, w, z),
      o.p(shoulder, w, z),
      o.p(fore, 0, z),
      o.p(fore - 0.04, 0, 0),
      o.p(shoulder - 0.03, w * 0.75, 0),
      o.p(aft, w * 0.85, 0),
    ], c);
    _stroke(canvas, o.p(aft, w, z), o.p(shoulder, w, z), ModelPainter._shade(c, 1.5), 0.5);
    _stroke(canvas, o.p(shoulder, w, z), o.p(fore, 0, z), ModelPainter._shade(c, 1.5), 0.5);
  }

  /// A gun turret with its barrel, pointing forward (or aft).
  void _turret(Canvas canvas, _Iso o, double x, double z, {bool aft = false}) {
    final dir = aft ? -1.0 : 1.0;
    _box(canvas, _Iso(o.p(x, 0, z)), 0.033, 0.033, 2.6, _deck);
    _tube(canvas, o.p(x + dir * 0.02, 0, z + 1.8), o.p(x + dir * 0.12, 0, z + 2), 0.9);
  }

  /// A funnel with its black cap.
  void _funnel(Canvas canvas, _Iso o, double x, double z) {
    _stroke(canvas, o.p(x, 0, z), o.p(x - 0.015, 0, z + 5), _slate, 3);
    _stroke(canvas, o.p(x - 0.015, 0, z + 5), o.p(x - 0.018, 0, z + 6), _black, 3);
  }

  void _mast(Canvas canvas, _Iso o, double x, double z, double h, Color owner) {
    final foot = o.p(x, 0, z), top = o.p(x, 0, z + h);
    _stroke(canvas, foot, top, _black, 0.7);
    _stroke(canvas, o.p(x, -0.035, z + h * 0.7), o.p(x, 0.035, z + h * 0.7), _black, 0.5);
    _fill(canvas, [top, top.translate(-4.4, 0.4), top.translate(0, 2.4)], _LandUnitModels._cloth(owner));
  }

  /// A long wooden hull with a bank of oars, a ram and one square sail.
  double _galley(Canvas canvas, _Iso o, Color owner, double t) {
    final stroke = 0.03 * math.sin(t * 2);
    _hull(canvas, o, -0.34, 0.36, 0.065, 3.5, _oak);
    _stroke(canvas, o.p(0.32, 0, 0.6), o.p(0.45, 0, 0.6), _LandUnitModels._bronze, 1.6);
    _stroke(canvas, o.p(-0.33, 0, 3.5), o.p(-0.4, 0, 9), _oak, 1.6);
    for (var x = -0.24; x <= 0.18; x += 0.07) {
      _stroke(canvas, o.p(x, 0.065, 2.4), o.p(x - 0.05 + stroke, 0.18, -1), const Color(0xFFB08A5C), 0.7);
    }
    _stroke(canvas, o.p(-0.01, 0, 3.5), o.p(-0.01, 0, 18), const Color(0xFF4A3520), 1);
    final sail = [o.p(-0.01, -0.13, 17), o.p(-0.01, 0.13, 17), o.p(0.01, 0.12, 8), o.p(0.01, -0.12, 8)];
    _shaded(canvas, sail, const Color(0xFFCFC3A2));
    _stroke(canvas, o.p(0.004, 0, 16.6), o.p(0.014, 0, 8.4), _LandUnitModels._cloth(owner), 2.2);
    _stroke(canvas, sail[0], sail[1], const Color(0xFF4A3520), 1);
    final top = o.p(-0.01, 0, 18);
    _fill(canvas, [top, top.translate(-4.4, 0.4), top.translate(0, 2.4)], _LandUnitModels._cloth(owner));
    return 22;
  }

  /// Slim and fast: a gun fore and aft, one funnel, torpedo tubes.
  double _destroyer(Canvas canvas, _Iso o, Color owner) {
    _hull(canvas, o, -0.36, 0.42, 0.055, 4, _navy);
    _turret(canvas, o, -0.27, 4, aft: true);
    for (final y in [-0.022, 0.022]) {
      _stroke(canvas, o.p(-0.19, y, 5.2), o.p(-0.09, y, 5.2), _black, 1.4);
    }
    _funnel(canvas, o, -0.04, 4);
    _box(canvas, _Iso(o.p(0.08, 0, 4)), 0.055, 0.04, 5, _deck);
    _mast(canvas, o, 0.07, 9, 9, owner);
    _turret(canvas, o, 0.21, 4);
    return 19;
  }

  /// Broad, with a tall bridge, two funnels and two turrets forward.
  double _cruiser(Canvas canvas, _Iso o, Color owner) {
    _hull(canvas, o, -0.42, 0.46, 0.095, 5, _navy);
    _turret(canvas, o, -0.33, 5, aft: true);
    _box(canvas, _Iso(o.p(-0.07, 0, 5)), 0.19, 0.06, 3.5, _deck);
    _funnel(canvas, o, -0.17, 8.5);
    _funnel(canvas, o, -0.07, 8.5);
    _box(canvas, _Iso(o.p(0.07, 0, 8.5)), 0.05, 0.045, 7, _deck);
    _door(canvas, _Iso(o.p(0.07, 0, 8.5)), 0.045, -0.04, 0.04, 4.6, 6, _glass);
    _mast(canvas, o, 0.05, 15.5, 7, owner);
    _turret(canvas, o, 0.18, 7.5);
    _turret(canvas, o, 0.29, 5);
    return 25;
  }

  /// A cruiser hull bristling with raised anti-aircraft barrels and a radar.
  double _flakCruiser(Canvas canvas, _Iso o, Color owner) {
    _hull(canvas, o, -0.4, 0.44, 0.09, 5, const Color(0xFF636E70));
    void mount(double x, double z) {
      _box(canvas, _Iso(o.p(x, 0, z)), 0.045, 0.05, 2.4, _deck);
      for (final y in [-0.028, 0.028]) {
        _tube(canvas, o.p(x, y, z + 2), o.p(x + 0.06, y, z + 10), 0.9);
      }
    }

    mount(-0.3, 5);
    mount(-0.17, 5);
    _box(canvas, _Iso(o.p(0.0, 0, 5)), 0.08, 0.055, 5, _deck);
    _funnel(canvas, o, -0.05, 10);
    _mast(canvas, o, 0.03, 10, 10, owner);
    _stroke(canvas, o.p(0.07, 0, 10), o.p(0.07, 0, 13.5), _black, 1);
    final dome = o.p(0.07, 0, 13.5);
    _p
      ..style = PaintingStyle.fill
      ..color = const Color(0xFF8D9496);
    canvas.drawArc(Rect.fromCircle(center: dome, radius: 2.3), math.pi, math.pi, true, _p);
    mount(0.16, 5);
    mount(0.29, 5);
    return 24;
  }

  /// An open stern deck with rails and rows of horned mines.
  double _minelayer(Canvas canvas, _Iso o, Color owner) {
    _hull(canvas, o, -0.34, 0.34, 0.09, 3.5, const Color(0xFF656C5E));
    for (final y in [-0.04, 0.04]) {
      _stroke(canvas, o.p(-0.4, y, 3.6), o.p(0.0, y, 3.6), _black, 0.6);
      for (var x = -0.33; x <= -0.03; x += 0.1) {
        final c = o.p(x, y, 5.6);
        for (final horn in const [Offset(0, -3), Offset(2.6, -1.4), Offset(-2.6, -1.4)]) {
          _stroke(canvas, c, c + horn, _black, 0.6);
        }
        _dot(canvas, c, 2.1, _black);
        _dot(canvas, c.translate(-0.6, -0.6), 0.7, _deck);
      }
    }
    _box(canvas, _Iso(o.p(0.1, 0, 3.5)), 0.065, 0.055, 6, _deck);
    _door(canvas, _Iso(o.p(0.1, 0, 3.5)), 0.055, -0.05, 0.05, 3.4, 4.8, _glass);
    _mast(canvas, o, 0.09, 9.5, 8, owner);
    return 19;
  }

  /// A small boat with a tall crane astern, towing two floats on cables.
  double _minesweeper(Canvas canvas, _Iso o, Color owner) {
    for (final m in [-1.0, 1.0]) {
      final buoy = o.p(-0.46, m * 0.2, 0);
      _stroke(canvas, o.p(-0.27, 0, 13), buoy, _black, 0.5);
      _dot(canvas, buoy, 2.2, const Color(0xFFB58A35));
      _stroke(canvas, buoy.translate(-3.6, -1), buoy.translate(-1, 0), const Color(0x99FFFFFF), 0.8);
    }
    _hull(canvas, o, -0.25, 0.3, 0.075, 3.5, const Color(0xFF5F6B73));
    for (final y in [-0.06, 0.06]) {
      _stroke(canvas, o.p(-0.19, y, 3.5), o.p(-0.27, 0, 13), _LandUnitModels._gunMetal, 1.2);
    }
    _box(canvas, _Iso(o.p(0.04, 0, 3.5)), 0.075, 0.052, 6, _deck);
    _door(canvas, _Iso(o.p(0.04, 0, 3.5)), 0.052, -0.06, 0.06, 3.4, 4.8, _glass);
    _mast(canvas, o, 0.02, 9.5, 8, owner);
    return 19;
  }

  /// A low crewless boat: a sharp dark hull, a short angular sensor mast.
  double _seaDrone(Canvas canvas, _Iso o, Color owner) {
    _hull(canvas, o, -0.2, 0.3, 0.055, 2.6, const Color(0xFF454D52));
    _box(canvas, _Iso(o.p(-0.05, 0, 2.6)), 0.075, 0.032, 2.2, _slate);
    _box(canvas, _Iso(o.p(-0.05, 0, 4.8)), 0.022, 0.022, 4, _black);
    _box(canvas, _Iso(o.p(-0.05, 0, 8.8)), 0.032, 0.028, 2.4, _slate);
    _door(canvas, _Iso(o.p(-0.05, 0, 8.8)), 0.028, -0.018, 0.018, 0.6, 1.8, _glass);
    _stroke(canvas, o.p(-0.15, 0, 4), o.p(-0.19, 0, 13), _black, 0.4);
    _stroke(canvas, o.p(-0.13, 0.055, 1.8), o.p(0.02, 0.055, 1.8), _LandUnitModels._cloth(owner), 1.3);
    return 14;
  }
}
