part of 'models.dart';

/// The drawings of what a plane, a surface ship or a plain hall would not
/// tell apart: helicopters, the airship, missiles and the warhead,
/// submarines, the carrier and the special buildings. Same base pixels and
/// light as the rest of [ModelPainter]; all face +x (down right) like the
/// planes and ships.
extension _SpecialModels on ModelPainter {
  static const Color _concrete = Color(0xFFB3B0A7);
  static const Color _white = Color(0xFFEDEFF0);
  static const Color _red = Color(0xFF8F4B40);
  static const Color _yellow = Color(0xFFBFA14E);
  static const Color _black = Color(0xFF1F2224);
  static const Color _grey = Color(0xFF9AA0A4);
  static const Color _glass = Color(0xFF26333D);

  // Shapes -----------------------------------------------------------------

  List<Offset> _ring(_Iso o, double r, double z) =>
      [for (var i = 0; i < 20; i++) o.p(r * math.cos(i * math.pi / 10), r * math.sin(i * math.pi / 10), z)];

  /// An upright round body from [z0] to [z1], radius [r0] below and [r1] on top.
  void _drum(Canvas canvas, _Iso o, double r0, double r1, double z0, double z1, Color c, {Color? top}) {
    Offset at(double r, double deg, double z) =>
        o.p(r * math.cos(deg * math.pi / 180), r * math.sin(deg * math.pi / 180), z);
    // The half facing the viewer: from 135° (left, lit) over 45° to -45° (right, shaded).
    for (final (from, to, f) in const [(135.0, 75.0, 1.05), (75.0, 15.0, 0.9), (15.0, -45.0, 0.68)]) {
      final mid = (from + to) / 2;
      _fill(canvas, [at(r0, from, z0), at(r0, mid, z0), at(r0, to, z0), at(r1, to, z1), at(r1, mid, z1), at(r1, from, z1)],
          ModelPainter._shade(c, f));
    }
    _fill(canvas, _ring(o, r1, z1), top ?? ModelPainter._shade(c, 1.12));
  }

  /// A long shape lying along x (a fuselage, a hull), as a smooth outline on
  /// the plane z, pointed at [nose] and [tail].
  Path _spindle(_Iso o, double tail, double nose, double half, double z) {
    final mid = (tail + nose) / 2;
    final a = o.p(tail, 0, z), b = o.p(nose, 0, z);
    final l0 = o.p(tail, half, z), l1 = o.p(nose, half, z), r0 = o.p(tail, -half, z), r1 = o.p(nose, -half, z);
    final ml = o.p(mid, half * 1.1, z), mr = o.p(mid, -half * 1.1, z);
    return Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo(l0.dx, l0.dy, ml.dx, ml.dy)
      ..quadraticBezierTo(l1.dx, l1.dy, b.dx, b.dy)
      ..quadraticBezierTo(r1.dx, r1.dy, mr.dx, mr.dy)
      ..quadraticBezierTo(r0.dx, r0.dy, a.dx, a.dy)
      ..close();
  }

  void _path(Canvas canvas, Path path, Color c) {
    _p
      ..style = PaintingStyle.fill
      ..color = c;
    canvas.drawPath(path, _p);
  }

  void _oval(Canvas canvas, Offset c, double w, double h, Color color) {
    _p
      ..style = PaintingStyle.fill
      ..color = color;
    canvas.drawOval(Rect.fromCenter(center: c, width: w, height: h), _p);
  }

