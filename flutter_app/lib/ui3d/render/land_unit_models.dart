part of 'models.dart';

/// Land units with a drawing of their own, in a sober style: real outlines
/// (long flat hulls, long guns, men of seven heads), muted paint that gets
/// darker towards the ground, and the owner's colour only on a small pennant,
/// band or patch. All face +x (down right), stand still (so they can be drawn
/// from sprites) and stay within about 28 x 28 base pixels, the box of the
/// HUD's icons.
extension _LandUnitModels on ModelPainter {
  static const Color _olive = Color(0xFF626645);
  static const Color _oliveDrab = Color(0xFF555A41);
  static const Color _khaki = Color(0xFF857A58);
  static const Color _desert = Color(0xFF9C8B68);
  static const Color _field = Color(0xFF5F6B6C);
  static const Color _gunMetal = Color(0xFF2F3230);
  static const Color _rubber = Color(0xFF23231F);
  static const Color _iron = Color(0xFF6E736F);
  static const Color _timber = Color(0xFF75573A);
  static const Color _leather = Color(0xFF584029);
  static const Color _bronze = Color(0xFF9A7B45);
  static const Color _plate = Color(0xFF9AA0A3);
  static const Color _flesh = Color(0xFFC89B78);
  static const Color _glass = Color(0xFF8FA7B0);

  double _ownLandUnit(Canvas canvas, UnitType type, Offset g, Color owner, double t) {
    final shadow = switch (type) {
      UnitType.partisan || UnitType.spy || UnitType.legionary || UnitType.pikeman || UnitType.specialForces => 7.0,
      UnitType.howitzer ||
      UnitType.antiTankGun ||
      UnitType.gasArtillery ||
      UnitType.catapult ||
      UnitType.warElephant ||
      UnitType.machineGunTeam ||
      UnitType.marines => 11.0,
      // vehicles cast the shadow of their own footprint
      _ => 0.0,
    };
    if (shadow > 0) _unitShadow(canvas, g, shadow);
    // A vehicle's front corner lies below its middle: it is drawn a little
    // higher, clear of the action dots and inside the box of the icons.
    final lift = shadow > 0 ? 0.0 : 3.0;
    final o = _Iso(g.translate(0, -lift));
    return lift +
        switch (type) {
          UnitType.lightTank => _lightTank(canvas, o, owner),
          UnitType.tank => _mediumTank(canvas, o, owner),
          UnitType.heavyTank => _heavyTank(canvas, o, owner),
          UnitType.mainBattleTank => _battleTank(canvas, o, owner),
          UnitType.tankDestroyer => _tankDestroyer(canvas, o, owner),
          UnitType.selfPropelledGun => _selfPropelledGun(canvas, o, owner),
          UnitType.mechanizedInfantry => _mechanized(canvas, o, owner),
          UnitType.motorizedInfantry => _motorized(canvas, o, owner),
          UnitType.armouredCar => _armouredCar(canvas, o, owner),
          UnitType.samLauncher => _samLauncher(canvas, o, owner),
          UnitType.rocketLauncher => _rocketLauncher(canvas, o, owner),
          UnitType.mobileFlak => _mobileFlak(canvas, o, owner),
          UnitType.mobileRadar => _mobileRadar(canvas, o, owner),
          UnitType.howitzer => _howitzer(canvas, o, owner),
          UnitType.antiTankGun => _antiTankGun(canvas, g, o, owner),
          UnitType.gasArtillery => _gasArtillery(canvas, o, owner),
          UnitType.catapult => _catapult(canvas, o, owner),
          UnitType.warElephant => _warElephant(canvas, g, owner, t),
          UnitType.machineGunTeam => _machineGunTeam(canvas, g, owner),
          UnitType.pikeman => _pikeman(canvas, g, owner),
          UnitType.legionary => _legionary(canvas, g, owner),
          UnitType.partisan => _partisan(canvas, g, owner),
          UnitType.specialForces => _specialForces(canvas, g, owner),
          UnitType.marines => _marines(canvas, g, owner),
          _ => _spy(canvas, g),
        };
  }

  // Parts ----------------------------------------------------------------------

  /// The owner's colour as worn cloth or paint: a little greyed.
  static Color _cloth(Color owner) => Color.lerp(owner, const Color(0xFF3A3A34), 0.18)!;

  void _dot(Canvas canvas, Offset c, double r, Color color) {
    _p
      ..style = PaintingStyle.fill
      ..color = color;
    canvas.drawCircle(c, r, _p);
  }

  /// A face that looks to the viewer. A flat fill, no gradient: cheap to draw
  /// by the hundred.
  void _shaded(Canvas canvas, List<Offset> pts, Color c) {
    _fill(canvas, pts, c);
    if (_far) return;
    var low = 0;
    for (var i = 1; i < pts.length; i++) {
      if (pts[i].dy + pts[(i + 1) % pts.length].dy > pts[low].dy + pts[(low + 1) % pts.length].dy) low = i;
    }
    _stroke(canvas, pts[low], pts[(low + 1) % pts.length], ModelPainter._shade(c, 0.72), 0.9);
  }


  /// A solid with the side outline [side] (x, z), from [y0] to [y1] across.
  /// The outline runs clockwise: up the back, over the top, down the front.
  void _prism(Canvas canvas, _Iso o, List<(double, double)> side, double y0, double y1, Color c) {
    for (var i = 0; i < side.length; i++) {
      final a = side[i], b = side[(i + 1) % side.length];
      final dx = b.$1 - a.$1, dz = b.$2 - a.$2;
      // Seen from the front right and above (1, 1, 32)?
      if (32 * dx - dz <= 0) continue;
      // A flat top is the brightest, an upright front the darkest.
      final slope = (dx * 32).abs() / ((dx * 32).abs() + dz.abs() + 0.001);
      _fill(canvas, [
        o.p(a.$1, y0, a.$2),
        o.p(a.$1, y1, a.$2),
        o.p(b.$1, y1, b.$2),
        o.p(b.$1, y0, b.$2),
      ], ModelPainter._shade(c, 0.66 + 0.52 * slope));
      _stroke(canvas, o.p(a.$1, y1, a.$2), o.p(b.$1, y1, b.$2), ModelPainter._shade(c, 1.22), 0.35);
    }
    _shaded(canvas, [for (final (x, z) in side) o.p(x, y1, z)], c);
  }

  /// A gun tube: round, with the light on top.
  void _tube(Canvas canvas, Offset a, Offset b, double w, [Color c = _gunMetal]) {
    _stroke(canvas, a, b, ModelPainter._shade(c, 0.8), w);
    if (_far) return;
    _stroke(canvas, a.translate(0, -w * 0.22), b.translate(0, -w * 0.22), ModelPainter._shade(c, 1.55), w * 0.28);
  }

  /// The shadow of a vehicle of footprint +-ax, +-ay, a little to the right.
  void _footShadow(Canvas canvas, _Iso o, double ax, double ay) {
    final d = const Offset(2, 0.6);
    _fill(canvas, [
      o.p(-ax - 0.01, -ay) + d,
      o.p(ax, -ay) + d,
      o.p(ax + 0.02, ay + 0.02) + d,
      o.p(-ax, ay + 0.02) + d,
    ], Ui3dTheme.shadow);
  }

