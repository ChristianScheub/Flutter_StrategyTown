part of 'models.dart';

/// Land units with a drawing of their own: what tells them apart at a small
/// size is the outline (long pike, big dish, raised barrel, elephant), and
/// every one carries the owner's colour. All face +x (down right), stand
/// still (so they can be drawn from sprites) and stay within about 28 x 26
/// base pixels, the box of the HUD's icons.
extension _LandUnitModels on ModelPainter {
  static const Color _track = Color(0xFF2E2E28);
  static const Color _olive = Color(0xFF6B7348);
  static const Color _darkOlive = Color(0xFF4F5A34);
  static const Color _sand = Color(0xFFB29A68);
  static const Color _gun = Color(0xFF33352F);
  static const Color _brass = Color(0xFFD9B45A);

  double _ownLandUnit(Canvas canvas, UnitType type, Offset g, Color owner, double t) {
    _unitShadow(canvas, g, switch (type) {
      UnitType.partisan || UnitType.spy || UnitType.legionary || UnitType.pikeman || UnitType.specialForces => 7,
      _ => 11,
    });
    final o = _Iso(g);
    return switch (type) {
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

  void _dot(Canvas canvas, Offset c, double r, Color color) {
    _p
      ..style = PaintingStyle.fill
      ..color = color;
    canvas.drawCircle(c, r, _p);
  }

  /// A tracked running gear with road wheels on the near side.
  void _tracks(Canvas canvas, _Iso o, double ax, double ay, {int wheels = 4}) {
    _box(canvas, o, ax, ay, 3.5, _track);
    for (var i = 0; i < wheels; i++) {
      final x = -ax * 0.82 + 1.64 * ax * i / (wheels - 1);
      _dot(canvas, o.p(x, ay, 1.6), 1.25, const Color(0xFF77776A));
    }
  }

  /// Big tyres on the near side of a wheeled vehicle.
  void _tyres(Canvas canvas, _Iso o, double ay, List<double> xs, [double r = 2.4]) {
    for (final x in xs) {
      final c = o.p(x, ay, r * 0.8);
      _dot(canvas, c, r, const Color(0xFF1E1E1C));
      _dot(canvas, c, r * 0.4, const Color(0xFF9A9A8E));
    }
  }

  /// The owner's mark: a square patch on the near side.
  void _patch(Canvas canvas, _Iso o, double ay, double x, double z, Color owner) =>
      _door(canvas, o, ay, x - 0.035, x + 0.035, z, z + 3, owner);

  void _barrel(Canvas canvas, Offset from, Offset to, double w) => _stroke(canvas, from, to, _gun, w);

  // Tanks ----------------------------------------------------------------------

  /// Small and nimble: short hull, little turret, thin gun, a tall aerial.
  double _lightTank(Canvas canvas, _Iso o, Color owner) {
    const hull = Color(0xFF8A9A52);
    _tracks(canvas, o, 0.12, 0.08, wheels: 3);
    _box(canvas, o, 0.11, 0.065, 3, hull, z0: 3.5);
    final turret = _Iso(o.p(-0.025, 0, 6.5));
    _box(canvas, turret, 0.045, 0.04, 3, ModelPainter._tint(hull, owner, 0.55));
    _barrel(canvas, o.p(0.02, 0, 8), o.p(0.19, 0, 8), 1.1);
    _stroke(canvas, o.p(-0.1, 0, 6), o.p(-0.14, 0, 22), ModelPainter._dark, 0.7);
    _fill(canvas, [o.p(-0.14, 0, 22), o.p(-0.08, 0, 20), o.p(-0.138, 0, 18.5)], owner);
    return 22;
  }

  /// The plain tank: one turret, one gun of middle length.
  double _mediumTank(Canvas canvas, _Iso o, Color owner) {
    _tracks(canvas, o, 0.16, 0.11);
    _box(canvas, o, 0.14, 0.09, 4, _olive, z0: 3);
    _box(canvas, _Iso(o.p(-0.02, 0, 7)), 0.07, 0.06, 3.5, ModelPainter._tint(_olive, owner, 0.45));
    _barrel(canvas, o.p(0.03, 0, 9), o.p(0.25, 0, 9), 1.7);
    return 13;
  }

  /// Tall and broad: side skirts, a big square turret, a thick short gun with
  /// a muzzle brake.
  double _heavyTank(Canvas canvas, _Iso o, Color owner) {
    _tracks(canvas, o, 0.2, 0.14, wheels: 5);
    _box(canvas, o, 0.2, 0.145, 4, _darkOlive, z0: 2.5);
    _box(canvas, o, 0.17, 0.11, 2, _darkOlive, z0: 6.5);
    final turret = _Iso(o.p(-0.04, 0, 8.5));
    _box(canvas, turret, 0.1, 0.09, 7, ModelPainter._tint(_darkOlive, owner, 0.4));
    _patch(canvas, turret, 0.09, 0, 2, owner);
    _box(canvas, _Iso(o.p(-0.08, 0, 15.5)), 0.035, 0.035, 2.5, ModelPainter._tint(_darkOlive, owner, 0.6));
    _barrel(canvas, o.p(0.06, 0, 12), o.p(0.24, 0, 12), 3.4);
    _barrel(canvas, o.p(0.23, 0, 12), o.p(0.28, 0, 12), 5);
    return 20;
  }

  /// Flat and modern, in desert camouflage: a wedge turret and a very long gun.
  double _battleTank(Canvas canvas, _Iso o, Color owner) {
    _tracks(canvas, o, 0.19, 0.12, wheels: 5);
    _box(canvas, o, 0.19, 0.11, 3, _sand, z0: 3.5);
    // wedge turret: high at the back, a point to the front
    final back = o.p(-0.12, -0.08, 11), left = o.p(-0.12, 0.08, 11), nose = o.p(0.13, 0.01, 9);
    _fill(canvas, [o.p(-0.12, 0.08, 6.5), o.p(0.13, 0.01, 6.5), nose, left], _sand);
    _fill(canvas, [o.p(-0.12, -0.08, 6.5), o.p(-0.12, 0.08, 6.5), left, back], ModelPainter._shade(_sand, 0.7));
    _fill(canvas, [back, left, nose], ModelPainter._shade(_sand, 1.15));
    _stroke(canvas, o.p(-0.09, -0.01, 11), o.p(0.0, 0.035, 10), const Color(0xFF6E5A34), 2);
    _door(canvas, o, 0.11, -0.12, -0.05, 3.5, 6, const Color(0xFF6E5A34));
    _patch(canvas, o, 0.11, 0.08, 3.5, owner);
    _barrel(canvas, o.p(0.1, 0, 8.6), o.p(0.36, 0, 9.4), 1.5);
    _barrel(canvas, o.p(0.22, 0, 9), o.p(0.27, 0, 9.1), 2.6);
    _stroke(canvas, o.p(-0.1, -0.05, 11), o.p(-0.14, -0.06, 19), ModelPainter._dark, 0.6);
    _dot(canvas, o.p(-0.06, -0.02, 12.5), 1.8, owner);
    return 19;
  }

  /// No turret: a low sloped box with a long gun straight out of its front.
  double _tankDestroyer(Canvas canvas, _Iso o, Color owner) {
    const hull = Color(0xFF5E6B3A);
    _tracks(canvas, o, 0.18, 0.11);
    // casemate: a ramp from the tall back down to the nose
    final a = o.p(-0.17, -0.1, 13), b = o.p(-0.17, 0.1, 13), c = o.p(-0.02, 0.1, 13), d = o.p(-0.02, -0.1, 13);
    final e = o.p(0.18, 0.1, 5), f = o.p(0.18, -0.1, 5);
    _fill(canvas, [o.p(-0.17, 0.1, 3.5), o.p(0.18, 0.1, 3.5), e, c, b], hull);
    _fill(canvas, [o.p(0.18, -0.1, 3.5), o.p(0.18, 0.1, 3.5), e, f], ModelPainter._shade(hull, 0.72));
    _fill(canvas, [c, e, f, d], ModelPainter._shade(hull, 1.3));
    _fill(canvas, [a, b, c, d], ModelPainter._shade(hull, 1.12));
    _door(canvas, o, 0.1, -0.15, -0.04, 6, 10, owner);
    _barrel(canvas, o.p(0.07, 0, 9.5), o.p(0.35, 0, 9.5), 1.9);
    _dot(canvas, o.p(0.07, 0, 9.5), 2.2, _track);
    return 15;
  }

  /// A tall gun house at the back and a long barrel raised high.
  double _selfPropelledGun(Canvas canvas, _Iso o, Color owner) {
    const hull = Color(0xFF75603F);
    _tracks(canvas, o, 0.18, 0.11);
    _box(canvas, o, 0.17, 0.1, 3, hull, z0: 3.5);
    final house = _Iso(o.p(-0.07, 0, 6.5));
    _box(canvas, house, 0.085, 0.085, 8, hull);
    _patch(canvas, house, 0.085, 0, 2.5, owner);
    _barrel(canvas, o.p(0.0, 0, 11), o.p(0.24, 0, 23), 2.4);
    _barrel(canvas, o.p(0.22, 0, 22), o.p(0.27, 0, 24.5), 3.8);
    return 25;
  }

  // Carriers and launchers -----------------------------------------------------

  /// A tall troop box on tracks, a small gun turret, a soldier looking out.
  double _mechanized(Canvas canvas, _Iso o, Color owner) {
    const hull = Color(0xFF7C8A55);
    _tracks(canvas, o, 0.18, 0.11);
    _box(canvas, o, 0.17, 0.1, 7.5, hull, z0: 3.5);
    for (final x in [-0.11, -0.05, 0.01]) {
      _door(canvas, o, 0.1, x - 0.012, x + 0.012, 7, 9);
    }
    _patch(canvas, o, 0.1, 0.11, 5.5, owner);
    final turret = _Iso(o.p(0.06, 0, 11));
    _box(canvas, turret, 0.05, 0.05, 3, ModelPainter._tint(hull, owner, 0.5));
    _barrel(canvas, o.p(0.1, 0, 12.5), o.p(0.27, 0, 12.5), 1);
    // the soldier in the rear hatch
    _dot(canvas, o.p(-0.11, 0, 13), 2.6, owner);
    _dot(canvas, o.p(-0.11, 0, 16.5), 1.9, ModelPainter._skin);
    _dot(canvas, o.p(-0.11, 0, 17.8), 1.8, _darkOlive);
    return 20;
  }

  /// A lorry: cab in front, open bed with soldiers standing in it.
  double _motorized(Canvas canvas, _Iso o, Color owner) {
    const paint = Color(0xFF68744A);
    _box(canvas, o, 0.19, 0.09, 2, _track, z0: 2);
    _box(canvas, _Iso(o.p(-0.07, 0, 0)), 0.12, 0.095, 4, ModelPainter._wood, z0: 4);
    for (final (x, y) in [(-0.13, -0.03), (-0.04, -0.03), (-0.09, 0.04)]) {
      final at = o.p(x, y, 8);
      _stroke(canvas, at, at.translate(0, -4), ModelPainter._shade(owner, 0.85), 3.6);
      _dot(canvas, at.translate(0, -7), 1.9, ModelPainter._skin);
      _dot(canvas, at.translate(0, -8.4), 2, _darkOlive);
    }
    _door(canvas, o, 0.095, -0.19, 0.05, 4, 8, ModelPainter._shade(ModelPainter._wood, 1.15));
    final cab = _Iso(o.p(0.11, 0, 0));
    _box(canvas, cab, 0.055, 0.09, 8, paint, z0: 4);
    _door(canvas, cab, 0.09, -0.03, 0.03, 8, 11, const Color(0xFFBFD8E6));
    _doorRight(canvas, cab, 0.055, -0.07, 0.07, 8, 11, const Color(0xFF8FB0C4));
    _box(canvas, _Iso(o.p(0.19, 0, 0)), 0.03, 0.07, 3, paint, z0: 4);
    _tyres(canvas, o, 0.095, [-0.12, 0.13], 2.7);
    return 21;
  }

  /// Wheels, sloped plates, a round turret: no tracks.
  double _armouredCar(Canvas canvas, _Iso o, Color owner) {
    const paint = Color(0xFF7D8890);
    _box(canvas, o, 0.17, 0.09, 4, paint, z0: 3);
    _box(canvas, _Iso(o.p(-0.02, 0, 7)), 0.09, 0.075, 3, paint);
    _fill(canvas, [o.p(0.07, -0.075, 10), o.p(0.07, 0.075, 10), o.p(0.17, 0.09, 7), o.p(0.17, -0.09, 7)],
        ModelPainter._shade(paint, 1.3));
    _box(canvas, _Iso(o.p(-0.03, 0, 10)), 0.055, 0.05, 3.5, ModelPainter._tint(paint, owner, 0.7));
    _barrel(canvas, o.p(0.02, 0, 12), o.p(0.2, 0, 12), 1.1);
    _tyres(canvas, o, 0.1, [-0.12, 0.0, 0.12], 2.7);
    return 17;
  }

  /// A lorry with two big white missiles pointing up and forward.
  double _samLauncher(Canvas canvas, _Iso o, Color owner) {
    const paint = Color(0xFF626B52);
    _box(canvas, o, 0.18, 0.09, 3, paint, z0: 3);
    _box(canvas, _Iso(o.p(0.12, 0, 6)), 0.05, 0.085, 5, ModelPainter._tint(paint, owner, 0.35));
    _barrel(canvas, o.p(-0.04, 0, 6), o.p(-0.04, 0, 12), 2.5);
    for (final y in [-0.07, 0.05]) {
      final tail = o.p(-0.15, y, 9), nose = o.p(0.1, y, 22);
      final tip = Offset.lerp(tail, nose, 0.78)!;
      _stroke(canvas, tail, tip, const Color(0xFFF2F2EE), 2.8);
      _stroke(canvas, tip, nose, const Color(0xFFD7263D), 2);
      _stroke(canvas, tail, tail.translate(-2.5, -1.5), owner, 1.6);
      _stroke(canvas, tail, tail.translate(1, 2.5), owner, 1.6);
    }
    _tyres(canvas, o, 0.095, [-0.12, 0.0, 0.13]);
    return 24;
  }

  /// A lorry with a tilted crate of many tubes.
  double _rocketLauncher(Canvas canvas, _Iso o, Color owner) {
    const paint = Color(0xFF6B5A3C);
    _box(canvas, o, 0.18, 0.09, 3, paint, z0: 3);
    _box(canvas, _Iso(o.p(0.12, 0, 6)), 0.05, 0.085, 5, ModelPainter._tint(paint, owner, 0.35));
    const y = 0.08;
    final side = [o.p(-0.17, y, 7), o.p(0.06, y, 14), o.p(0.02, y, 22), o.p(-0.21, y, 15)];
    _fill(canvas, side, _darkOlive);
    _fill(canvas, [side[3], side[2], o.p(0.02, -y, 22), o.p(-0.21, -y, 15)], ModelPainter._shade(_darkOlive, 1.3));
    final face = [o.p(0.06, y, 14), o.p(0.06, -y, 14), o.p(0.02, -y, 22), o.p(0.02, y, 22)];
    _fill(canvas, face, const Color(0xFF9AA374));
    for (final u in [0.25, 0.75]) {
      for (final v in [0.2, 0.5, 0.8]) {
        final left = Offset.lerp(face[0], face[1], v)!, up = Offset.lerp(face[3], face[2], v)!;
        _dot(canvas, Offset.lerp(left, up, u)!, 1.3, const Color(0xFFE0592A));
      }
    }
    _stroke(canvas, side[0], side[1], owner, 1.6);
    _tyres(canvas, o, 0.095, [-0.12, 0.0, 0.13]);
    return 24;
  }

  /// Twin guns pointing at the sky over a small turret.
  double _mobileFlak(Canvas canvas, _Iso o, Color owner) {
    const paint = Color(0xFF66737A);
    _tracks(canvas, o, 0.16, 0.11);
    _box(canvas, o, 0.15, 0.1, 3.5, paint, z0: 3.5);
    for (final y in [-0.07, 0.07]) {
      _barrel(canvas, o.p(0.0, y, 11), o.p(0.11, y, 25), 1.6);
      _dot(canvas, o.p(0.11, y, 25), 1.4, const Color(0xFFFFC107));
    }
    final turret = _Iso(o.p(-0.04, 0, 7));
    _box(canvas, turret, 0.07, 0.06, 5.5, ModelPainter._tint(paint, owner, 0.55));
    return 26;
  }

  /// A lorry carrying a big dish.
  double _mobileRadar(Canvas canvas, _Iso o, Color owner) {
    const paint = Color(0xFF6B7348);
    _box(canvas, o, 0.18, 0.09, 3, paint, z0: 3);
    _box(canvas, _Iso(o.p(0.12, 0, 6)), 0.05, 0.085, 5, ModelPainter._tint(paint, owner, 0.5));
    _barrel(canvas, o.p(-0.06, 0, 6), o.p(-0.06, 0, 13), 2);
    final c = o.p(-0.06, 0, 17);
    _p
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFE8ECEF);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-0.45);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 17, height: 11), _p);
    _p.color = const Color(0xFFAAB4BC);
    canvas.drawOval(Rect.fromCenter(center: const Offset(0.8, -0.6), width: 13, height: 7.5), _p);
    canvas.restore();
    _stroke(canvas, c, c.translate(-3, -7), ModelPainter._dark, 0.9);
    _dot(canvas, c.translate(-3, -7), 1.7, owner);
    _tyres(canvas, o, 0.095, [-0.12, 0.0, 0.13]);
    return 26;
  }

  // Guns -----------------------------------------------------------------------

  /// A towed gun: two trails on the ground, a shield, a long barrel up high.
  double _howitzer(Canvas canvas, _Iso o, Color owner) {
    _stroke(canvas, o.p(-0.02, 0, 5), o.p(-0.26, 0.1, 0.5), _darkOlive, 2);
    _stroke(canvas, o.p(-0.02, 0, 5), o.p(-0.22, -0.1, 0.5), _darkOlive, 2);
    _tyres(canvas, o, -0.09, [0.02], 3.6);
    _barrel(canvas, o.p(-0.06, 0, 6), o.p(0.25, 0, 20), 2.6);
    _barrel(canvas, o.p(0.23, 0, 19), o.p(0.28, 0, 21.3), 4);
    _barrel(canvas, o.p(-0.04, 0, 7), o.p(0.07, 0, 12), 4.4);
    _fill(canvas, [o.p(0.02, -0.08, 4), o.p(0.02, 0.08, 4), o.p(0.02, 0.08, 13), o.p(0.02, -0.08, 13)], _olive);
    _patch(canvas, o, 0.08, 0.02, 7, owner);
    _barrel(canvas, o.p(0.02, 0, 9.5), o.p(0.12, 0, 14), 2.6);
    _tyres(canvas, o, 0.1, [0.02], 3.6);
    return 22;
  }

  /// A wide shield with a flat long barrel, and the gunner kneeling behind.
  double _antiTankGun(Canvas canvas, Offset g, _Iso o, Color owner) {
    _stroke(canvas, o.p(-0.02, 0, 4), o.p(-0.22, 0.02, 0.5), _darkOlive, 2);
    final head = g.translate(-8, -11);
    _stroke(canvas, g.translate(-8, -2), head.translate(0, 2), owner, 4.5);
    _dot(canvas, head, 2.3, ModelPainter._skin);
    _dot(canvas, head.translate(0, -1.2), 2.4, _darkOlive);
    _tyres(canvas, o, -0.11, [0.0], 2.6);
    final shield = [o.p(0.01, -0.14, 3), o.p(0.01, 0.14, 3), o.p(-0.02, 0.14, 11), o.p(-0.02, -0.14, 11)];
    _fill(canvas, shield, _olive);
    _stroke(canvas, shield[3], shield[2], ModelPainter._shade(_olive, 1.4), 1);
    _dot(canvas, o.p(0.0, 0.07, 6.5), 2, owner);
    _barrel(canvas, o.p(0.0, 0, 7), o.p(0.34, 0, 7), 1.4);
    _barrel(canvas, o.p(0.31, 0, 7), o.p(0.35, 0, 7), 2.6);
    _tyres(canvas, o, 0.12, [0.0], 2.6);
    return 14;
  }

  /// A mortar beside yellow-banded gas shells, with a green cloud.
  double _gasArtillery(Canvas canvas, _Iso o, Color owner) {
    _box(canvas, _Iso(o.p(0.02, 0, 0)), 0.09, 0.08, 2.5, ModelPainter._wood);
    _patch(canvas, o, 0.08, 0.02, 0, owner);
    _barrel(canvas, o.p(0.0, 0, 4), o.p(0.12, 0, 14), 5.5);
    _stroke(canvas, o.p(0.12, 0, 14), o.p(0.135, 0, 15.2), const Color(0xFF16160F), 4);
    for (final (x, y) in [(-0.17, -0.02), (-0.12, 0.08)]) {
      final foot = o.p(x, y, 1);
      _stroke(canvas, foot, foot.translate(0, -7), const Color(0xFF5C6B2E), 4);
      _stroke(canvas, foot.translate(-1.8, -4), foot.translate(1.8, -4), const Color(0xFFF4D03F), 1.6);
    }
    final mouth = o.p(0.16, 0, 18);
    for (final (dx, dy, r) in [(0.0, 0.0, 3.0), (3.0, -3.0, 3.8), (-1.5, -5.0, 3.0)]) {
      _dot(canvas, mouth.translate(dx, dy), r, const Color(0xCC9CCC3C));
    }
    return 27;
  }

  /// A wooden frame on wheels, a throwing arm with a boulder high behind.
  double _catapult(Canvas canvas, _Iso o, Color owner) {
    _tyresWood(canvas, o, -0.1, [-0.11, 0.11]);
    _box(canvas, o, 0.17, 0.085, 3, ModelPainter._wood, z0: 3);
    for (final y in [-0.07, 0.07]) {
      _stroke(canvas, o.p(0.07, y, 6), o.p(0.04, 0, 15), const Color(0xFF6B4528), 2);
    }
    _stroke(canvas, o.p(0.04, -0.07, 14), o.p(0.04, 0.07, 14), const Color(0xFF6B4528), 2.2);
    _stroke(canvas, o.p(0.1, 0, 6), o.p(-0.17, 0, 21), const Color(0xFFC08A52), 2.4);
    _dot(canvas, o.p(-0.18, 0, 23.5), 3.4, const Color(0xFF8E8A80));
    _dot(canvas, o.p(-0.19, 0, 24.5), 1.6, const Color(0xFFC4C0B4));
    _fill(canvas, [o.p(0.14, 0, 6), o.p(0.14, 0, 13), o.p(0.24, 0, 11)], owner);
    _tyresWood(canvas, o, 0.1, [-0.11, 0.11]);
    return 27;
  }

  void _tyresWood(Canvas canvas, _Iso o, double ay, List<double> xs) {
    for (final x in xs) {
      _wheel(canvas, o.p(x, ay, 0), 2.8);
    }
  }

  /// A big grey elephant with tusks and a tower in the owner's colour.
  double _warElephant(Canvas canvas, Offset g, Color owner, double t) {
    const hide = Color(0xFF8C8C94);
    for (final (dx, c) in [(-7.0, 0.7), (4.0, 0.7), (-4.0, 0.9), (7.0, 0.9)]) {
      _stroke(canvas, g.translate(dx, -1.5), g.translate(dx, -8), ModelPainter._shade(hide, c), 3);
    }
    _p
      ..style = PaintingStyle.fill
      ..color = hide;
    canvas.drawOval(Rect.fromLTRB(g.dx - 10.5, g.dy - 17, g.dx + 7, g.dy - 5), _p);
    _stroke(canvas, g.translate(-10, -12), g.translate(-12.5, -6), ModelPainter._shade(hide, 0.7), 1);
    // head, ear, trunk, tusk
    _dot(canvas, g.translate(8, -13), 4.8, hide);
    _dot(canvas, g.translate(5.6, -12.4), 3.6, ModelPainter._shade(hide, 0.78));
    _line
      ..color = hide
      ..strokeWidth = 2.6;
    canvas.drawPath(
        Path()
          ..moveTo(g.dx + 11, g.dy - 12)
          ..quadraticBezierTo(g.dx + 14.5, g.dy - 6, g.dx + 12, g.dy - 3),
        _line);
    _stroke(canvas, g.translate(9.5, -9.5), g.translate(13.5, -8), const Color(0xFFF6F0DC), 1.4);
    _dot(canvas, g.translate(9.6, -14.2), 0.8, ModelPainter._dark);
    // saddle cloth and tower
    _p
      ..style = PaintingStyle.fill
      ..color = owner;
    canvas.drawRect(Rect.fromLTRB(g.dx - 7, g.dy - 17, g.dx + 2, g.dy - 9), _p);
    _stroke(canvas, g.translate(-7, -9), g.translate(2, -9), _brass, 1.2);
    canvas.drawRect(Rect.fromLTRB(g.dx - 7.5, g.dy - 23, g.dx + 2.5, g.dy - 16.5), _p..color = ModelPainter._wood);
    canvas.drawRect(Rect.fromLTRB(g.dx - 7.5, g.dy - 23, g.dx + 2.5, g.dy - 21.5), _p..color = ModelPainter._shade(ModelPainter._wood, 1.3));
    _stroke(canvas, g.translate(-2.5, -20), g.translate(-2.5, -18.5), owner, 3);
    _dot(canvas, g.translate(-2.5, -25), 2, ModelPainter._skin);
    _stroke(canvas, g.translate(0, -22), g.translate(4.5, -27), ModelPainter._wood, 0.9);
    _dot(canvas, g.translate(4.5, -27), 1.2, ModelPainter._steel);
    return 28;
  }

  // Foot troops ----------------------------------------------------------------

  /// Two crouching soldiers and a gun on a tripod.
  double _machineGunTeam(Canvas canvas, Offset g, Color owner) {
    void crouched(Offset at) {
      _stroke(canvas, at, at.translate(2.5, -3), ModelPainter._dark, 2);
      _stroke(canvas, at.translate(0, -3), at.translate(1.5, -8), owner, 5);
      _dot(canvas, at.translate(2.2, -11), 2.3, ModelPainter._skin);
      _dot(canvas, at.translate(2.2, -12.4), 2.6, _darkOlive);
    }

    crouched(g.translate(-11, -2));
    crouched(g.translate(-4, 1));
    final mount = g.translate(6, -7);
    for (final foot in [const Offset(2, 2), const Offset(11, 1), const Offset(7, -3)]) {
      _stroke(canvas, mount, g + foot, _gun, 1.1);
    }
    _stroke(canvas, mount.translate(-5, 0), mount.translate(3, -1), _gun, 3.4);
    _stroke(canvas, mount.translate(3, -1), mount.translate(9, -2), _gun, 1.6);
    _stroke(canvas, mount.translate(-2, 1), mount.translate(-1, 6), _brass, 2);
    return 17;
  }

  /// A helmet, a breastplate and a pike far taller than the man.
  double _pikeman(Canvas canvas, Offset g, Color owner) {
    _figure(canvas, g.translate(-2, 0), owner, 0.95, hat: _Hat.helmet);
    _stroke(canvas, g.translate(-2, -12.5), g.translate(-2, -9.5), ModelPainter._steel, 4);
    _stroke(canvas, g.translate(-6, -19.4), g.translate(2, -19.4), ModelPainter._steel, 1);
    final butt = g.translate(-6, -1), head = g.translate(10, -24);
    _stroke(canvas, butt, head, ModelPainter._wood, 1.2);
    _fill(canvas, [head.translate(-1.8, -0.4), head.translate(0.8, 1.6), head.translate(2.6, -4.4)],
        const Color(0xFFDDE3E8));
    _fill(canvas, [head.translate(-1, 2), head.translate(-6, 3), head.translate(-3, 6)], owner);
    _dot(canvas, g.translate(1.4, -12.4), 1.3, ModelPainter._skin);
    return 28;
  }

  /// A tall square shield with a gold boss, a red crest and a javelin.
  double _legionary(Canvas canvas, Offset g, Color owner) {
    _stroke(canvas, g.translate(-5, -1), g.translate(-6.5, -25), ModelPainter._wood, 1);
    _stroke(canvas, g.translate(-6.5, -25), g.translate(-6.8, -28), ModelPainter._steel, 1.6);
    _figure(canvas, g.translate(-1, 0), owner, 1, hat: _Hat.helmet);
    _stroke(canvas, g.translate(-4.5, -21.6), g.translate(2.5, -21.6), const Color(0xFFD7263D), 2.4);
    final shield = RRect.fromRectAndRadius(Rect.fromLTRB(g.dx - 0.5, g.dy - 15, g.dx + 8.5, g.dy - 1),
        const Radius.circular(2.2));
    _p
      ..style = PaintingStyle.fill
      ..color = _brass;
    canvas.drawRRect(shield, _p);
    canvas.drawRRect(shield.deflate(1.1), _p..color = ModelPainter._shade(owner, 0.85));
    _stroke(canvas, g.translate(4, -13), g.translate(4, -3), _brass, 0.9);
    _stroke(canvas, g.translate(1.5, -8), g.translate(6.5, -8), _brass, 0.9);
    _dot(canvas, g.translate(4, -8), 1.7, const Color(0xFFF4E3A1));
    return 29;
  }

  /// A slouch cap, a rifle, and a bush to hide behind.
  double _partisan(Canvas canvas, Offset g, Color owner) {
    _figure(canvas, g.translate(-2, 0), const Color(0xFF6E5B3E), 1);
    final head = g.translate(-2, -17.6);
    _stroke(canvas, head.translate(-2.6, -2), head.translate(2.6, -2), const Color(0xFF3F4A2A), 2.4);
    _stroke(canvas, head.translate(1, -1.6), head.translate(4.6, -1.2), const Color(0xFF3F4A2A), 1.2);
    // neckerchief and armband in the owner's colour
    _stroke(canvas, g.translate(-4.4, -14.4), g.translate(0.4, -14.4), owner, 2.2);
    _stroke(canvas, g.translate(-5.6, -12), g.translate(-4.4, -12), owner, 3);
    _stroke(canvas, g.translate(-3, -8), g.translate(8, -17), const Color(0xFF3A2A18), 1.6);
    _stroke(canvas, g.translate(5, -14.6), g.translate(10, -18.6), _gun, 0.9);
    for (final (dx, dy, r, c) in [
      (3.0, -3.0, 4.0, 0xFF3F6B2E),
      (8.0, -2.0, 3.4, 0xFF35592A),
      (5.0, -6.0, 3.0, 0xFF548A38),
    ]) {
      _dot(canvas, g.translate(dx, dy), r, Color(c));
    }
    return 22;
  }

  /// Black gear, a mask with green night-vision lenses, a silenced rifle.
  double _specialForces(Canvas canvas, Offset g, Color owner) {
    const black = Color(0xFF23272B);
    _stroke(canvas, g.translate(-4, 0), g.translate(-1.5, -6), black, 2.4);
    _stroke(canvas, g.translate(4, 0), g.translate(1.5, -6), black, 2.4);
    _stroke(canvas, g.translate(0, -7), g.translate(0.6, -13), black, 6.4);
    _stroke(canvas, g.translate(-3, -12), g.translate(-3, -9), owner, 2);
    _dot(canvas, g.translate(1, -17), 3.2, black);
    _stroke(canvas, g.translate(0.5, -17.4), g.translate(4.4, -17.4), _track, 2.4);
    _dot(canvas, g.translate(2.2, -17.4), 0.9, const Color(0xFF6CFF6C));
    _dot(canvas, g.translate(4.4, -17.4), 0.9, const Color(0xFF6CFF6C));
    _stroke(canvas, g.translate(-2, -10), g.translate(7, -12), _gun, 2.4);
    _stroke(canvas, g.translate(7, -12), g.translate(13, -13.4), const Color(0xFF5A6066), 2.6);
    _stroke(canvas, g.translate(2, -10.6), g.translate(2.6, -7), _gun, 1.4);
    return 21;
  }

  /// Two men landing in a black rubber boat on a splash of water.
  double _marines(Canvas canvas, Offset g, Color owner) {
    _p
      ..style = PaintingStyle.fill
      ..color = const Color(0xAA5AB4E8);
    canvas.drawOval(Rect.fromCenter(center: g.translate(0, -1), width: 28, height: 9), _p);
    for (final dx in [-6.0, 2.5]) {
      final at = g.translate(dx, -5);
      _stroke(canvas, at, at.translate(0, -6), owner, 5.4);
      _dot(canvas, at.translate(0, -9.6), 2.5, ModelPainter._skin);
      _dot(canvas, at.translate(0, -11.2), 2.6, const Color(0xFFF4F4F0));
      _stroke(canvas, at.translate(0, -5), at.translate(7, -9), _gun, 1.3);
    }
    final boat = Path()
      ..moveTo(g.dx - 12, g.dy - 7)
      ..lineTo(g.dx + 7, g.dy - 7)
      ..quadraticBezierTo(g.dx + 16, g.dy - 6, g.dx + 9, g.dy - 1)
      ..lineTo(g.dx - 10, g.dy - 1)
      ..quadraticBezierTo(g.dx - 14, g.dy - 4, g.dx - 12, g.dy - 7)
      ..close();
    canvas.drawPath(boat, _p..color = const Color(0xFF2F3438));
    _stroke(canvas, g.translate(-11, -6), g.translate(10, -6), const Color(0xFF6A737A), 1.4);
    _stroke(canvas, g.translate(-13, 0), g.translate(12, 1), const Color(0xCCFFFFFF), 1);
    return 19;
  }

  /// A long trench coat, a wide hat and a magnifying glass; the owner's
  /// colour only as a hat band and a scarf.
  double _spy(Canvas canvas, Offset g) {
    const coat = Color(0xFFB08D57);
    _stroke(canvas, g.translate(-1.5, 0), g.translate(-1.5, -4), ModelPainter._dark, 1.8);
    _stroke(canvas, g.translate(1.5, 0), g.translate(1.5, -4), ModelPainter._dark, 1.8);
    _fill(canvas, [g.translate(-6, -3), g.translate(5, -3), g.translate(3, -15), g.translate(-4, -15)], coat);
    _fill(canvas, [g.translate(0, -3), g.translate(5, -3), g.translate(3, -15), g.translate(0, -15)],
        ModelPainter._shade(coat, 0.78));
    _stroke(canvas, g.translate(-4.4, -9), g.translate(3.6, -9), const Color(0xFF5B4328), 1.4);
    final head = g.translate(-0.5, -17.4);
    _dot(canvas, head, 2.6, ModelPainter._skin);
    _stroke(canvas, head.translate(-0.4, -0.2), head.translate(3, -0.2), ModelPainter._dark, 1.6);
    _stroke(canvas, head.translate(-5.2, -2), head.translate(5.2, -2), const Color(0xFF3A3330), 1.6);
    _fill(canvas,
        [head.translate(-3, -2), head.translate(3, -2), head.translate(2.2, -6), head.translate(-2.2, -6)],
        const Color(0xFF3A3330));
    final glass = g.translate(8.5, -12);
    _stroke(canvas, g.translate(3, -11), glass, ModelPainter._dark, 1.4);
    _dot(canvas, glass.translate(1, -2), 3.6, ModelPainter._dark);
    _dot(canvas, glass.translate(1, -2), 2.5, const Color(0xFFBFE3F5));
    return 25;
  }
}