  /// The radiation sign: a yellow disc with three black blades.
  void _radiation(Canvas canvas, Offset c, double r) {
    _dot(canvas, c, r + 0.7, _black);
    _dot(canvas, c, r, _yellow);
    _p.color = _black;
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r * 0.82), -math.pi / 2 - math.pi / 6 + i * math.pi * 2 / 3,
          math.pi / 3, true, _p);
    }
    _dot(canvas, c, r * 0.24, _yellow);
    _dot(canvas, c, r * 0.14, _black);
  }

  // Aircraft ----------------------------------------------------------------

  /// Draws the air unit [type] if it is no plane; its height above [g]
  /// (the ground), or null for a plane.
  double? _aircraft(Canvas canvas, UnitType type, Offset g, double lift, Color owner, double t, double heading) {
    final at = g.translate(0, -lift);
    switch (type) {
      case UnitType.attackHelicopter:
      case UnitType.aswHelicopter:
      case UnitType.transportHelicopter:
        if (lift > 0) _oval(canvas, g.translate(lift * 0.5, 0), 18, 7, const Color(0x33000000));
        _helicopter(canvas, type, _Iso(at, 1, heading), owner, t);
        return lift + 14;
      case UnitType.airship:
        if (lift > 0) _oval(canvas, g.translate(lift * 0.5, 0), 28, 9, const Color(0x33000000));
        _airship(canvas, _Iso(at, 1, heading), owner);
        return lift + 14;
      case UnitType.v2Rocket:
      case UnitType.ballisticMissile:
      case UnitType.icbm:
        if (lift > 0) _oval(canvas, g.translate(lift * 0.3, 0), 10, 5, const Color(0x33000000));
        return lift + _rocket(canvas, type, at, owner, t);
      case UnitType.cruiseMissile:
        if (lift > 0) _oval(canvas, g.translate(lift * 0.5, 0), 18, 5, const Color(0x33000000));
        _cruiseMissile(canvas, _Iso(at), owner, t);
        return lift + 8;
      case UnitType.nuclearWarhead:
        if (lift > 0) _oval(canvas, g.translate(lift * 0.3, 0), 14, 6, const Color(0x33000000));
        _warhead(canvas, at, owner);
        return lift + 19;
      default:
        return null;
    }
  }

  void _helicopter(Canvas canvas, UnitType type, _Iso o, Color owner, double t) {
    final transport = type == UnitType.transportHelicopter;
    final body = switch (type) {
      UnitType.aswHelicopter => const Color(0xFF4A5864),
      UnitType.transportHelicopter => const Color(0xFF4F5A3C),
      _ => const Color(0xFF38422A),
    };
    final dark = ModelPainter._shade(body, 0.65), light = ModelPainter._shade(body, 1.3);
    // Skids.
    for (final y in _fine ? const [0.09, -0.09] : const <double>[]) {
      _stroke(canvas, o.p(-0.1, y, -5), o.p(0.16, y, -5), _black, 1.1);
      _stroke(canvas, o.p(0.02, y * 0.5, 0), o.p(0.02, y, -5), _black, 0.9);
    }
    if (transport) {
      // A long rounded cabin with a rotor at each end.
      _path(canvas, _spindle(o, -0.27, 0.27, 0.1, -1), dark);
      _path(canvas, _spindle(o, -0.27, 0.27, 0.1, 2), body);
      _path(canvas, _spindle(o, -0.24, 0.24, 0.07, 6), light);
      for (var i = 0; _fine && i < 4; i++) {
        _dot(canvas, o.p(-0.13 + i * 0.08, 0.1, 2), 1.1, _glass);
      }
      _path(canvas, _spindle(o, 0.16, 0.26, 0.04, 5), _glass);
      _stroke(canvas, o.p(-0.14, 0.09, -0.5), o.p(0.14, 0.09, -0.5), owner, 1.4);
      _stroke(canvas, o.p(-0.2, 0, 5), o.p(-0.21, 0, 13), dark, 4);
      _stroke(canvas, o.p(0.19, 0, 6), o.p(0.19, 0, 10), dark, 2.4);
      _rotor(canvas, o.p(-0.21, 0, 14), 12, t);
      _rotor(canvas, o.p(0.19, 0, 11), 12, t + 0.25);
      return;
    }
    // A long tail boom with its fin and tail rotor.
    _stroke(canvas, o.p(-0.04, 0, 3), o.p(-0.45, 0, 5), body, 3);
    _fill(canvas, [o.p(-0.39, 0, 5), o.p(-0.49, 0, 13), o.p(-0.47, 0, 4)], owner);
    _stroke(canvas, o.p(-0.47, 0.02, 6).translate(-2, -2), o.p(-0.47, 0.02, 6).translate(2, 2), _black, 0.9);
    if (type == UnitType.attackHelicopter) {
      // Slim, stub wings with rocket pods, a gun under the nose.
      _path(canvas, _spindle(o, -0.13, 0.33, 0.06, 0), dark);
      _path(canvas, _spindle(o, -0.12, 0.31, 0.055, 4), body);
      _stroke(canvas, o.p(0.02, -0.18, 2), o.p(0.02, 0.18, 2), dark, 2);
      for (final y in const [-0.18, 0.18]) {
        _stroke(canvas, o.p(-0.02, y, 0), o.p(0.1, y, 0), _black, 2.4);
      }
      _stroke(canvas, o.p(0.24, 0, -1), o.p(0.38, 0, -3), _black, 1.2);
      _path(canvas, _spindle(o, 0.1, 0.24, 0.03, 6), _glass);
    } else {
      // A longer, fuller cabin; the sonar hangs from it on a line.
      _path(canvas, _spindle(o, -0.17, 0.27, 0.09, -1), dark);
      _path(canvas, _spindle(o, -0.16, 0.26, 0.085, 3), body);
      _path(canvas, _spindle(o, -0.11, 0.18, 0.045, 6), light);
      _path(canvas, _spindle(o, 0.14, 0.25, 0.04, 5), _glass);
      _stroke(canvas, o.p(-0.1, 0.08, 1), o.p(0.1, 0.08, 1), owner, 1.4);
      _stroke(canvas, o.p(0, 0, -3), o.p(0, 0, -12), _black, 0.7);
      _box(canvas, _Iso(o.p(0, 0, -15)), 0.028, 0.028, 4, const Color(0xFF33393D));
    }
    _stroke(canvas, o.p(0.02, 0, 6), o.p(0.02, 0, 11), _black, 1.4);
    _rotor(canvas, o.p(0.02, 0, 11), 14, t);
  }

  /// A turning rotor: the flat blur of its disc and two blades.
  void _rotor(Canvas canvas, Offset hub, double r, double t) {
    if (_recording(canvas, t, (c, t) => _rotor(c, hub, r, t))) return;
    _oval(canvas, hub, r * 2, r * 0.9, const Color(0x1CFFFFFF));
    final a = t * 9 + 0.5;
    for (var i = 0; i < 2; i++) {
      final d = Offset(math.cos(a + i * math.pi / 2) * r, math.sin(a + i * math.pi / 2) * r * 0.45);
      _stroke(canvas, hub - d, hub + d, const Color(0xB31F2224), 0.8);
    }
    _dot(canvas, hub, 1.3, _black);
  }

  void _airship(Canvas canvas, _Iso o, Color owner) {
    const hull = Color(0xFFAFAC9F);
    // Along its course on the screen, about four times as long as thick.
    final dir = o.ahead, side = o.across;
    final middle = o.g.translate(0, -5);
    Offset p(double along, double across) => middle + dir * along + side * across;
    Path cigar(double half, double thick, double shift) {
      Offset q(double a, double b) => p(a, b + shift);
      final nose = q(half, 0), tail = q(-half, 0);
      return Path()
        ..moveTo(tail.dx, tail.dy)
        ..cubicTo(q(-half * 0.5, -thick).dx, q(-half * 0.5, -thick).dy, q(half, -thick * 1.5).dx,
            q(half, -thick * 1.5).dy, nose.dx, nose.dy)
        ..cubicTo(q(half, thick * 1.5).dx, q(half, thick * 1.5).dy, q(-half * 0.5, thick).dx,
            q(-half * 0.5, thick).dy, tail.dx, tail.dy)
        ..close();
    }

    // Gondola, right under the hull.
    _fill(canvas, [p(-3, 3.5), p(7, 3.5), p(6, 7.5), p(-2, 7.5)], const Color(0xFF4C4238));
    _stroke(canvas, p(-1.5, 5.3), p(5.5, 5.3), _glass, 1);
    // Tail fins.
    for (final y in const [-8.0, 8.0]) {
      _fill(canvas, [p(-10, y * 0.2), p(-18, y), p(-18, y * 0.1)], ModelPainter._shade(owner, y < 0 ? 0.95 : 0.7));
    }
    _path(canvas, cigar(18, 5.6, 0), ModelPainter._shade(hull, 0.72));
    _path(canvas, cigar(17, 4, -1.1), hull);
    _path(canvas, cigar(12, 1.6, -2.4), const Color(0xFFC9C6BA));
    _stroke(canvas, p(-9, 1.6), p(11, 1.6), owner, 1.2);
  }

  /// An upright rocket standing on its flame; its height above [at].
  double _rocket(Canvas canvas, UnitType type, Offset at, Color owner, double t) {
    // half width, length of the body, length of the nose
    final (w, len, nose) = switch (type) {
      UnitType.v2Rocket => (3.6, 13.0, 8.0),
      UnitType.ballisticMissile => (2.6, 18.0, 7.0),
      _ => (4.6, 19.0, 7.0),
    };
    final foot = at.translate(0, -5);
    _flame(canvas, foot.translate(0, 1), w, const Offset(0, 1), t);
    final body = switch (type) {
      UnitType.v2Rocket => const Color(0xFF6F7C4E),
      UnitType.ballisticMissile => const Color(0xFFD8DADC),
      _ => const Color(0xFFD3D5D6),
    };
    void fin(double side, double h) => _fill(
        canvas,
        [foot.translate(side * w * 0.8, -h), foot.translate(side * (w + 4), 2), foot.translate(side * w * 0.8, 0)],
        ModelPainter._shade(owner, side < 0 ? 1 : 0.7));
    fin(-1, 7);
    fin(1, 7);
    void band(double y0, double y1, Color c) {
      _fill(canvas, [foot.translate(-w, -y0), foot.translate(0, -y0), foot.translate(0, -y1), foot.translate(-w, -y1)], c);
      _fill(canvas, [foot.translate(0, -y0), foot.translate(w, -y0), foot.translate(w, -y1), foot.translate(0, -y1)],
          ModelPainter._shade(c, 0.72));
    }

    band(0, len, body);
    final tipColor = switch (type) {
      UnitType.ballisticMissile => _red,
      UnitType.icbm => _grey,
      _ => ModelPainter._shade(body, 0.95),
    };
    _path(
        canvas,
        Path()
          ..moveTo(foot.dx - w, foot.dy - len)
          ..quadraticBezierTo(foot.dx - w, foot.dy - len - nose * 0.5, foot.dx, foot.dy - len - nose)
          ..quadraticBezierTo(foot.dx + w, foot.dy - len - nose * 0.5, foot.dx + w, foot.dy - len)
          ..close(),
        tipColor);
    switch (type) {
      case UnitType.v2Rocket:
        // The black and white squares of the test rockets.
        _fill(canvas, [foot.translate(-w, -2), foot.translate(0, -2), foot.translate(0, -7), foot.translate(-w, -7)], _black);
        _fill(canvas, [foot, foot.translate(w, 0), foot.translate(w, -2), foot.translate(0, -2)], _black);
        _fill(canvas, [foot.translate(0, -7), foot.translate(w, -7), foot.translate(w, -len), foot.translate(0, -len)], _white);
      case UnitType.ballisticMissile:
        band(8, 10, _black);
      default:
        // Dark rings where the stages part.
        band(7, 8.6, const Color(0xFF45494D));
        band(13.5, 15.1, const Color(0xFF45494D));
    }
    _stroke(canvas, foot.translate(0, -1), foot.translate(0, -6), ModelPainter._shade(owner, 0.85), 1.4);
    return len + nose + 6;
  }

  /// The exhaust of a rocket or missile at [at], blown towards [to].
  void _flame(Canvas canvas, Offset at, double w, Offset to, double t) {
    final k = 1 + 0.25 * math.sin(t * 23) + 0.15 * math.sin(t * 37);
    final side = Offset(-to.dy, to.dx);
    void tongue(double half, double long, Color c) =>
        _fill(canvas, [at + side * half, at + to * long * k, at - side * half], c);
    tongue(w * 0.85, 7, const Color(0xFFC47A45));
    tongue(w * 0.45, 4, const Color(0xFFE6CF96));
  }

  /// A thin flying bomb: a tube with stubby wings and a jet at the back.
  void _cruiseMissile(Canvas canvas, _Iso o, Color owner, double t) {
    final back = o.p(-0.3, 0, 0);
    _flame(canvas, back, 2.6, const Offset(-0.894, -0.447), t);
    _fill(canvas, [o.p(0.06, 0, 0), o.p(-0.06, 0.2, 0), o.p(-0.1, 0.2, 0), o.p(-0.06, 0, 0)], const Color(0xFF8E979E));
    _fill(canvas, [o.p(0.06, 0, 0), o.p(-0.06, -0.2, 0), o.p(-0.1, -0.2, 0), o.p(-0.06, 0, 0)], const Color(0xFF8E979E));
    _stroke(canvas, back, o.p(0.26, 0, 0), const Color(0xFF9AA3AA), 4.6);
    _stroke(canvas, back.translate(0, -1), o.p(0.26, 0, 1), _white, 2.6);
    _fill(canvas, [o.p(-0.22, 0, 2), o.p(-0.32, 0, 10), o.p(-0.3, 0, 1)], owner);
    _fill(canvas, [o.p(0.25, 0.06, 0), o.p(0.36, 0, 0), o.p(0.25, -0.06, 0), o.p(0.26, 0, 2)], const Color(0xFF6E767C));
    _stroke(canvas, o.p(-0.02, 0, -1), o.p(-0.02, 0, 2), owner, 3);
  }

  /// The warhead: a fat bomb, nose down, with the radiation sign.
  void _warhead(Canvas canvas, Offset at, Color owner) {
    const case_ = Color(0xFF4C5356);
    // Box tail.
    _fill(canvas, [at.translate(-6, -19), at.translate(6, -19), at.translate(4, -13), at.translate(-4, -13)],
        ModelPainter._shade(owner, 0.85));
    _stroke(canvas, at.translate(0, -19), at.translate(0, -13), _black, 0.8);
    _oval(canvas, at.translate(0, -6), 14, 17, ModelPainter._shade(case_, 0.75));
    _oval(canvas, at.translate(-1.2, -6.5), 11, 15, case_);
    _stroke(canvas, at.translate(-4, -12), at.translate(4, -12), _yellow, 1.4);
    _radiation(canvas, at.translate(0, -5.5), 2.4);
  }

  // Ships -------------------------------------------------------------------

  /// Draws [type] if it is a submarine or the carrier; its height, or null
  /// for another ship.
  double? _vessel(Canvas canvas, UnitType type, Offset g, Color owner, double t) => switch (type) {
        UnitType.submarine ||
        UnitType.nuclearSubmarine ||
        UnitType.missileSubmarine ||
        UnitType.unmannedSubmarine =>
          _submarine(canvas, type, g, owner, t),
        UnitType.carrier => _carrier(canvas, g, owner),
        _ => null,
      };

  /// Low and dark, mostly under water: a rounded back and a tower.
  double _submarine(Canvas canvas, UnitType type, Offset g, Color owner, double t) {
    final o = _Iso(g);
    final drone = type == UnitType.unmannedSubmarine;
    final (tail, nose, half) = switch (type) {
      UnitType.nuclearSubmarine => (-0.48, 0.5, 0.085),
      UnitType.missileSubmarine => (-0.4, 0.42, 0.11),
      UnitType.unmannedSubmarine => (-0.2, 0.25, 0.045),
      _ => (-0.3, 0.34, 0.08),
    };
    // The water round it, the hull half under.
    _path(canvas, _spindle(o, tail - 0.1, nose + 0.06, half * 1.8, -1), const Color(0x66FFFFFF));
    _path(canvas, _spindle(o, tail, nose, half, 0), const Color(0xFF15191C));
    final hull = drone ? const Color(0xFF66717A) : const Color(0xFF30383E);
    _path(canvas, _spindle(o, tail * 0.95, nose * 0.95, half * 0.75, 3), hull);
    _stroke(canvas, o.p(tail * 0.7, 0, 3.5), o.p(nose * 0.7, 0, 3.5), ModelPainter.edgeColor(owner), 2);
    // Tail rudder.
    _fill(canvas, [o.p(tail * 0.75, 0, 3), o.p(tail * 0.95, 0, 10), o.p(tail * 1.02, 0, 2)], owner);
    if (drone) {
      // No tower, only a short sensor mast.
      _stroke(canvas, o.p(-0.04, 0, 3), o.p(-0.04, 0, 9), _black, 1.2);
      _box(canvas, _Iso(o.p(-0.04, 0)), 0.018, 0.018, 2.5, const Color(0xFF454D53), z0: 9);
      return 13;
    }
    if (type == UnitType.missileSubmarine) {
      // The hump with its row of missile hatches behind the tower.
      _box(canvas, _Iso(o.p(-0.11, 0)), 0.15, 0.05, 3, hull, z0: 3);
      for (var i = 0; i < 4; i++) {
        _oval(canvas, o.p(-0.22 + i * 0.075, 0, 6), 3.6, 2.2, const Color(0xFF6B747A));
        _oval(canvas, o.p(-0.22 + i * 0.075, 0, 6), 2.4, 1.4, const Color(0xFF454D53));
      }
    }
    final x = type == UnitType.missileSubmarine ? 0.14 : 0.03;
    final high = type == UnitType.submarine ? 8.0 : 11.0;
    final tower = _Iso(o.p(x, 0));
    _box(canvas, tower, 0.065, 0.04, high, const Color(0xFF3B444B), z0: 3);
    _door(canvas, tower, 0.04, -0.065, 0.065, high - 1, high + 1, owner);
    if (type == UnitType.nuclearSubmarine) {
      // Planes on the tower; the long hull tells it apart.
      _stroke(canvas, tower.p(0, -0.13, 9), tower.p(0, 0.13, 9), _black, 2);
    } else {
      // Periscope; the plain submarine carries a deck gun.
      _stroke(canvas, tower.p(0, 0, high + 3), tower.p(0, 0, high + 9), _black, 1);
      _stroke(canvas, tower.p(0, 0, high + 9), tower.p(0.05, 0, high + 9), _black, 1.6);
      if (type == UnitType.submarine) _stroke(canvas, o.p(0.15, 0, 5), o.p(0.25, 0, 7), _black, 1.4);
    }
    return high + 12;
  }

  /// A broad flat deck with its runway, jets on it and the island at the side.
  double _carrier(Canvas canvas, Offset g, Color owner) {
    final o = _Iso(g);
    _oval(canvas, g.translate(-5, 2), 42, 10, const Color(0x55FFFFFF));
    const hull = Color(0xFF6C757C);
    // Hull under the deck, narrower at the water line.
    _fill(canvas, [o.p(-0.4, 0.1, -1), o.p(0.34, 0.1, -1), o.p(0.45, 0.13, 7), o.p(-0.44, 0.15, 7)],
        ModelPainter._shade(hull, 0.95));
    _fill(canvas, [o.p(0.34, 0.1, -1), o.p(0.34, -0.1, -1), o.p(0.45, -0.13, 7), o.p(0.45, 0.13, 7)],
        ModelPainter._shade(hull, 0.65));
    final deck = [o.p(-0.45, -0.17, 7), o.p(0.46, -0.14, 7), o.p(0.46, 0.14, 7), o.p(-0.1, 0.2, 7), o.p(-0.45, 0.2, 7)];
    _fill(canvas, deck, const Color(0xFF3F454A));
    _stroke(canvas, deck[4], deck[3], owner, 1.6);
    _stroke(canvas, deck[3], deck[2], owner, 1.6);
    for (var i = 0; i < 6; i++) {
      final x = -0.4 + i * 0.145;
      _stroke(canvas, o.p(x, 0.04, 7.2), o.p(x + 0.08, 0.04, 7.2), _white, 1);
    }
    // Two parked jets, seen from above.
    for (final (x, y) in const [(-0.27, 0.11), (0.16, 0.07)]) {
      _fill(canvas, [o.p(x + 0.11, y, 8), o.p(x - 0.04, y + 0.08, 8), o.p(x - 0.02, y, 8), o.p(x - 0.04, y - 0.08, 8)],
          const Color(0xFFC8D0D6));
    }
    // The island on the far side, so that the deck stays in view.
    final island = _Iso(o.p(-0.02, -0.11));
    _box(canvas, island, 0.09, 0.045, 9, const Color(0xFFB7BEC3), z0: 7);
    _door(canvas, island, 0.045, -0.07, 0.07, 12.5, 14.5, const Color(0xFF34495E));
    _stroke(canvas, island.p(0, 0, 16), island.p(0, 0, 25), _black, 1.2);
    _fill(canvas, [island.p(0, 0, 25), island.p(0, 0, 25).translate(8, 2), island.p(0, 0, 22)], owner);
    return 28;
  }

  // Buildings ---------------------------------------------------------------

  /// A concrete pad with a darker kerb.
  void _pad(Canvas canvas, _Iso o, double a) {
    _groundShadow(canvas, o, a, a, 3);
    _box(canvas, o, a, a, 3, _concrete);
    _door(canvas, o, a, -a, a, 0, 1.4, const Color(0xFF8D897F));
  }

  /// An open shaft with the nose of a missile rising out of it, its lid
  /// tipped back.
  double _missileSilo(Canvas canvas, _Iso o, int era, Color owner, double t) {
    if (era > 5) return _digitalSilo(canvas, o, owner, t);
    _pad(canvas, o, 0.4);
    // The lid stands open behind the shaft.
    final lid = _Iso(o.p(-0.2, -0.12), o.s);
    _fill(canvas, [lid.p(0, -0.17, 3), lid.p(0, 0.17, 3), lid.p(-0.1, 0.15, 20), lid.p(-0.1, -0.15, 20)],
        const Color(0xFF6D7479));
    _stroke(canvas, lid.p(-0.02, -0.14, 8), lid.p(-0.02, 0.14, 8), _black, 1.2);
    _drum(canvas, o, 0.24, 0.24, 3, 7, ModelPainter._steel, top: _black);
    _drum(canvas, o, 0.09, 0.09, 6, 23, const Color(0xFFB4B8BA));
    _drum(canvas, o, 0.092, 0.092, 16, 19, _red);
    _drum(canvas, o, 0.09, 0.005, 23, 35, const Color(0xFF80878C));
    _flag(canvas, o.p(0.32, -0.3, 3), owner, t, height: 16);
    return 40;
  }

  /// The silo of the digital age: a shaft under open composite petals with a
  /// ring of light.
  double _digitalSilo(Canvas canvas, _Iso o, Color owner, double t) {
    _groundShadow(canvas, o, 0.4, 0.4, 3);
    _drum(canvas, o, 0.46, 0.44, 0, 3, _concrete);
    void petal(double deg) {
      Offset at(double r, double d, double z) =>
          o.p(r * math.cos(d * math.pi / 180), r * math.sin(d * math.pi / 180), z);
      _fill(canvas, [at(0.26, deg - 28, 4), at(0.26, deg + 28, 4), at(0.38, deg + 12, 17), at(0.38, deg - 12, 17)],
          const Color(0xFFD9DCD9));
      _stroke(canvas, at(0.38, deg - 12, 17), at(0.38, deg + 12, 17), const Color(0xFF6D8796), 2);
    }

    petal(180);
    petal(270);
    petal(225);
    _drum(canvas, o, 0.24, 0.24, 3, 7, ModelPainter._steel, top: _black);
    _lines(canvas, Path()..addPolygon(_ring(o, 0.2, 7), true), const Color(0xFFBFE3D2), 1.4);
    _drum(canvas, o, 0.085, 0.085, 6, 26, _white);
    _drum(canvas, o, 0.087, 0.087, 17, 19, const Color(0xFF6D8796));
    _drum(canvas, o, 0.085, 0.005, 26, 37, _white);
    petal(90);
    petal(0);
    _flag(canvas, o.p(0.34, -0.3, 3), owner, t, height: 16);
    return 42;
  }

  /// A cooling tower with its steam, the dome of a reactor and the sign.
  double _manhattanProject(Canvas canvas, _Iso o, Color owner, double t) {
    _groundShadow(canvas, o, 0.38, 0.3, 24);
    final stack = _Iso(o.p(-0.14, -0.16), o.s);
    _drum(canvas, stack, 0.21, 0.13, 0, 24, const Color(0xFFDCDEDA));
    _drum(canvas, stack, 0.13, 0.16, 24, 34, const Color(0xFFDCDEDA), top: const Color(0xFF55585A));
    _lines(canvas, Path()..addPolygon([stack.p(-0.092, 0.092, 24), stack.p(0.092, 0.092, 24), stack.p(0.092, -0.092, 24)], false), const Color(0xFFBFE3D2), 1.2);
    _steam(canvas, stack.p(0, 0, 36), o.s, t);
    final dome = _Iso(o.p(0.17, 0.12), o.s);
    _drum(canvas, dome, 0.17, 0.17, 0, 9, const Color(0xFFDAD6CC));
    final c = dome.p(0, 0, 9);
    final w = 0.17 * 2 * math.sqrt2 * IsoProjection.halfW * o.s;
    _p.color = const Color(0xFFE9E6DE);
    canvas.drawArc(Rect.fromCenter(center: c, width: w, height: w * 0.9), math.pi, math.pi, true, _p);
    _stroke(canvas, dome.p(-0.12, 0.12, 1.5), dome.p(0.12, -0.12, 1.5), owner, 1.6);
    _radiation(canvas, dome.p(0.12, 0.12, 6), 1.8 * o.s);
    _flag(canvas, c.translate(0, -w * 0.45), owner, t, height: 8);
    return 44;
  }

  void _steam(Canvas canvas, Offset from, double s, double t) {
    if (_recording(canvas, t, (c, t) => _steam(c, from, s, t))) return;
    for (var i = 0; i < 2; i++) {
      final k = (t * 0.35 + i / 2) % 1;
      _oval(canvas, from.translate(k * 9 * s, -k * 8 * s), (7 + k * 6) * s, (4 + k * 3) * s,
          Color.fromARGB((120 * (1 - k)).round(), 225, 227, 228));
    }
  }

  /// A big radar dish on its pedestal and a launcher of interceptors.
  double _missileDefence(Canvas canvas, _Iso o, Color owner, double t) {
    _pad(canvas, o, 0.38);
    final foot = _Iso(o.p(-0.14, -0.14), o.s);
    _drum(canvas, foot, 0.11, 0.07, 3, 17, const Color(0xFFD2D6D4));
    _lines(canvas, Path()..addPolygon([foot.p(-0.064, 0.064, 11), foot.p(0.064, 0.064, 11), foot.p(0.064, -0.064, 11)], false), const Color(0xFFBFE3D2), 1.3);
    // The dish looks up and to the left.
    final c = foot.p(0, 0, 25);
    final w = 24 * o.s, h = 20 * o.s;
    _oval(canvas, c.translate(1.5 * o.s, 1.5 * o.s), w, h, const Color(0xFF6D7479));
    _oval(canvas, c, w, h, _white);
    _oval(canvas, c.translate(-1 * o.s, -1 * o.s), w * 0.62, h * 0.62, const Color(0xFFC5CDD2));
    final horn = c.translate(-9 * o.s, -9 * o.s);
    _stroke(canvas, c, horn, _black, 1.1);
    _dot(canvas, horn, 1.5 * o.s, _black);
    // Three tubes, pointing up and forward.
    final box = _Iso(o.p(0.18, 0.14), o.s);
    _box(canvas, box, 0.12, 0.12, 6, const Color(0xFF5E6B47), z0: 3);
    for (final y in const [-0.08, 0.0, 0.08]) {
      final a = box.p(-0.06, y, 9), b = box.p(0.14, y, 23);
      _stroke(canvas, a, b, const Color(0xFF3F4A30), 4 * o.s);
      _dot(canvas, b, 2 * o.s, _red);
    }
    _flag(canvas, o.p(0.32, -0.32, 3), owner, t, height: 14);
    return 40;
  }

  /// A white rocket on the pad beside its red launch tower.
  double _spaceCentre(Canvas canvas, _Iso o, Color owner, double t) {
    _pad(canvas, o, 0.4);
    _glow(canvas, o.p(-0.4, 0.4, 2), o.p(0.4, 0.4, 2));
    _solar(canvas, o, -0.36, -0.14, 0.18, 0.36, 4, 8);
    // The lattice tower, behind and left of the rocket.
    final tower = _Iso(o.p(-0.2, 0.02), o.s);
    for (final (x, y) in const [(-0.07, -0.07), (0.07, -0.07), (-0.07, 0.07), (0.07, 0.07)]) {
      _stroke(canvas, tower.p(x, y, 3), tower.p(x, y, 36), _white, 1.1);
    }
    for (var z = 3.0; z < 32; z += 8) {
      _stroke(canvas, tower.p(-0.07, 0.07, z), tower.p(0.07, 0.07, z + 8), _grey, 0.8);
      _stroke(canvas, tower.p(0.07, 0.07, z), tower.p(0.07, -0.07, z + 8), _grey, 0.8);
    }
    _box(canvas, tower, 0.08, 0.08, 2, _grey, z0: 36);
    _stroke(canvas, tower.p(0, 0, 38), tower.p(0, 0, 43), _black, 0.9);
    final ship = _Iso(o.p(0.07, -0.02), o.s);
    _stroke(canvas, tower.p(0.07, 0, 24), ship.p(0, 0, 24), _black, 1.4);
    for (final y in const [-0.12, 0.12]) {
      final booster = _Iso(ship.p(-0.02 * y.sign, y), o.s);
      _drum(canvas, booster, 0.045, 0.045, 4, 19, _grey);
      _drum(canvas, booster, 0.045, 0.004, 19, 24, _white);
    }
    _drum(canvas, ship, 0.09, 0.09, 6, 29, _white);
    _drum(canvas, ship, 0.092, 0.092, 21, 23, _black);
    _drum(canvas, ship, 0.09, 0.004, 29, 40, _white);
    _flag(canvas, o.p(0.33, -0.33, 3), owner, t, height: 14);
    return 46;
  }
}