  /// Caterpillar tracks: the near one with its links, road wheels and the
  /// raised drive wheels at both ends; the belly closes the gap to the far one.
  void _tracks(Canvas canvas, _Iso o, double ax, double ay, {int wheels = 5}) {
    _footShadow(canvas, o, ax, ay);
    final side = [(-ax * 0.86, 0.0), (-ax, 2.2), (-ax * 0.93, 4.0), (ax * 0.93, 4.0), (ax, 2.4), (ax * 0.84, 0.0)];
    _prism(
      canvas,
      o,
      [(-ax * 0.9, 1.4), (-ax * 0.9, 4.0), (ax * 0.9, 4.0), (ax * 0.9, 1.4)],
      -ay + 0.02,
      ay - 0.05,
      _rubber,
    );
    _prism(canvas, o, side, ay - 0.06, ay, _rubber);
    if (_far) return;
    for (var i = 0; i < wheels; i++) {
      final x = -ax * 0.68 + 1.36 * ax * i / (wheels - 1);
      _dot(canvas, o.p(x, ay, 1.5), 1.15, const Color(0xFF585A50));
      _dot(canvas, o.p(x, ay, 1.5), 0.4, _rubber);
    }
    for (final x in [-ax * 0.88, ax * 0.88]) {
      _dot(canvas, o.p(x, ay, 2.5), 0.9, const Color(0xFF585A50));
    }
    for (var x = -ax * 0.82; x < ax * 0.82; x += 0.045) {
      _stroke(canvas, o.p(x, ay, 0.1), o.p(x, ay, 0.7), _iron, 0.45);
    }
  }

  /// Rubber tyres with hubs on the near side of a wheeled vehicle.
  void _tyres(Canvas canvas, _Iso o, double ay, List<double> xs, [double r = 2.3]) {
    for (final x in xs) {
      final c = o.p(x, ay, r * 0.85);
      _dot(canvas, c, r, _rubber);
      if (_far) continue;
      _dot(canvas, c, r * 0.52, const Color(0xFF565A4C));
      _dot(canvas, c, r * 0.18, _rubber);
    }
  }

  /// A thin aerial with the owner's pennant.
  void _pennon(Canvas canvas, Offset foot, double height, Color owner) {
    final top = foot.translate(0, -height * 0.78);
    _stroke(canvas, foot, top, _gunMetal, _far ? 0.8 : 0.45);
    _fill(canvas, [top, top.translate(4.4, 0.9), top.translate(0, 2.4)], _cloth(owner));
  }

  /// A band of the owner's colour along the near side.
  void _band(Canvas canvas, _Iso o, double ay, double x0, double x1, double z, Color owner) =>
      _door(canvas, o, ay, x0, x1, z, z + 1.7, _cloth(owner));

  /// A man standing on [g], about 19 pixels high: long legs, small head, a
  /// band in the owner's colour on the arm. Returns where his hands are.
  Offset _soldier(
    Canvas canvas,
    Offset g,
    Color uniform,
    Color owner, {
    Color? helmet,
    double lean = 0,
    bool kneel = false,
  }) {
    final dark = ModelPainter._shade(uniform, 0.68);
    final hip = g.translate(lean * 0.4, kneel ? -4.6 : -7.6);
    final chest = hip.translate(lean, -5.6);
    if (kneel) {
      _stroke(canvas, hip, g.translate(2.6, -3.4), dark, 2);
      _stroke(canvas, g.translate(2.6, -3.4), g.translate(2.4, 0), dark, 1.7);
      _stroke(canvas, hip, g.translate(-2.8, -0.6), dark, 1.9);
    } else {
      _stroke(canvas, hip, g.translate(-1.9, 0), dark, 1.9);
      _stroke(canvas, hip, g.translate(2.1, 0), ModelPainter._shade(uniform, 0.82), 1.9);
      if (!_far) {
        _stroke(canvas, g.translate(-2.3, 0), g.translate(-0.9, 0), _rubber, 1.3);
        _stroke(canvas, g.translate(1.7, 0), g.translate(3.2, 0), _rubber, 1.3);
      }
    }
    _shaded(canvas, [
      hip.translate(-1.9, 0.4),
      chest.translate(-2.7, -0.4),
      chest.translate(2.5, -0.4),
      hip.translate(1.8, 0.4),
    ], uniform);
    if (!_far) _stroke(canvas, hip.translate(-1.8, -0.4), hip.translate(1.8, -0.4), _leather, 0.8);
    final head = chest.translate(0.3, -2.5);
    _dot(canvas, head, 1.65, _flesh);
    if (helmet != null) {
      _p.color = helmet;
      canvas.drawArc(Rect.fromCircle(center: head.translate(0, -0.2), radius: 2.1), math.pi, math.pi, true, _p);
      if (!_far) {
        _stroke(canvas, head.translate(-2.3, -0.2), head.translate(2.3, -0.2), ModelPainter._shade(helmet, 0.75), 0.7);
      }
    }
    final hands = chest.translate(3.4, 3.2);
    if (!_far) _stroke(canvas, chest.translate(-1.6, 0.4), hands, dark, 1.4);
    _stroke(canvas, chest.translate(1.8, 0.4), hands.translate(0.6, -0.6), uniform, 1.4);
    _stroke(canvas, chest.translate(-2.2, 1.4), chest.translate(-1.2, 1.9), _cloth(owner), 1.9);
    if (!_far) _dot(canvas, hands, 0.8, _flesh);
    return hands;
  }

  /// A rifle held across the body at [hands].
  void _rifle(Canvas canvas, Offset hands, {double length = 9}) {
    _stroke(canvas, hands.translate(-3.4, 1.4), hands, _timber, 1.5);
    _stroke(canvas, hands, hands.translate(length * 0.82, -length * 0.36), _gunMetal, 0.9);
  }

  // Armour ---------------------------------------------------------------------

  /// Small and low: a short hull, a little turret, a thin gun, a long aerial.
  double _lightTank(Canvas canvas, _Iso o, Color owner) {
    const paint = Color(0xFF6E7150);
    _tracks(canvas, o, 0.14, 0.09, wheels: 4);
    _prism(canvas, o, [(-0.14, 4), (-0.13, 6.5), (0.07, 6.5), (0.16, 4)], -0.08, 0.08, paint);
    _prism(canvas, o, [(-0.07, 6.5), (-0.055, 9.5), (0.02, 9.5), (0.055, 6.5)], -0.045, 0.045, paint);
    _tube(canvas, o.p(0.035, 0, 8.2), o.p(0.24, 0, 8.2), 0.9);
    _band(canvas, o, 0.08, -0.12, -0.05, 4.4, owner);
    _pennon(canvas, o.p(-0.11, -0.03, 6.5), 14, owner);
    return 21;
  }

  /// The plain tank of the middle age of armour: a rounded turret, a gun of
  /// middle length.
  double _mediumTank(Canvas canvas, _Iso o, Color owner) {
    _tracks(canvas, o, 0.18, 0.11);
    _prism(canvas, o, [(-0.18, 4), (-0.17, 7), (0.09, 7), (0.19, 4)], -0.095, 0.095, _olive);
    _prism(
      canvas,
      o,
      [(-0.09, 7), (-0.085, 9.6), (-0.05, 11.2), (0.02, 11.2), (0.065, 9.4), (0.07, 7)],
      -0.06,
      0.06,
      _olive,
    );
    _prism(canvas, o, [(-0.06, 11.2), (-0.052, 12.2), (-0.018, 12.2), (-0.01, 11.2)], -0.028, 0.028, _oliveDrab);
    _tube(canvas, o.p(0.06, 0, 9), o.p(0.29, 0, 9), 1.3);
    _band(canvas, o, 0.095, -0.15, -0.07, 4.6, owner);
    _pennon(canvas, o.p(-0.15, -0.05, 7), 11, owner);
    return 18;
  }

  /// Long, wide and high: side skirts, a big slab turret, a long thick gun
  /// with a muzzle brake.
  double _heavyTank(Canvas canvas, _Iso o, Color owner) {
    _tracks(canvas, o, 0.21, 0.14, wheels: 6);
    _prism(canvas, o, [(-0.21, 3.8), (-0.21, 8), (0.13, 8), (0.21, 5), (0.21, 3.8)], -0.13, 0.13, _oliveDrab);
    for (var x = -0.19; x < 0.17; x += 0.075) {
      _door(canvas, o, 0.14, x, x + 0.068, 2.6, 5, ModelPainter._shade(_oliveDrab, 0.86));
    }
    _prism(canvas, o, [(-0.14, 8), (-0.14, 13.5), (0.05, 13.5), (0.09, 8)], -0.09, 0.09, _oliveDrab);
    _prism(canvas, o, [(-0.11, 13.5), (-0.105, 15.4), (-0.055, 15.4), (-0.05, 13.5)], -0.03, 0.03, _oliveDrab);
    _tube(canvas, o.p(0.07, 0, 11), o.p(0.31, 0, 11), 2.2);
    _tube(canvas, o.p(0.3, 0, 11), o.p(0.335, 0, 11), 2.6);
    _band(canvas, o, 0.09, -0.12, -0.02, 10, owner);
    _pennon(canvas, o.p(-0.17, -0.07, 8), 13, owner);
    return 21;
  }

  /// Very flat and long, desert paint: a wedge turret and a long smoothbore.
  double _battleTank(Canvas canvas, _Iso o, Color owner) {
    _tracks(canvas, o, 0.21, 0.125, wheels: 6);
    _prism(canvas, o, [(-0.21, 3.6), (-0.2, 6.6), (0.08, 6.6), (0.22, 4.4), (0.2, 3.6)], -0.115, 0.115, _desert);
    _door(canvas, o, 0.125, -0.19, 0.17, 3, 4.6, ModelPainter._shade(_desert, 0.82));
    _prism(canvas, o, [(-0.14, 6.6), (-0.13, 9), (0.0, 9), (0.12, 7.4), (0.11, 6.6)], -0.085, 0.085, _desert);
    _prism(canvas, o, [(-0.07, 9), (-0.065, 10.1), (-0.02, 10.1), (-0.01, 9)], -0.03, 0.03, _desert);
    _door(canvas, o, 0.085, -0.135, -0.075, 7, 8.6, ModelPainter._shade(_desert, 0.7));
    _tube(canvas, o.p(0.1, 0, 7.8), o.p(0.45, 0, 8.1), 1.15);
    _tube(canvas, o.p(0.24, 0, 7.9), o.p(0.29, 0, 7.95), 1.9);
    _band(canvas, o, 0.085, -0.06, 0.02, 6.9, owner);
    _pennon(canvas, o.p(-0.12, -0.06, 9), 9, owner);
    return 19;
  }

  /// No turret: a low casemate with sloped plates and a very long gun.
  double _tankDestroyer(Canvas canvas, _Iso o, Color owner) {
    const paint = Color(0xFF70684A);
    _tracks(canvas, o, 0.2, 0.11);
    _prism(canvas, o, [(-0.2, 3.8), (-0.19, 10.5), (-0.03, 11.5), (0.21, 4.6), (0.2, 3.8)], -0.11, 0.11, paint);
    _prism(canvas, o, [(-0.13, 11), (-0.125, 12.4), (-0.08, 12.4), (-0.075, 11.2)], -0.03, 0.03, paint);
    _dot(canvas, o.p(0.07, 0, 8.6), 2, ModelPainter._shade(paint, 0.8));
    _tube(canvas, o.p(0.08, 0, 8.6), o.p(0.4, 0, 8.6), 1.5);
    _tube(canvas, o.p(0.37, 0, 8.6), o.p(0.41, 0, 8.6), 2.4);
    _band(canvas, o, 0.11, -0.16, -0.07, 6.4, owner);
    _pennon(canvas, o.p(-0.18, -0.07, 10), 9, owner);
    return 18;
  }

  /// A high gun house at the back of the hull and a long barrel raised high.
  double _selfPropelledGun(Canvas canvas, _Iso o, Color owner) {
    _tracks(canvas, o, 0.2, 0.11, wheels: 6);
    _prism(canvas, o, [(-0.2, 3.8), (-0.2, 6.5), (0.12, 6.5), (0.21, 4)], -0.1, 0.1, _khaki);
    _prism(canvas, o, [(-0.19, 6.5), (-0.19, 10.8), (-0.14, 11.8), (-0.03, 11), (0.02, 6.5)], -0.095, 0.095, _khaki);
    _door(canvas, o, 0.095, -0.15, -0.1, 7.2, 9.8, ModelPainter._shade(_khaki, 0.78));
    _tube(canvas, o.p(-0.02, 0, 9.6), o.p(0.27, 0, 20), 1.5);
    _tube(canvas, o.p(0.0, 0, 10.3), o.p(0.09, 0, 13.5), 2.6, _khaki);
    _tube(canvas, o.p(0.255, 0, 19.4), o.p(0.295, 0, 20.9), 2.4);
    _band(canvas, o, 0.095, -0.08, -0.03, 8, owner);
    _pennon(canvas, o.p(-0.18, -0.08, 10.8), 9, owner);
    return 21;
  }

  // Carriers and launchers -----------------------------------------------------

  /// A tall troop hull with a sloped bow, a small cannon turret, a rear door.
  double _mechanized(Canvas canvas, _Iso o, Color owner) {
    _tracks(canvas, o, 0.2, 0.11);
    _prism(canvas, o, [(-0.2, 3.8), (-0.2, 11), (0.06, 11), (0.21, 6), (0.19, 3.8)], -0.105, 0.105, _olive);
    for (final x in [-0.15, -0.1, -0.05]) {
      _dot(canvas, o.p(x, 0.105, 8.6), 0.6, _gunMetal);
    }
    _stroke(canvas, o.p(-0.17, 0.105, 5), o.p(-0.17, 0.105, 10), ModelPainter._shade(_olive, 0.6), 0.6);
    _prism(canvas, o, [(-0.04, 11), (-0.025, 13.8), (0.05, 13.8), (0.08, 11)], -0.05, 0.05, _olive);
    _tube(canvas, o.p(0.06, 0, 12.6), o.p(0.28, 0, 12.6), 0.8);
    _band(canvas, o, 0.105, -0.01, 0.08, 6.4, owner);
    _pennon(canvas, o.p(-0.17, -0.06, 11), 10, owner);
    return 21;
  }

  /// An army lorry: long bonnet, cab, a canvas tilt over the troop bed.
  double _motorized(Canvas canvas, _Iso o, Color owner) {
    _footShadow(canvas, o, 0.21, 0.095);
    const tilt = Color(0xFF837B5C);
    _prism(canvas, o, [(-0.2, 2.8), (-0.2, 4.4), (0.2, 4.4), (0.2, 2.8)], -0.07, 0.07, _rubber);
    _prism(canvas, o, [(-0.21, 4.4), (-0.21, 6.5), (0.03, 6.5), (0.03, 4.4)], -0.095, 0.095, _olive);
    _prism(
      canvas,
      o,
      [(-0.21, 6.5), (-0.2, 11.5), (-0.15, 13.5), (-0.02, 13.5), (0.02, 11.5), (0.03, 6.5)],
      -0.09,
      0.09,
      tilt,
    );
    for (final x in [-0.15, -0.09, -0.03]) {
      _stroke(canvas, o.p(x, 0.09, 6.8), o.p(x, 0.09, 12.8), ModelPainter._shade(tilt, 0.72), 0.5);
    }
    _prism(canvas, o, [(0.05, 4.4), (0.05, 11.5), (0.11, 11.5), (0.13, 8), (0.13, 4.4)], -0.085, 0.085, _olive);
    _door(canvas, o, 0.085, 0.065, 0.112, 8, 10.5, _glass);
    _prism(canvas, o, [(0.13, 4.4), (0.13, 7.8), (0.21, 7.2), (0.22, 4.4)], -0.06, 0.06, _olive);
    _tyres(canvas, o, 0.095, [-0.15, -0.07, 0.16]);
    _band(canvas, o, 0.095, -0.12, -0.03, 4.6, owner);
    _pennon(canvas, o.p(0.07, -0.06, 11.5), 8, owner);
    return 22;
  }

  /// A low angular hull on big wheels, a small turret with a machine gun.
  double _armouredCar(Canvas canvas, _Iso o, Color owner) {
    _footShadow(canvas, o, 0.19, 0.1);
    _tyres(canvas, o, -0.085, [-0.12, 0.13], 2.8);
    _prism(canvas, o, [(-0.18, 3.5), (-0.17, 8), (0.02, 9), (0.19, 6), (0.17, 3.5)], -0.085, 0.085, _olive);
    _door(canvas, o, 0.085, 0.01, 0.07, 6.8, 7.8, _rubber);
    _prism(canvas, o, [(-0.09, 8.5), (-0.07, 12), (0.01, 12), (0.04, 8.8)], -0.05, 0.05, _olive);
    _tube(canvas, o.p(0.025, 0, 10.6), o.p(0.21, 0, 10.6), 0.8);
    _tyres(canvas, o, 0.1, [-0.12, 0.13], 2.8);
    for (final x in [-0.12, 0.13]) {
      _prism(canvas, o, [(x - 0.075, 3.6), (x - 0.045, 6), (x + 0.045, 6), (x + 0.075, 3.6)], 0.08, 0.12, _oliveDrab);
    }
    _band(canvas, o, 0.085, -0.045, 0.045, 5.4, owner);
    _pennon(canvas, o.p(-0.15, -0.05, 8), 11, owner);
    return 19;
  }

  /// A launcher lorry with two slim finned missiles raised on their rails.
  double _samLauncher(Canvas canvas, _Iso o, Color owner) {
    _footShadow(canvas, o, 0.21, 0.095);
    const missile = Color(0xFF8E928A);
    _prism(canvas, o, [(-0.2, 3), (-0.2, 6), (0.2, 6), (0.2, 3)], -0.085, 0.085, _oliveDrab);
    _prism(canvas, o, [(0.08, 6), (0.08, 11.5), (0.16, 11.5), (0.21, 8), (0.21, 6)], -0.085, 0.085, _oliveDrab);
    _door(canvas, o, 0.085, 0.095, 0.155, 8.4, 10.5, _glass);
    _tube(canvas, o.p(-0.07, 0, 6), o.p(-0.06, 0, 12), 2.6, _oliveDrab);
    for (final y in [-0.07, 0.04]) {
      final tail = o.p(-0.2, y, 9.5), nose = o.p(0.12, y, 21.5);
      _tube(canvas, tail.translate(-0.6, 1.8), nose.translate(-0.6, 1.8), 1.7, _oliveDrab);
      _tube(canvas, tail, Offset.lerp(tail, nose, 0.86)!, 1.9, missile);
      _stroke(canvas, Offset.lerp(tail, nose, 0.86)!, nose, _iron, 1.1);
      for (final k in [0.05, 0.55]) {
        final at = Offset.lerp(tail, nose, k)!;
        _fill(canvas, [at, at.translate(-2.4, -1), at.translate(1.8, -0.7)], ModelPainter._shade(missile, 0.75));
        _fill(canvas, [at, at.translate(-0.2, 3), at.translate(1.8, -0.7)], ModelPainter._shade(missile, 0.62));
      }
    }
    _tyres(canvas, o, 0.095, [-0.14, -0.06, 0.15]);
    _band(canvas, o, 0.085, -0.02, 0.07, 3.8, owner);
    _pennon(canvas, o.p(0.1, -0.06, 11.5), 8, owner);
    return 22;
  }

  /// A lorry with a rack of long launch tubes tilted over its back.
  double _rocketLauncher(Canvas canvas, _Iso o, Color owner) {
    _footShadow(canvas, o, 0.21, 0.095);
    _prism(canvas, o, [(-0.2, 3), (-0.2, 6), (0.2, 6), (0.2, 3)], -0.085, 0.085, _khaki);
    _prism(canvas, o, [(0.08, 6), (0.08, 11.5), (0.16, 11.5), (0.21, 8), (0.21, 6)], -0.085, 0.085, _khaki);
    _door(canvas, o, 0.085, 0.095, 0.155, 8.4, 10.5, _glass);
    _prism(canvas, o, [(-0.18, 6), (-0.17, 7.6), (0.03, 7.6), (0.04, 6)], -0.095, 0.095, _oliveDrab);
    _prism(canvas, o, [(-0.14, 7.6), (-0.13, 9.6), (0.0, 13.6), (0.01, 7.6)], -0.08, 0.08, _oliveDrab);
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 4; col++) {
        final y = -0.075 + 0.05 * col, z = 9.5 + 2.1 * row;
        final a = o.p(-0.21, y, z), b = o.p(0.06, y, z + 8);
        _tube(canvas, a, b, 1.7, _oliveDrab);
        _dot(canvas, b, 0.65, _rubber);
      }
    }
    _tyres(canvas, o, 0.095, [-0.14, -0.06, 0.15]);
    _band(canvas, o, 0.085, -0.02, 0.07, 3.8, owner);
    _pennon(canvas, o.p(0.14, -0.06, 11.5), 9, owner);
    return 25;
  }

  /// A tracked mount with twin guns raised at the sky and a small radar.
  double _mobileFlak(Canvas canvas, _Iso o, Color owner) {
    _tracks(canvas, o, 0.18, 0.11);
    _prism(canvas, o, [(-0.18, 3.8), (-0.17, 7), (0.1, 7), (0.19, 4)], -0.1, 0.1, _field);
    void gun(double y) {
      _tube(canvas, o.p(0.01, y, 10.5), o.p(0.17, y, 23), 1);
      _tube(canvas, o.p(-0.01, y, 9.6), o.p(0.07, y, 15.6), 2.4);
    }

    gun(-0.08);
    _prism(canvas, o, [(-0.1, 7), (-0.095, 13), (0.02, 13), (0.07, 7)], -0.06, 0.06, _field);
    // the cradle across the turret, and its trunnion
    _prism(canvas, o, [(-0.045, 8.4), (-0.045, 11.6), (0.025, 11.6), (0.025, 8.4)], 0.06, 0.095, _oliveDrab);
    gun(0.085);
    _dot(canvas, o.p(-0.01, 0.095, 10), 1, _gunMetal);
    final dish = o.p(-0.09, 0, 15.5);
    _stroke(canvas, o.p(-0.09, 0, 13), dish, _gunMetal, 0.8);
    _p.color = _plate;
    canvas.drawOval(Rect.fromCenter(center: dish, width: 6, height: 3.6), _p);
    _band(canvas, o, 0.1, -0.15, -0.06, 4.6, owner);
    _pennon(canvas, o.p(0.15, -0.09, 5), 10, owner);
    return 25;
  }

  /// A lorry carrying a big mesh reflector on a mast.
  double _mobileRadar(Canvas canvas, _Iso o, Color owner) {
    _footShadow(canvas, o, 0.21, 0.095);
    _prism(canvas, o, [(-0.2, 3), (-0.2, 6), (0.2, 6), (0.2, 3)], -0.085, 0.085, _olive);
    _prism(canvas, o, [(-0.19, 6), (-0.19, 9.5), (-0.02, 9.5), (-0.02, 6)], -0.08, 0.08, _olive);
    _prism(canvas, o, [(0.08, 6), (0.08, 11.5), (0.16, 11.5), (0.21, 8), (0.21, 6)], -0.085, 0.085, _olive);
    _door(canvas, o, 0.085, 0.095, 0.155, 8.4, 10.5, _glass);
    _tube(canvas, o.p(-0.1, 0, 9.5), o.p(-0.1, 0, 16), 1.6, _iron);
    final c = o.p(-0.1, 0, 19.5);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-0.3);
    _p
      ..style = PaintingStyle.fill
      ..color = const Color(0xFF787F7E);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 17, height: 9.5), _p);
    for (var i = -3; i <= 3; i++) {
      final x = i * 2.2, h = 4.6 * math.sqrt(math.max(0, 1 - x * x / 72));
      _stroke(canvas, Offset(x, -h), Offset(x, h), const Color(0xFFAEB3AE), 0.45);
    }
    _stroke(canvas, const Offset(-8.2, 0), const Offset(8.2, 0), const Color(0xFFAEB3AE), 0.45);
    canvas.restore();
    _stroke(canvas, c.translate(-3, 2), c.translate(2, -5), _gunMetal, 0.7);
    _dot(canvas, c.translate(2, -5), 0.9, _gunMetal);
    _tyres(canvas, o, 0.095, [-0.14, -0.06, 0.15]);
    _band(canvas, o, 0.085, -0.02, 0.07, 3.8, owner);
    _pennon(canvas, o.p(0.14, -0.06, 11.5), 8, owner);
    return 26;
  }

  // Guns -----------------------------------------------------------------------

  /// A towed field gun: split trails, shield, a long barrel raised high.
  double _howitzer(Canvas canvas, _Iso o, Color owner) {
    _tube(canvas, o.p(-0.03, 0, 5), o.p(-0.28, 0.1, 0.6), 1.5, _oliveDrab);
    _tube(canvas, o.p(-0.03, 0, 5), o.p(-0.24, -0.11, 0.6), 1.5, _oliveDrab);
    _tyres(canvas, o, -0.085, [0.01], 3.4);
    _tube(canvas, o.p(-0.09, 0, 5.6), o.p(0.27, 0, 21), 1.7, _oliveDrab);
    _tube(canvas, o.p(-0.08, 0, 6), o.p(0.07, 0, 12.4), 3.2, _oliveDrab);
    _tube(canvas, o.p(0.255, 0, 20.4), o.p(0.295, 0, 22.1), 2.8);
    _prism(canvas, o, [(0.02, 4), (0.0, 11.5), (0.025, 12), (0.045, 4)], -0.08, 0.08, _olive);
    _tyres(canvas, o, 0.1, [0.01], 3.6);
    _band(canvas, o, 0.08, 0.008, 0.04, 8.2, owner);
    _pennon(canvas, o.p(-0.25, 0.08, 1), 12, owner);
    return 23;
  }

  /// A low shield, a long flat barrel, a gunner kneeling behind it.
  double _antiTankGun(Canvas canvas, Offset g, _Iso o, Color owner) {
    _tube(canvas, o.p(-0.02, 0, 3.6), o.p(-0.24, -0.08, 0.5), 1.4, _oliveDrab);
    _tube(canvas, o.p(-0.02, 0, 3.6), o.p(-0.22, 0.09, 0.5), 1.4, _oliveDrab);
    _soldier(canvas, g.translate(-9, -1), _khaki, owner, helmet: _oliveDrab, lean: 1.6, kneel: true);
    _tyres(canvas, o, -0.1, [0.0], 2.4);
    _prism(canvas, o, [(0.0, 2.6), (-0.035, 10), (-0.01, 10.4), (0.035, 2.6)], -0.12, 0.12, _olive);
    _tube(canvas, o.p(-0.04, 0, 6.6), o.p(0.36, 0, 6.6), 1.1);
    _tube(canvas, o.p(0.32, 0, 6.6), o.p(0.37, 0, 6.6), 2);
    _tyres(canvas, o, 0.12, [0.0], 2.7);
    _band(canvas, o, 0.12, -0.02, 0.012, 6, owner);
    _pennon(canvas, o.p(-0.2, 0.08, 1), 12, owner);
    return 17;
  }

  /// A heavy mortar on its bipod beside its gas shells with their yellow band.
  double _gasArtillery(Canvas canvas, _Iso o, Color owner) {
    _prism(canvas, o, [(-0.08, 0), (-0.06, 2), (0.04, 2), (0.06, 0)], -0.07, 0.07, _oliveDrab);
    _stroke(canvas, o.p(0.07, 0, 9), o.p(0.15, -0.07, 0.5), _gunMetal, 0.9);
    _tube(canvas, o.p(-0.02, 0, 2), o.p(0.13, 0, 16), 3.6, const Color(0xFF4B4F45));
    _tube(canvas, o.p(0.105, 0, 13.7), o.p(0.135, 0, 16.5), 4.3);
    _dot(canvas, o.p(0.137, 0, 16.7), 1.1, _rubber);
    _stroke(canvas, o.p(0.07, 0, 9), o.p(0.15, 0.07, 0.5), _gunMetal, 0.9);
    for (var i = 0; i < 3; i++) {
      final foot = o.p(-0.2 + 0.045 * i, 0.03 + 0.04 * i, 0.5);
      _tube(canvas, foot, foot.translate(0, -5), 2.2, _khaki);
      _stroke(canvas, foot.translate(0, -5), foot.translate(0, -6.8), _iron, 1.2);
      _stroke(canvas, foot.translate(-1.1, -3), foot.translate(1.1, -3), const Color(0xFFAF9F4C), 0.9);
    }
    _pennon(canvas, o.p(-0.22, -0.12, 0), 13, owner);
    return 19;
  }

  /// A timber frame on solid wheels, the throwing arm with its sling drawn
  /// back, the crossbar it strikes.
  double _catapult(Canvas canvas, _Iso o, Color owner) {
    void wheel(Offset c) {
      _dot(canvas, c, 2.9, _leather);
      _dot(canvas, c, 2.1, _timber);
      _stroke(canvas, c.translate(-2.1, 0), c.translate(2.1, 0), _leather, 0.5);
      _dot(canvas, c, 0.8, _gunMetal);
    }

    for (final x in [-0.13, 0.13]) {
      wheel(o.p(x, -0.095, 2.4));
    }
    _prism(canvas, o, [(-0.19, 3), (-0.19, 5.6), (0.18, 5.6), (0.18, 3)], -0.085, -0.055, _timber);
    _tube(canvas, o.p(0.02, -0.07, 5), o.p(0.04, -0.07, 16), 1.7, _timber);
    _tube(canvas, o.p(0.13, -0.07, 5), o.p(0.045, -0.07, 14), 1.2, _timber);
    _tube(canvas, o.p(0.06, 0, 6), o.p(-0.17, 0, 17), 2, _timber);
    _stroke(canvas, o.p(-0.17, 0, 17), o.p(-0.24, 0, 17), _leather, 1);
    _dot(canvas, o.p(-0.235, 0, 18.6), 2.6, const Color(0xFF77736A));
    _dot(canvas, o.p(-0.245, 0, 19.3), 1.1, const Color(0xFF9A968B));
    _tube(canvas, o.p(0.04, -0.075, 15.4), o.p(0.04, 0.075, 15.4), 2, _timber);
    _prism(canvas, o, [(-0.19, 3), (-0.19, 5.6), (0.18, 5.6), (0.18, 3)], 0.055, 0.085, _timber);
    _tube(canvas, o.p(0.02, 0.07, 5), o.p(0.04, 0.07, 16), 1.7, _timber);
    _tube(canvas, o.p(0.13, 0.07, 5), o.p(0.045, 0.07, 14), 1.2, _timber);
    for (final x in [-0.13, 0.13]) {
      wheel(o.p(x, 0.11, 2.4));
    }
    _pennon(canvas, o.p(0.17, 0.0, 5.6), 11, owner);
    return 24;
  }

  /// A war elephant: domed back, broad ear, curled trunk, a wooden tower with
  /// a spearman and a driver on the neck.
  double _warElephant(Canvas canvas, Offset g, Color owner, double t) {
    const hide = Color(0xFF77726C);
    void leg(double x, double f) {
      _stroke(canvas, g.translate(x, -9), g.translate(x + 0.4, -1.4), ModelPainter._shade(hide, f), 3);
      _stroke(canvas, g.translate(x - 0.9, -0.8), g.translate(x + 1.9, -0.8), ModelPainter._shade(hide, f * 0.85), 1.6);
    }

    leg(-6, 0.66);
    leg(4.5, 0.66);
    final body = Path()
      ..moveTo(g.dx - 10, g.dy - 9)
      ..cubicTo(g.dx - 11, g.dy - 17, g.dx - 3, g.dy - 18.5, g.dx + 1, g.dy - 16.5)
      ..cubicTo(g.dx + 5, g.dy - 18.5, g.dx + 8, g.dy - 16, g.dx + 7, g.dy - 10)
      ..cubicTo(g.dx + 3, g.dy - 5.5, g.dx - 7, g.dy - 5.5, g.dx - 10, g.dy - 9)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..isAntiAlias = true
        ..shader = ui.Gradient.linear(g.translate(0, -18), g.translate(0, -5), [
          ModelPainter._shade(hide, 1.12),
          ModelPainter._shade(hide, 0.74),
        ]),
    );
    _stroke(canvas, g.translate(-10, -12), g.translate(-11.6, -5), ModelPainter._shade(hide, 0.7), 0.8);
    leg(-8, 0.94);
    leg(2.5, 0.94);
    // head, trunk, tusk, ear
    _dot(canvas, g.translate(8.4, -13.6), 4, hide);
    _line
      ..color = hide
      ..strokeWidth = 2.4;
    canvas.drawPath(
      Path()
        ..moveTo(g.dx + 10.8, g.dy - 12.6)
        ..cubicTo(g.dx + 13, g.dy - 8, g.dx + 10.6, g.dy - 4, g.dx + 13.4, g.dy - 3.4),
      _line,
    );
    _line
      ..color = const Color(0xFFD9D0B6)
      ..strokeWidth = 1;
    canvas.drawPath(
      Path()
        ..moveTo(g.dx + 9.4, g.dy - 10.4)
        ..quadraticBezierTo(g.dx + 11.6, g.dy - 7, g.dx + 14.2, g.dy - 9),
      _line,
    );
    _shaded(canvas, [
      g.translate(4.2, -16.6),
      g.translate(8, -15.6),
      g.translate(7.6, -10.4),
      g.translate(5.4, -8.6),
      g.translate(3.6, -12.4),
    ], ModelPainter._shade(hide, 0.88));
    _dot(canvas, g.translate(9.8, -14.6), 0.55, _rubber);
    // saddle cloth and girth
    _shaded(canvas, [
      g.translate(-6.4, -16.6),
      g.translate(1.6, -16.6),
      g.translate(1.2, -10.4),
      g.translate(-6, -10.4),
    ], Color.lerp(owner, const Color(0xFF2E2823), 0.55)!);
    _stroke(canvas, g.translate(-6, -11.8), g.translate(1.3, -11.8), _cloth(owner), 0.9);
    _stroke(canvas, g.translate(-6, -10.6), g.translate(1.2, -10.6), _bronze, 0.8);
    _stroke(canvas, g.translate(-2.4, -10.4), g.translate(-2.4, -6.6), _leather, 0.9);
    // the spearman stands in the tower: its wall hides him to the waist
    void man(Offset seat) {
      _stroke(canvas, seat, seat.translate(0, -3), _leather, 2.4);
      _dot(canvas, seat.translate(0, -4.2), 1.3, _flesh);
      _dot(canvas, seat.translate(0, -5.1), 1, _bronze);
    }

    man(g.translate(-2.6, -20.6));
    _shaded(canvas, [
      g.translate(-7, -21.8),
      g.translate(2, -21.8),
      g.translate(1.4, -16),
      g.translate(-6.4, -16),
    ], _timber);
    for (final x in [-4.8, -2.4, 0.0]) {
      _stroke(canvas, g.translate(x, -21.5), g.translate(x, -16.4), _leather, 0.5);
    }
    _stroke(canvas, g.translate(-7.2, -21.9), g.translate(2.2, -21.9), _leather, 1.1);
    // his arm over the wall, the spear in his fist
    _stroke(canvas, g.translate(-2.4, -23.2), g.translate(0.2, -22.9), _leather, 1.2);
    _stroke(canvas, g.translate(-1.2, -21.2), g.translate(3.6, -28.6), _timber, 0.6);
    _stroke(canvas, g.translate(3.6, -28.6), g.translate(4.3, -29.7), _plate, 0.9);
    _dot(canvas, g.translate(0.2, -22.9), 0.8, _flesh);
    // the driver astride the neck, a leg down behind the ear
    man(g.translate(5.4, -16.4));
    _stroke(canvas, g.translate(5.4, -16.6), g.translate(6.8, -12.6), _leather, 1.3);
    return 28;
  }

  // Horsemen -------------------------------------------------------------------

  /// A horse with a seated rider: the rider in a leather jerkin with a sabre,
  /// the dragoon in a dark coat with a tricorn and a carbine, on a black
  /// horse, the knight in plate with a lance on a grey under a caparison.
  double _mounted(Canvas canvas, UnitType type, Offset g, Color owner) {
    final knight = type == UnitType.knight;
    final dragoon = type == UnitType.dragoon;
    final horse = knight
        ? const Color(0xFFB7B2A8)
        : dragoon
            ? const Color(0xFF3A3430)
            : const Color(0xFF6E4A30);
    final mane = ModelPainter._shade(horse, knight ? 0.7 : 0.45);
    _unitShadowUnder(canvas, g);
    // a leg: from the body over knee or hock to the hoof
    void leg(List<(double, double)> j, double f) {
      final c = ModelPainter._shade(horse, f);
      _stroke(canvas, g.translate(j[0].$1, j[0].$2), g.translate(j[1].$1, j[1].$2), c, 2.1);
      _stroke(canvas, g.translate(j[1].$1, j[1].$2), g.translate(j[2].$1, j[2].$2), c, 1.3);
      _stroke(canvas, g.translate(j[2].$1 - 0.3, -0.3), g.translate(j[2].$1 + 1, -0.3), _rubber, 1.2);
    }

    leg([(-5, -9), (-6.6, -4.6), (-5.6, -0.6)], 0.62);
    leg([(4.2, -9), (5.6, -4.8), (5, -0.6)], 0.62);
    // tail
    _line
      ..color = mane
      ..strokeWidth = 2.2;
    canvas.drawPath(
        Path()
          ..moveTo(g.dx - 7.6, g.dy - 11.4)
          ..quadraticBezierTo(g.dx - 11.6, g.dy - 10, g.dx - 10.6, g.dy - 3.6),
        _line);
    // body, neck and head in one outline
    final body = Path()
      ..moveTo(g.dx - 8, g.dy - 11)
      ..cubicTo(g.dx - 7, g.dy - 13.6, g.dx - 2, g.dy - 11.4, g.dx + 2.6, g.dy - 12.4)
      ..lineTo(g.dx + 7, g.dy - 18.6)
      ..lineTo(g.dx + 8, g.dy - 20.6)
      ..lineTo(g.dx + 8.8, g.dy - 18.8)
      ..lineTo(g.dx + 12.6, g.dy - 14.4)
      ..quadraticBezierTo(g.dx + 12.4, g.dy - 12.6, g.dx + 10.8, g.dy - 13.2)
      ..lineTo(g.dx + 8.4, g.dy - 14.8)
      ..cubicTo(g.dx + 7.6, g.dy - 11.4, g.dx + 7.4, g.dy - 8.4, g.dx + 4.6, g.dy - 7.4)
      ..cubicTo(g.dx + 1, g.dy - 6.2, g.dx - 3, g.dy - 7.6, g.dx - 5.4, g.dy - 7.2)
      ..cubicTo(g.dx - 8.4, g.dy - 7, g.dx - 9, g.dy - 9.6, g.dx - 8, g.dy - 11)
      ..close();
    canvas.drawPath(
        body,
        Paint()
          ..isAntiAlias = true
          ..shader = ui.Gradient.linear(g.translate(0, -18), g.translate(0, -6),
              [ModelPainter._shade(horse, 1.16), ModelPainter._shade(horse, 0.74)]));
    _stroke(canvas, g.translate(2.8, -12.8), g.translate(7.4, -19.2), mane, 1.5);
    _dot(canvas, g.translate(9.4, -17), 0.45, _rubber);
    leg([(-6.4, -9), (-8, -4.4), (-7.4, -0.6)], 0.9);
    leg([(3, -8.6), (3.4, -4.6), (2.8, -0.6)], 0.9);
    if (knight) {
      _shaded(canvas, [g.translate(-8, -11.2), g.translate(3.4, -12), g.translate(4, -5.6), g.translate(-8.4, -5.6)],
          Color.lerp(owner, const Color(0xFF2E2823), 0.58)!);
      _stroke(canvas, g.translate(-8.3, -5.8), g.translate(4, -5.8), _bronze, 0.8);
    } else {
      // the saddle cloth with its edge in the owner's colour
      _shaded(canvas, [g.translate(-4.6, -12), g.translate(1.4, -12), g.translate(2, -8.8), g.translate(-4.8, -8.8)],
          _leather);
      _stroke(canvas, g.translate(-4.8, -8.9), g.translate(2, -8.9), _cloth(owner), 1.1);
    }
    // the rider: seated, the near leg down the flank into the stirrup
    final coat = knight
        ? _plate
        : dragoon
            ? const Color(0xFF3F4956)
            : const Color(0xFF6B5A40);
    final hip = g.translate(-1.6, -12.4);
    final chest = hip.translate(0.5, -5.2);
    if (dragoon) {
      // the carbine slung on his back: drawn first, the muzzle past his head
      _stroke(canvas, chest.translate(-4.4, 4), chest.translate(-3.4, 0), _timber, 1.4);
      _stroke(canvas, chest.translate(-3.4, 0), chest.translate(-2.8, -6), _gunMetal, 0.9);
    }
    _shaded(canvas, [
      hip.translate(-1.9, 0.3),
      chest.translate(-2.4, -0.3),
      chest.translate(2.2, -0.3),
      hip.translate(1.8, 0.3),
    ], coat);
    final knee = g.translate(1.4, -10.2), foot = g.translate(0.2, -6.4);
    _stroke(canvas, hip.translate(0, -0.4), knee, ModelPainter._shade(coat, 0.62), 2.1);
    _stroke(canvas, knee, foot, _leather, 1.6);
    _stroke(canvas, foot, foot.translate(1.6, 0.1), _rubber, 1.1);
    _stroke(canvas, hip.translate(-1.8, -1.2), hip.translate(1.8, -1.2), _cloth(owner), 1.3);
    final head = chest.translate(0.3, -2.4);
    _dot(canvas, head, 1.65, _flesh);
    if (dragoon) {
      _fill(canvas, [head.translate(-3, -0.8), head.translate(3, -0.8), head.translate(0, -3.4)],
          const Color(0xFF23211E));
    } else {
      _p.color = knight ? _plate : _iron;
      canvas.drawArc(Rect.fromCircle(center: head.translate(0, -0.1), radius: 2.1), math.pi, math.pi, true, _p);
      if (knight) {
        // a short plume on the crown, its tip in the owner's colour
        _stroke(canvas, head.translate(-0.1, -2), head.translate(-0.8, -2.9), _iron, 1.6);
        _dot(canvas, head.translate(-1, -3.1), 0.8, _cloth(owner));
      }
    }
    final hand = chest.translate(3.4, 2.6);
    _stroke(canvas, chest.translate(0.6, 0.6), hand, ModelPainter._shade(coat, 0.8), 1.4);
    _stroke(canvas, hand, g.translate(8.6, -15.4), _leather, 0.5);
    if (knight) {
      final tip = hand.translate(5, -14);
      _stroke(canvas, hand.translate(-2.2, 6), tip, _timber, 0.9);
      _fill(canvas, [tip.translate(-0.8, 0.2), tip.translate(0.8, 0.5), tip.translate(0.9, -2.8)], _plate);
    } else if (!dragoon) {
      _stroke(canvas, hand, hand.translate(2.6, -7.4), _plate, 0.9);
    }
    _dot(canvas, hand, 0.8, _flesh);
    return 25;
  }

  /// The shadow of a horse, right under its hooves.
  void _unitShadowUnder(Canvas canvas, Offset g) {
    _p
      ..style = PaintingStyle.fill
      ..color = Ui3dTheme.shadow;
    canvas.drawOval(Rect.fromCenter(center: g.translate(-0.5, -0.2), width: 19, height: 5.4), _p);
  }

  // Foot troops ----------------------------------------------------------------

  /// A gunner and a loader kneeling behind a machine gun on its tripod.
  double _machineGunTeam(Canvas canvas, Offset g, Color owner) {
    _soldier(canvas, g.translate(-9, -3), _khaki, owner, helmet: _oliveDrab, lean: 2, kneel: true);
    _soldier(canvas, g.translate(-3, 1), _olive, owner, helmet: _oliveDrab, lean: 2.2, kneel: true);
    final mount = g.translate(6.5, -6.4);
    for (final foot in [const Offset(3.5, 1.5), const Offset(11.5, 0.5), const Offset(8, -3)]) {
      _stroke(canvas, mount, g + foot, _gunMetal, 0.8);
    }
    _tube(canvas, mount.translate(-4.5, 0.4), mount.translate(1.8, -0.4), 2.4);
    _tube(canvas, mount.translate(1.8, -0.4), mount.translate(8, -1.6), 1.3);
    _shaded(canvas, [g.translate(2, -1), g.translate(5.6, -1), g.translate(5.6, 1.8), g.translate(2, 1.8)], _oliveDrab);
    _stroke(canvas, mount.translate(-1, 0.8), g.translate(4, -1), _bronze, 0.8);
    return 17;
  }

  /// A burgonet, a steel breastplate and a pike nearly twice his height.
  double _pikeman(Canvas canvas, Offset g, Color owner) {
    final hands = _soldier(canvas, g.translate(-2, 0), const Color(0xFF6B5C43), owner, helmet: _plate);
    _shaded(canvas, [
      g.translate(-4, -13.2),
      g.translate(0, -13.2),
      g.translate(-0.4, -8.4),
      g.translate(-3.6, -8.4),
    ], _plate);
    _stroke(canvas, g.translate(-2.4, -17.6), g.translate(-1.2, -18.8), _plate, 1);
    final dir = const Offset(0.46, -0.89);
    final butt = hands - dir * 8, head = hands + dir * 20;
    _stroke(canvas, butt, head, _timber, 0.9);
    _fill(canvas, [head + const Offset(-1, -0.4), head + const Offset(0.8, 0.5), head + dir * 3.6], _plate);
    _fill(canvas, [head, head + const Offset(-5.5, 1.6), head - dir * 3.4], _cloth(owner));
    _dot(canvas, hands, 0.9, _flesh);
    return 29;
  }

  /// A curved rectangular shield with its boss, a crested helmet, a heavy
  /// javelin.
  double _legionary(Canvas canvas, Offset g, Color owner) {
    _soldier(canvas, g.translate(-2, 0), const Color(0xFF7A4A3C), owner, helmet: _bronze);
    _shaded(canvas, [
      g.translate(-4.4, -13.2),
      g.translate(0.2, -13.2),
      g.translate(-0.2, -8.6),
      g.translate(-4, -8.6),
    ], _plate);
    for (final y in [-11.8, -10.2]) {
      _stroke(canvas, g.translate(-4.2, y), g.translate(0, y), _iron, 0.4);
    }
    // a short, dense tuft of horsehair on the helmet
    for (final (dx, dy) in [(-1.3, -1.1), (-0.7, -1.5), (0.0, -1.7), (0.7, -1.5), (1.3, -1.1)]) {
      _stroke(canvas, g.translate(-1.7, -17.6), g.translate(-1.7 + dx, -17.6 + dy), const Color(0xFF80302A), 1.1);
    }
    // the javelin in the other hand, held upright behind him
    final fist = g.translate(-6.6, -9.6);
    _stroke(canvas, g.translate(-3.4, -12.8), fist, const Color(0xFF6A4034), 1.4);
    _stroke(canvas, fist.translate(-0.6, 8.6), fist.translate(0.8, -13), _timber, 0.8);
    _stroke(canvas, fist.translate(0.8, -13), fist.translate(1.1, -17.4), _iron, 0.9);
    _dot(canvas, fist, 1, _flesh);
    final shield = Path()
      ..moveTo(g.dx + 0.4, g.dy - 12.6)
      ..quadraticBezierTo(g.dx + 3.8, g.dy - 14, g.dx + 7.2, g.dy - 12.6)
      ..lineTo(g.dx + 7.2, g.dy - 2.4)
      ..quadraticBezierTo(g.dx + 3.8, g.dy - 1, g.dx + 0.4, g.dy - 2.4)
      ..close();
    canvas.drawPath(
      shield,
      Paint()
        ..isAntiAlias = true
        ..shader = ui.Gradient.linear(g.translate(0.4, -8), g.translate(7.2, -8), [
          const Color(0xFF4A3A30),
          const Color(0xFF2E241E),
        ]),
    );
    _stroke(canvas, g.translate(3.8, -11.6), g.translate(3.8, -3.2), _cloth(owner), 3.4);
    _line
      ..color = _bronze
      ..strokeWidth = 0.7;
    canvas.drawPath(shield, _line);
    _stroke(canvas, g.translate(3.8, -13), g.translate(3.8, -2), _bronze, 0.5);
    _dot(canvas, g.translate(3.8, -7.5), 1.3, _plate);
    return 28;
  }

  /// A civilian in a long coat and cap with a rifle, beside a thicket.
  double _partisan(Canvas canvas, Offset g, Color owner) {
    final hands = _soldier(canvas, g.translate(-3, 0), const Color(0xFF5C4C38), owner, lean: 0.8);
    final head = g.translate(-1.9, -15.7);
    _stroke(canvas, head.translate(-1.8, -1.2), head.translate(1.6, -1.2), const Color(0xFF3C3F30), 1.7);
    _stroke(canvas, head.translate(1, -0.8), head.translate(3, -0.6), const Color(0xFF3C3F30), 0.8);
    _stroke(canvas, g.translate(-4.4, -13.2), g.translate(-0.6, -12.6), _cloth(owner), 1.6);
    _rifle(canvas, hands, length: 10);
    _fill(canvas, [
      for (final (dx, dy) in [
        (0.0, 0.4),
        (0.8, -3.2),
        (2.2, -2.0),
        (3.0, -5.4),
        (4.6, -3.0),
        (6.4, -6.0),
        (7.2, -3.2),
        (9.4, -4.6),
        (9.6, -1.8),
        (11.8, -2.2),
        (11.0, 0.6),
      ])
        g.translate(dx, dy),
    ], const Color(0xFF3B4A2A));
    for (final (dx, dy) in [(2.0, -3.6), (4.4, -4.4), (6.8, -4.2), (9.0, -3.0)]) {
      _stroke(canvas, g.translate(dx + 0.6, 0), g.translate(dx, dy), const Color(0xFF5A6A3A), 0.6);
    }
    return 19;
  }

  /// Dark kit, night-vision goggles, a short weapon with a long silencer.
  double _specialForces(Canvas canvas, Offset g, Color owner) {
    const kit = Color(0xFF34393A);
    final hands = _soldier(canvas, g.translate(-2, 0), kit, owner, helmet: const Color(0xFF2A2E2D), lean: 1.8);
    final head = g.translate(0.1, -15.7);
    _stroke(canvas, head.translate(0.4, -0.1), head.translate(3, -0.1), _rubber, 1.6);
    _dot(canvas, head.translate(3, -0.1), 0.55, const Color(0xFF86B58A));
    _shaded(canvas, [
      g.translate(-5.6, -13),
      g.translate(-2.8, -13.4),
      g.translate(-2.6, -8),
      g.translate(-5, -7.8),
    ], const Color(0xFF454A41));
    _stroke(canvas, g.translate(-2, -10.6), g.translate(1, -10.4), const Color(0xFF52574B), 2.2);
    _tube(canvas, hands.translate(-3, 0.6), hands.translate(4, -0.8), 1.8);
    _tube(canvas, hands.translate(4, -0.8), hands.translate(10, -2), 1.4, const Color(0xFF55595A));
    _stroke(canvas, hands.translate(0.6, 0), hands.translate(1.2, 3), _gunMetal, 1);
    return 19;
  }

  /// Two marines in a rubber landing craft in its bow wave.
  double _marines(Canvas canvas, Offset g, Color owner) {
    _p
      ..style = PaintingStyle.fill
      ..color = const Color(0x885E8FA6);
    canvas.drawOval(Rect.fromCenter(center: g.translate(0, -1), width: 28, height: 8), _p);
    for (final dx in [-6.0, 2.0]) {
      final hands = _soldier(
        canvas,
        g.translate(dx, -2.4),
        const Color(0xFF4F5B48),
        owner,
        helmet: const Color(0xFF454F3E),
        lean: 1,
        kneel: true,
      );
      _rifle(canvas, hands, length: 8);
    }
    final hull = [
      g.translate(-12, -5.6),
      g.translate(7, -5.6),
      g.translate(13.5, -4.6),
      g.translate(10.5, 0.4),
      g.translate(-11, 0.4),
      g.translate(-13, -3.4),
    ];
    _shaded(canvas, hull, const Color(0xFF3B403F));
    _tube(canvas, g.translate(-12, -5.6), g.translate(12.6, -4.9), 1.8, const Color(0xFF4A504F));
    _stroke(canvas, g.translate(-13.4, 0.2), g.translate(12, 0.8), const Color(0x99E8F0F2), 0.9);
    _stroke(canvas, g.translate(9, -0.2), g.translate(14, -3), const Color(0x99E8F0F2), 0.8);
    _pennon(canvas, g.translate(-11.6, -5.6), 11, owner);
    return 18;
  }

  /// A man in a belted trench coat and a brimmed hat, a case in his hand.
  double _spy(Canvas canvas, Offset g) {
    const coat = Color(0xFF7D6E54);
    const felt = Color(0xFF38332D);
    _stroke(canvas, g.translate(-1.2, -5), g.translate(-1.6, 0), felt, 1.7);
    _stroke(canvas, g.translate(1.1, -5), g.translate(1.7, 0), felt, 1.7);
    _stroke(canvas, g.translate(-2, 0), g.translate(-0.6, 0), _rubber, 1.2);
    _stroke(canvas, g.translate(1.3, 0), g.translate(2.8, 0), _rubber, 1.2);
    _shaded(canvas, [g.translate(-3.6, -4), g.translate(-2.6, -14), g.translate(2.4, -14), g.translate(3.4, -4)], coat);
    _stroke(canvas, g.translate(0.3, -13.6), g.translate(0.7, -4.2), ModelPainter._shade(coat, 0.65), 0.5);
    _stroke(canvas, g.translate(-2.9, -9), g.translate(2.7, -9), _leather, 1);
    _stroke(canvas, g.translate(-1.6, -14), g.translate(0.2, -11.6), ModelPainter._shade(coat, 1.25), 1);
    _stroke(canvas, g.translate(-2.4, -13), g.translate(-3.6, -8), ModelPainter._shade(coat, 0.75), 1.4);
    _stroke(canvas, g.translate(2.2, -13), g.translate(3.8, -8), ModelPainter._shade(coat, 0.9), 1.4);
    _shaded(canvas, [g.translate(2.6, -7.6), g.translate(7, -7.6), g.translate(7, -4), g.translate(2.6, -4)], _leather);
    final head = g.translate(0, -16.2);
    _dot(canvas, head, 1.65, _flesh);
    _stroke(canvas, head.translate(-3.2, -0.9), head.translate(3.2, -0.9), felt, 0.9);
    _shaded(canvas, [
      head.translate(-1.8, -1.2),
      head.translate(1.8, -1.2),
      head.translate(1.4, -3.6),
      head.translate(-1.4, -3.6),
    ], felt);
    return 21;
  }
}
