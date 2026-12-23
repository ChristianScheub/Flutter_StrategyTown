part of 'models.dart';

/// The buildings of the economy in each era. [e] is the era (1 to 6). Each
/// keeps the thing that names it in every era (the field rows of a farm, the
/// saw of a sawmill, what turns on a mill) and changes what it is built of.
extension _EraEconomy on ModelPainter {
  void _quad(Canvas canvas, _Iso o, double x0, double y0, double x1, double y1, double z, Color c) =>
      _fill(canvas, [o.p(x0, y0, z), o.p(x1, y0, z), o.p(x1, y1, z), o.p(x0, y1, z)], c);

  /// A low box with a ribbed lid: freight.
  void _container(Canvas canvas, _Iso o, double x, double y, Color c, {double z0 = 0, bool alongX = true}) {
    final at = _Iso(o.p(x, y), o.s);
    final ax = alongX ? 0.085 : 0.045, ay = alongX ? 0.045 : 0.085;
    _box(canvas, at, ax, ay, 6, c, z0: z0);
    if (!_fine) return;
    final ribs = Path();
    for (final u in _EraKit._spread(ax, 5)) {
      _segment(ribs, at.p(u, ay, z0), at.p(u, ay, z0 + 6));
    }
    _lines(canvas, ribs, const Color(0x33000000), 0.6);
  }

  /// Small clay jars.
  void _jars(Canvas canvas, _Iso o, List<(double, double)> at) {
    for (final (x, y) in at) {
      final p = o.p(x, y);
      _oval(canvas, p.translate(0, -3 * o.s), 4.6 * o.s, 6 * o.s, const Color(0xFFA9683F));
      _stroke(canvas, p.translate(-1.4 * o.s, -6.4 * o.s), p.translate(1.4 * o.s, -6.4 * o.s), const Color(0xFF7A4A2C), 1.6);
    }
  }

  /// Sacks, tied at the neck.
  void _sacks(Canvas canvas, _Iso o, List<(double, double)> at) {
    for (final (x, y) in at) {
      final p = o.p(x, y);
      _oval(canvas, p.translate(0, -3 * o.s), 5.5 * o.s, 6.5 * o.s, const Color(0xFFB3A27C));
      _stroke(canvas, p.translate(-1.2 * o.s, -6 * o.s), p.translate(1.2 * o.s, -6 * o.s), const Color(0xFF6B5B3D), 1);
    }
  }

  /// A metal silo with a cap.
  void _silo(Canvas canvas, _Iso o, double r, double h, Color c) {
    _drum(canvas, o, r, r, 0, h, c);
    _cone(canvas, o, r, h, r * 30, ModelPainter._shade(c, 0.85));
    if (!_fine) return;
    for (var z = 5.0; z < h - 1; z += 5) {
      _lines(canvas, Path()..addPolygon([o.p(-r * 0.71, r * 0.71, z), o.p(r * 0.71, r * 0.71, z), o.p(r * 0.71, -r * 0.71, z)], false),
          const Color(0x33000000), 0.6);
    }
  }

  /// An iron wheel with spokes seen face on.
  void _wheel(Canvas canvas, Offset c, double r, Color color, {double turn = 0.4}) {
    _line
      ..color = color
      ..strokeWidth = 1.3;
    canvas.drawCircle(c, r, _line);
    for (var i = 0; i < 4; i++) {
      final a = turn + i * math.pi / 4;
      final d = Offset(math.cos(a) * r, math.sin(a) * r);
      _stroke(canvas, c - d, c + d, color, 0.8);
    }
  }

  // Farm -------------------------------------------------------------------------

  double _farmOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    const a = 0.42;
    final (light, dark) = switch (e) {
      1 => (const Color(0xFFC2A766), const Color(0xFFAD9055)),
      2 => (const Color(0xFFA89852), const Color(0xFF85673F)),
      3 => (const Color(0xFFBDA562), const Color(0xFF7F8C4A)),
      4 => (const Color(0xFFB59B55), const Color(0xFF7A6242)),
      5 => (const Color(0xFFC0A84F), const Color(0xFFB49C47)),
      _ => (const Color(0xFF7F9456), const Color(0xFF6E8450)),
    };
    final rows = const [5, 4, 6, 9, 3, 8][e - 1];
    for (var i = 0; i < rows; i++) {
      final y0 = -a + i * 2 * a / rows, y1 = y0 + 2 * a / rows;
      _quad(canvas, o, -a, y0, a, y1, 0.5, i.isEven ? light : dark);
    }
    if (e != 6) {
      final stalks = Path();
      for (var i = 0; i < rows; i += e == 5 ? 1 : (e == 2 ? 2 : 1)) {
        final y = -a + (i + 0.5) * 2 * a / rows;
        for (var k = 0; k < 4; k++) {
          final p = o.p(-0.34 + k * 0.22, y, 0.5);
          _segment(stalks, p, p.translate(0, -3 * o.s));
        }
      }
      _lines(canvas, stalks, const Color(0xFF8C7A2C), 0.8);
    }
    final barn = _Iso(o.p(-0.27, -0.27), o.s);
    switch (e) {
      case 1:
        // ditches of water, a lever to lift it, a house of clay
        _quad(canvas, o, 0.0, -a, 0.045, a, 0.7, const Color(0xFF5E8590));
        _quad(canvas, o, -a, 0.02, a, 0.055, 0.7, const Color(0xFF5E8590));
        _body(canvas, barn, 1, 0.13, 0.11, 9);
        _jars(canvas, o, [(-0.08, -0.34), (-0.02, -0.3)]);
        final foot = o.p(0.24, -0.08), head = foot.translate(0, -15 * o.s);
        _stroke(canvas, foot, head, ModelPainter._wood, 1.6);
        _stroke(canvas, head.translate(-9 * o.s, 4 * o.s), head.translate(8 * o.s, -5 * o.s), ModelPainter._wood, 1.2);
        _stroke(canvas, head.translate(8 * o.s, -5 * o.s), foot.translate(8 * o.s, -3 * o.s), _beam, 0.5);
        _dot(canvas, foot.translate(8 * o.s, -3 * o.s), 2 * o.s, const Color(0xFFA9683F));
        _dot(canvas, head.translate(-9 * o.s, 4 * o.s), 2.2 * o.s, _rubble);
      case 2:
        _body(canvas, barn, 2, 0.13, 0.11, 9);
        for (final (x, y) in const [(0.2, -0.2), (0.32, -0.02)]) {
          final hay = _Iso(o.p(x, y), o.s);
          _drum(canvas, hay, 0.075, 0.075, 0, 5, _thatch);
          _cone(canvas, hay, 0.085, 5, 9, const Color(0xFFB59B55));
          _stroke(canvas, hay.p(0, 0, 13), hay.p(0, 0, 17), _beam, 0.8);
        }
        for (var x = -0.4; x <= 0.4; x += 0.1) {
          _stroke(canvas, o.p(x, a, 0), o.p(x, a, 4), ModelPainter._wood, 0.9);
        }
        _stroke(canvas, o.p(-a, a, 3), o.p(a, a, 3), ModelPainter._wood, 0.9);
      case 3:
        // hedged fields round a manor barn
        _body(canvas, barn, 3, 0.15, 0.12, 11, variant: 1);
        final second = _Iso(o.p(0.04, -0.32), o.s);
        _body(canvas, second, 3, 0.09, 0.09, 8, door: false, chimney: false);
        for (var i = 0; i <= 8; i++) {
          final k = -a + i * 2 * a / 8;
          for (final p in [o.p(k, a, 2), o.p(a, k, 2), o.p(0.06, k, 2)]) {
            _dot(canvas, p, 2.4 * o.s, const Color(0xFF55673C));
          }
        }
      case 4:
        // a brick barn, a grain silo and a steam traction engine
        _body(canvas, barn, 4, 0.13, 0.11, 10, chimney: false);
        _silo(canvas, _Iso(o.p(-0.04, -0.34), o.s), 0.07, 20, const Color(0xFF8B8E90));
        final engine = _Iso(o.p(0.18, 0.04), o.s);
        _box(canvas, engine, 0.11, 0.05, 6, _iron, z0: 3);
        _box(canvas, _Iso(engine.p(-0.08, 0), o.s), 0.045, 0.055, 9, _brickDark, z0: 5);
        _stroke(canvas, engine.p(0.07, 0, 9), engine.p(0.07, 0, 20), _iron, 2.4);
        for (var i = 0; i < 2; i++) {
          _dot(canvas, engine.p(0.07, 0, 20).translate(3.0 + i * 4, -3.0 - i * 2), 2.4 + i, const Color(0x88CFCBC4));
        }
        _wheel(canvas, engine.p(-0.07, 0.07, 5), 5 * o.s, _opening);
        _wheel(canvas, engine.p(0.08, 0.07, 3.4), 3.4 * o.s, _opening);
      case 5:
        // steel silos, a flat machine hall and a harvester
        _box(canvas, barn, 0.14, 0.09, 8, _concrete);
        _flatRoof(canvas, barn, 0.14, 0.09, 8, _concreteDark);
        _panel(canvas, _front(barn, 0.09), -0.09, 0.09, 0, 6, _band);
        for (final x in const [-0.05, 0.11]) {
          _silo(canvas, _Iso(o.p(x, -0.33), o.s), 0.07, 24, const Color(0xFFB9BEC0));
        }
        final combine = _Iso(o.p(0.14, 0.08), o.s);
        _quad(canvas, o, -a, 0.02, 0.02, 0.2, 0.8, const Color(0xFF8F7A45));
        _box(canvas, combine, 0.09, 0.07, 6, const Color(0xFF8E5A45), z0: 3);
        _box(canvas, _Iso(combine.p(0.01, -0.02), o.s), 0.04, 0.04, 5, _band, z0: 9);
        _box(canvas, _Iso(combine.p(-0.13, 0), o.s), 0.025, 0.11, 3.5, _concreteDark);
        _wheel(canvas, combine.p(-0.05, 0.08, 3), 3.6 * o.s, _opening);
        _wheel(canvas, combine.p(0.07, 0.08, 2.6), 2.8 * o.s, _opening);
      default:
        // glasshouses, drip lines and a solar roof
        for (final y in const [-0.2, 0.04, 0.28]) {
          const n = 6;
          Offset arc(double x, int i) {
            final k = math.pi * i / n;
            return o.p(x, y - 0.095 * math.cos(k), 10 * math.sin(k));
          }

          final x0 = y < -0.1 ? -0.1 : -0.36;
          for (var i = 0; i < n; i++) {
            _fill(canvas, [arc(x0, i), arc(x0, i + 1), arc(0.38, i + 1), arc(0.38, i)],
                ModelPainter._shade(const Color(0xFF9DB7BC), 0.82 + i * 0.06));
          }
          _fill(canvas, [for (var i = 0; i <= n; i++) arc(0.38, i)], const Color(0xFF7E9AA2));
          for (var k = 0; k <= 4; k++) {
            final x = x0 + (0.38 - x0) * k / 4;
            _lines(canvas, Path()..addPolygon([for (var i = 0; i <= n; i++) arc(x, i)], false), _composite, 0.8);
          }
        }
        // a tower of growing floors
        for (var i = 0; i < 4; i++) {
          final z = i * 8.0;
          _box(canvas, barn, 0.12, 0.1, 6.4, _glassBlue, z0: z);
          _panel(canvas, _front(barn, 0.1), -0.1, 0.1, z + 1, z + 3.2, const Color(0xFF6E8F55));
          _box(canvas, barn, 0.135, 0.115, 1.6, _composite, z0: z + 6.4);
        }
        _solar(canvas, barn, -0.12, 0.12, -0.1, 0.09, 33, 39);
        _glow(canvas, barn.p(0.135, 0.115, 2), barn.p(0.135, 0.115, 31));
    }
    _flag(canvas, barn.p(0.13, 0, const [11.0, 18.0, 18.0, 16.0, 10.0, 39.0][e - 1]), owner, t, height: 9);
    return const [20.0, 26.0, 24.0, 28.0, 32.0, 50.0][e - 1];
  }

  // Mine -------------------------------------------------------------------------

  void _rock(Canvas canvas, _Iso o) {
    _fill(canvas, [o.p(-0.42, 0.04), o.p(-0.3, -0.12, 15), o.p(-0.1, -0.1, 24), o.p(0.14, -0.14, 20), o.p(0.4, -0.05, 6),
      o.p(0.42, 0.04)], const Color(0xFF857E72));
    _fill(canvas, [o.p(-0.1, -0.1, 24), o.p(0.14, -0.14, 20), o.p(0.4, -0.05, 6), o.p(0.42, 0.04), o.p(0.1, 0.04, 14)],
        const Color(0xFF6C665C));
  }

  void _ore(Canvas canvas, _Iso o) {
    _dot(canvas, o.p(0.3, 0.2, 2), 3.5 * o.s, Ui3dTheme.stone);
    _dot(canvas, o.p(0.24, 0.28, 2), 2.8 * o.s, Ui3dTheme.stone);
    _dot(canvas, o.p(0.33, 0.29, 1.5), 2 * o.s, const Color(0xFF7A5A48));
  }

  void _rails(Canvas canvas, _Iso o) {
    _stroke(canvas, o.p(-0.04, 0.07), o.p(-0.04, 0.42), const Color(0xFF5B4D40), 0.8);
    _stroke(canvas, o.p(0.04, 0.07), o.p(0.04, 0.42), const Color(0xFF5B4D40), 0.8);
    final cart = _Iso(o.p(0, 0.3), o.s);
    _box(canvas, cart, 0.07, 0.05, 4, const Color(0xFF5E5148), z0: 1);
    _dot(canvas, cart.p(0, 0, 6), 2.2 * o.s, Ui3dTheme.iron);
  }

  /// A pit head: two lattice legs, a wheel and its rope.
  void _headframe(Canvas canvas, _Iso o, double h, Color c) {
    for (final y in const [-0.05, 0.05]) {
      _stroke(canvas, o.p(-0.11, y, 0), o.p(-0.02, y, h), c, 1.5);
      _stroke(canvas, o.p(0.11, y, 0), o.p(0.02, y, h), c, 1.5);
      _stroke(canvas, o.p(0.24, y, 0), o.p(0.02, y, h - 3), c, 1.2);
    }
    final brace = Path();
    for (var z = 5.0; z < h - 6; z += 7) {
      final w0 = 0.11 - 0.09 * z / h, w1 = 0.11 - 0.09 * (z + 7) / h;
      _segment(brace, o.p(-w0, 0.05, z), o.p(w1, 0.05, z + 7));
      _segment(brace, o.p(w0, 0.05, z), o.p(-w1, 0.05, z + 7));
    }
    if (_fine) _lines(canvas, brace, c, 0.7);
    _wheel(canvas, o.p(0, 0.06, h + 1), 6 * o.s, _opening);
    _stroke(canvas, o.p(0, 0.06, h - 5), o.p(0, 0.06, 6), _opening, 0.6);
  }

  double _mineOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.34, 0.1, 14);
    _rock(canvas, o);
    switch (e) {
      case 1:
        // two stone posts and a lintel, baskets of ore
        _panel(canvas, _front(o, 0.05), -0.09, 0.09, 0, 11, _opening);
        for (final x in const [-0.12, 0.12]) {
          _box(canvas, _Iso(o.p(x, 0.07), o.s), 0.035, 0.035, 12, _lime);
        }
        _box(canvas, _Iso(o.p(0, 0.07), o.s), 0.18, 0.045, 4, _lime, z0: 12);
        for (final (x, y) in const [(-0.26, 0.2), (-0.16, 0.3), (0.12, 0.3)]) {
          final basket = o.p(x, y);
          _oval(canvas, basket.translate(0, -2.5 * o.s), 7 * o.s, 5 * o.s, const Color(0xFF8C6E42));
          _oval(canvas, basket.translate(0, -4.5 * o.s), 6 * o.s, 2.6 * o.s, Ui3dTheme.stone);
        }
        _ore(canvas, o);
        _flag(canvas, o.p(0.18, 0.07, 16), owner, t, height: 9);
        return 29;
      case 2:
        // a timber frame and a great wooden winch wheel
        _panel(canvas, _front(o, 0.05), -0.1, 0.1, 0, 10, _opening);
        for (final x in const [-0.12, 0.12]) {
          _stroke(canvas, o.p(x, 0.07, 0), o.p(x, 0.07, 11), ModelPainter._wood, 2);
        }
        _stroke(canvas, o.p(-0.15, 0.07, 11), o.p(0.15, 0.07, 11), ModelPainter._wood, 2.2);
        _rails(canvas, o);
        final winch = _Iso(o.p(-0.28, 0.12), o.s);
        for (final x in const [-0.07, 0.07]) {
          _stroke(canvas, winch.p(x, 0, 0), winch.p(0, 0, 17), _beam, 1.8);
        }
        _wheel(canvas, winch.p(0, 0.02, 12), 8 * o.s, ModelPainter._wood);
        final roof = _Iso(o.p(-0.28, 0.12), o.s);
        _gable(canvas, roof, 0.11, 0.07, 22, 8, _thatch, _timberWall, over: 0);
        for (final x in const [-0.11, 0.11]) {
          _stroke(canvas, roof.p(x, 0.07, 0), roof.p(x, 0.07, 22), _beam, 1.2);
        }
        _ore(canvas, o);
        _flag(canvas, o.p(0.2, 0.06, 11), owner, t, height: 9);
        return 31;
      case 3:
        // a dressed stone portal and a horse winding house with a cone roof
        _panel(canvas, _front(o, 0.05), -0.16, 0.16, 0, 16, _quoin);
        _arch(canvas, _front(o, 0.055), 0, 0.09, 0, 14, _opening);
        _box(canvas, _Iso(o.p(0, 0.06), o.s), 0.18, 0.015, 3, _render, z0: 16);
        _rails(canvas, o);
        final gin = _Iso(o.p(-0.3, 0.16), o.s);
        for (var i = 0; i < 4; i++) {
          final k = -0.25 + i * 0.33;
          _stroke(canvas, gin.p(0.11 * math.cos(k * math.pi), 0.11 * math.sin(k * math.pi), 0),
              gin.p(0.11 * math.cos(k * math.pi), 0.11 * math.sin(k * math.pi), 10), ModelPainter._wood, 1.6);
        }
        _drum(canvas, gin, 0.05, 0.05, 0, 9, _beam);
        _cone(canvas, gin, 0.15, 10, 13, _slate);
        _ore(canvas, o);
        _flag(canvas, o.p(0.18, 0.06, 19), owner, t, height: 9);
        return 32;
      case 4:
        // an iron headframe over the shaft and the brick engine house
        final engine = _Iso(o.p(-0.28, 0.06), o.s);
        _box(canvas, engine, 0.11, 0.1, 11, _brick);
        _works(canvas, engine, 0.11, 0.1, 11, floors: 1);
        _gableY(canvas, engine, 0.11, 0.1, 11, 6, _sooty, _brick, over: 0.01);
        _chimney(canvas, engine, -0.07, -0.08, 8, 26, r: 0.04);
        final head = _Iso(o.p(0.08, 0.1), o.s);
        _headframe(canvas, head, 36, _iron);
        _rails(canvas, _Iso(o.p(-0.08, 0), o.s));
        _ore(canvas, o);
        _flag(canvas, o.p(0.34, 0.04, 6), owner, t, height: 14);
        return 46;
      case 5:
        // a concrete shaft tower and a conveyor climbing to it
        final tower = _Iso(o.p(-0.18, 0.04), o.s);
        _box(canvas, tower, 0.09, 0.08, 36, _concrete);
        _ribbons(canvas, tower, 0.09, 0.08, 10, z0: 24, floors: 1);
        _flatRoof(canvas, tower, 0.09, 0.08, 36, _concreteDark);
        final low = o.p(0.34, 0.26, 4), high = o.p(-0.1, 0.06, 28);
        for (final f in const [0.3, 0.65]) {
          final p = Offset.lerp(low, high, f)!;
          _stroke(canvas, p, Offset(p.dx, Offset.lerp(o.p(0.34, 0.26), o.p(-0.1, 0.06), f)!.dy), _concreteDark, 1.4);
        }
        _stroke(canvas, low, high, _band, 4.5 * o.s);
        _stroke(canvas, low.translate(0, -2 * o.s), high.translate(0, -2 * o.s), _concrete, 1.2);
        _panel(canvas, _front(o, 0.06), 0.02, 0.16, 0, 9, _opening);
        _ore(canvas, _Iso(o.p(0.06, 0.04), o.s));
        _flag(canvas, tower.p(0, 0, 38), owner, t, height: 9);
        return 50;
      default:
        // a slim steel headframe, a closed belt up to a silo, a driverless
        // tipper; the lit portal in the rock stays
        _panel(canvas, _front(o, 0.05), -0.14, 0.14, 0, 14, _composite);
        _panel(canvas, _front(o, 0.055), -0.09, 0.09, 0, 11, _opening);
        _glow(canvas, o.p(-0.14, 0.06, 14), o.p(0.14, 0.06, 14), 1.4);
        final frame = _Iso(o.p(-0.37, 0.16), o.s);
        _box(canvas, frame, 0.085, 0.075, 8, _glassBlue);
        _box(canvas, frame, 0.095, 0.085, 1.6, _composite, z0: 8);
        for (final (x, y) in const [(-0.07, -0.05), (0.05, -0.05), (-0.07, 0.07), (0.05, 0.07)]) {
          _stroke(canvas, frame.p(x, y, 10), frame.p(x * 0.45, y * 0.45, 44), y < 0 ? _concrete : _composite, 2.4);
        }
        for (final z in const [20.0, 31.0]) {
          final k = 1 - 0.55 * (z - 10) / 34;
          _stroke(canvas, frame.p(-0.07 * k, 0.07 * k, z), frame.p(0.05 * k, 0.07 * k, z), _composite, 1);
        }
        _box(canvas, frame, 0.075, 0.07, 7, _composite, z0: 43);
        _panel(canvas, _front(frame, 0.07), -0.055, 0.055, 45, 48, _band);
        // the rope wheel on top, the sign of a pit
        _stroke(canvas, frame.p(0, 0, 50), frame.p(0, 0, 57), _composite, 2);
        _wheel(canvas, frame.p(0, 0.02, 57), 6.5 * o.s, _iron);
        _stroke(canvas, frame.p(0.06, 0.02, 56), frame.p(0.04, 0.04, 10), _opening, 0.6);
        _solar(canvas, _Iso(frame.p(-0.13, 0.08), o.s), -0.07, 0.07, -0.06, 0.05, 11, 15);
        _glow(canvas, frame.p(-0.01, 0.03, 10), frame.p(-0.01, 0.03, 43), 0.9);
        // the silo and the closed belt that climbs to it
        final silo = _Iso(o.p(0.38, 0.14), o.s);
        final low = o.p(0.09, 0.14, 7), high = silo.p(-0.02, 0.02, 29);
        _stroke(canvas, Offset.lerp(low, high, 0.5)!, o.p(0.23, 0.14), _concreteDark, 1.6);
        _drum(canvas, silo, 0.075, 0.075, 0, 25, _composite);
        _drum(canvas, silo, 0.075, 0.03, 25, 29, _concrete);
        _lines(canvas, Path()..addPolygon([silo.p(-0.053, 0.053, 17), silo.p(0.053, 0.053, 17), silo.p(0.053, -0.053, 17)], false), _lamp, 1.3);
        _stroke(canvas, low, high, _concreteDark, 5.4 * o.s);
        _stroke(canvas, low.translate(0, -1.6 * o.s), high.translate(0, -1.6 * o.s), _composite, 2.4 * o.s);
        _glow(canvas, low.translate(0, 1.2 * o.s), high.translate(0, 1.2 * o.s), 0.8);
        // the tipper, loaded with ore, with no cab
        final truck = _Iso(o.p(-0.04, 0.36), o.s);
        _box(canvas, truck, 0.13, 0.065, 3, _iron, z0: 2);
        _frustum(canvas, _Iso(truck.p(-0.025, 0), o.s), 0.08, 0.055, 0.105, 0.075, 5, 11, _composite, top: _band);
        for (final (x, y, r) in const [(-0.07, 0.0, 2.8), (-0.02, -0.01, 3.4), (0.03, 0.01, 2.6)]) {
          _dot(canvas, truck.p(x, y, 12), r * o.s, const Color(0xFF7A5A48));
        }
        _box(canvas, _Iso(truck.p(0.11, 0), o.s), 0.025, 0.055, 4, _composite, z0: 5);
        _glow(canvas, truck.p(0.136, -0.04, 7), truck.p(0.136, 0.04, 7), 1.2);
        for (final x in const [-0.08, 0.0, 0.09]) {
          _dot(canvas, truck.p(x, 0.07, 2.4), 2.5 * o.s, _opening);
        }
        _flag(canvas, silo.p(0, 0, 29), owner, t, height: 9);
        return 68;
    }
  }

  // Lumber camp ------------------------------------------------------------------

  double _lumberCampOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    final hut = _Iso(o.p(-0.16, -0.16), o.s);
    _groundShadow(canvas, hut, 0.16, 0.12, 10);
    final top = _body(canvas, hut, e, 0.15, 0.11, 9, gableFront: e == 2, chimney: false, works: true);
    switch (e) {
      case 1:
        _logs(canvas, o.p(0.22, 0.2), o.s);
        // a sledge for dragging trunks
        _stroke(canvas, o.p(-0.3, 0.2, 1), o.p(-0.02, 0.32, 1), ModelPainter._wood, 1.4);
        _stroke(canvas, o.p(-0.3, 0.27, 1), o.p(-0.02, 0.39, 1), ModelPainter._wood, 1.4);
        _stroke(canvas, o.p(-0.26, 0.24, 4), o.p(-0.06, 0.34, 4), const Color(0xFF8E6338), 5 * o.s);
      case 2:
        _logs(canvas, o.p(0.22, 0.2), o.s);
        _logs(canvas, o.p(0.3, -0.08), o.s);
        final st = o.p(-0.25, 0.25);
        _box(canvas, _Iso(st, o.s), 0.04, 0.04, 3, const Color(0xFF8B6A44));
        _stroke(canvas, st.translate(0, -3 * o.s), st.translate(4 * o.s, -8 * o.s), const Color(0xFF6B4A2A), 1);
        _fill(canvas, [st.translate(3 * o.s, -8 * o.s), st.translate(7 * o.s, -8.5 * o.s), st.translate(5.5 * o.s, -5 * o.s)],
            ModelPainter._steel);
      case 3:
        // a sawpit: a trunk on trestles and a long saw through it
        _logs(canvas, o.p(0.28, 0.14), o.s);
        for (final x in const [-0.26, 0.02]) {
          _stroke(canvas, o.p(x - 0.03, 0.29), o.p(x, 0.26, 9), _beam, 1.3);
          _stroke(canvas, o.p(x + 0.03, 0.23), o.p(x, 0.26, 9), _beam, 1.3);
        }
        _stroke(canvas, o.p(-0.32, 0.26, 10), o.p(0.08, 0.26, 10), const Color(0xFF8E6338), 4.4 * o.s);
        _stroke(canvas, o.p(-0.14, 0.26, 2), o.p(-0.08, 0.26, 18), ModelPainter._steel, 1.6);
      case 4:
        // a steam crane lifting a trunk
        _logs(canvas, o.p(0.24, 0.24), o.s);
        final crane = _Iso(o.p(0.18, -0.08), o.s);
        _box(canvas, crane, 0.09, 0.07, 6, _iron, z0: 1);
        _box(canvas, _Iso(crane.p(-0.04, -0.01), o.s), 0.04, 0.045, 7, _brickDark, z0: 7);
        _chimney(canvas, crane, -0.05, -0.02, 14, 9, r: 0.025, c: _iron);
        final tip = crane.p(0.02, 0.22, 30);
        _stroke(canvas, crane.p(0.03, 0, 7), tip, _iron, 1.8);
        _stroke(canvas, tip, tip.translate(0, 15 * o.s), _opening, 0.6);
        _stroke(canvas, tip.translate(-7 * o.s, 12 * o.s), tip.translate(7 * o.s, 18 * o.s), const Color(0xFF8E6338), 4.2 * o.s);
      case 5:
        // a tracked harvester and a stack under a loader
        _logs(canvas, o.p(0.2, 0.26), o.s * 1.15);
        final truck = _Iso(o.p(0.2, -0.04), o.s);
        _box(canvas, truck, 0.11, 0.075, 3, _opening);
        _box(canvas, truck, 0.09, 0.065, 5, const Color(0xFFA98E45), z0: 3);
        _box(canvas, _Iso(truck.p(-0.03, 0), o.s), 0.045, 0.05, 6, _band, z0: 8);
        final knee = truck.p(0.06, 0.04, 24), tip = truck.p(0.2, 0.18, 12);
        _stroke(canvas, truck.p(0.04, 0.02, 8), knee, const Color(0xFFA98E45), 2.6 * o.s);
        _stroke(canvas, knee, tip, const Color(0xFFA98E45), 2 * o.s);
        _fill(canvas, [tip.translate(-4, -2), tip.translate(4, -2), tip.translate(3, 5), tip.translate(-3, 5)], _iron);
      default:
        // bundled trunks, a walking harvester and a survey drone
        for (var i = 0; i < 3; i++) {
          _container(canvas, o, 0.2, 0.14 + i * 0.1, const Color(0xFF8E6338));
          _glow(canvas, o.p(0.12, 0.185 + i * 0.1, 3), o.p(0.12, 0.185 + i * 0.1, 5), 0.8);
        }
        final unit = _Iso(o.p(0.2, -0.1), o.s);
        for (final (x, y) in const [(-0.08, -0.05), (0.08, -0.05), (-0.08, 0.07), (0.08, 0.07)]) {
          _stroke(canvas, unit.p(x * 1.4, y * 1.4, 0), unit.p(x * 0.6, y * 0.6, 9), _concreteDark, 1.5);
        }
        _box(canvas, unit, 0.08, 0.06, 7, _composite, z0: 8);
        _glow(canvas, unit.p(-0.08, 0.061, 11), unit.p(0.08, 0.061, 11));
        final dryer = _Iso(o.p(-0.34, 0.08), o.s);
        _drum(canvas, dryer, 0.07, 0.07, 0, 25, _composite);
        _drum(canvas, dryer, 0.08, 0.02, 25, 29, _glassBlue);
        _glow(canvas, dryer.p(0.05, 0.05, 3), dryer.p(0.05, 0.05, 23), 1.1);
        final drone = o.p(-0.08, 0.24, 34);
        _box(canvas, _Iso(drone, o.s), 0.035, 0.035, 2.5, _composite);
        for (final d in const [Offset(-7, -1), Offset(7, -1)]) {
          _oval(canvas, drone + d * o.s, 9 * o.s, 2.6 * o.s, const Color(0x66E4E6E3));
          _stroke(canvas, drone, drone + d * o.s, _iron, 0.8);
        }
    }
    _flag(canvas, hut.p(0.15, 0, top - 1), owner, t, height: 9);
    return math.max(24, top + 10);
  }

  // Warehouse --------------------------------------------------------------------

  double _warehouseOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.34, 0.2, 16);
    final double top;
    switch (e) {
      case 1:
        // a long store of clay with buttresses and rows of jars
        _body(canvas, o, 1, 0.34, 0.18, 12);
        for (final x in const [-0.3, -0.1, 0.1, 0.3]) {
          _box(canvas, _Iso(o.p(x, 0.19), o.s), 0.025, 0.02, 11, _lime);
        }
        _jars(canvas, o, [(-0.22, 0.29), (-0.14, 0.31), (0.16, 0.3), (0.24, 0.32), (0.4, 0.06), (0.41, 0.14)]);
        top = 22;
      case 2:
        // a great timber barn under a very steep roof, with a hoist beam
        _box(canvas, o, 0.33, 0.19, 10, ModelPainter._wood);
        _courses(canvas, o, 0.33, 0.19, 10, step: 2.4);
        _arch(canvas, _front(o, 0.19), -0.04, 0.09, 0, 10, _beam);
        _gable(canvas, o, 0.33, 0.19, 10, 19, _thatch, ModelPainter._wood, over: 0.05);
        _stroke(canvas, o.p(0.33, 0, 22), o.p(0.48, 0, 22), _beam, 1.6);
        _stroke(canvas, o.p(0.46, 0, 22), o.p(0.46, 0, 9), _opening, 0.5);
        _sacks(canvas, o, [(0.46, 0.02), (0.18, 0.3), (0.26, 0.33)]);
        top = 30;
      case 3:
        // three storeys of stone with a hoist gable
        _box(canvas, o, 0.34, 0.18, 19, _render);
        _framedRows(canvas, o, 0.34, 0.18, 19, floors: 3);
        _box(canvas, o, 0.355, 0.195, 1.8, _quoin, z0: 19);
        _mansard(canvas, o, 0.34, 0.18, 20.8, _slate, rise: 6);
        final gable = _Iso(o.p(0, 0.1), o.s);
        _box(canvas, gable, 0.09, 0.09, 24, _render);
        for (final z in const [0.0, 8.0, 16.0]) {
          _arch(canvas, _front(gable, 0.09), 0, 0.035, z, 7, _beam);
        }
        _gableY(canvas, gable, 0.09, 0.09, 24, 8, _slate, _render, over: 0.015);
        _stroke(canvas, gable.p(0, 0.09, 27), gable.p(0, 0.2, 27), _beam, 1.6);
        _stroke(canvas, gable.p(0, 0.19, 27), gable.p(0, 0.19, 12), _opening, 0.5);
        _sacks(canvas, o, [(0.22, 0.3), (0.3, 0.32)]);
        top = 36;
      case 4:
        // a brick shed with saw-tooth roof and a loading gantry
        _box(canvas, o, 0.34, 0.2, 14, _brick);
        _works(canvas, o, 0.34, 0.2, 14, floors: 1);
        _sawRoof(canvas, o, 0.34, 0.2, 14, 8, teeth: 4);
        for (final x in const [-0.34, 0.14]) {
          _stroke(canvas, o.p(x, 0.34, 0), o.p(x, 0.34, 16), _iron, 1.6);
        }
        _stroke(canvas, o.p(-0.34, 0.34, 16), o.p(0.24, 0.34, 16), _iron, 2.2);
        _stroke(canvas, o.p(-0.05, 0.34, 16), o.p(-0.05, 0.34, 9), _opening, 0.6);
        _box(canvas, _Iso(o.p(-0.05, 0.34), o.s), 0.045, 0.045, 5, _thatch, z0: 4);
        _sacks(canvas, o, [(0.2, 0.3), (0.28, 0.32)]);
        top = 28;
      case 5:
        // a wide flat hall of ribbed metal and freight boxes
        _box(canvas, o, 0.36, 0.17, 13, _concrete);
        if (_fine) {
          final ribs = Path();
          for (final u in _EraKit._spread(0.36, 14)) {
            _segment(ribs, o.p(u, 0.172, 0), o.p(u, 0.172, 13));
          }
          _lines(canvas, ribs, const Color(0x33000000), 0.7);
        }
        for (final x in const [-0.2, 0.05]) {
          _panel(canvas, _front(o, 0.172), x - 0.07, x + 0.07, 0, 9, _band);
        }
        _flatRoof(canvas, o, 0.36, 0.17, 13, _concreteDark, floor: _concrete);
        _container(canvas, o, -0.2, 0.32, const Color(0xFF7E5A48));
        _container(canvas, o, 0.02, 0.33, const Color(0xFF52667A));
        _container(canvas, o, -0.1, 0.325, const Color(0xFF6B7455), z0: 6);
        _container(canvas, o, 0.3, 0.3, const Color(0xFF8B8578));
        top = 18;
      default:
        // an arched hall of composite with lit bays and stacked capsules
        const n = 8;
        Offset arc(double x, int i) {
          final k = math.pi * i / n;
          return o.p(x, -0.19 * math.cos(k), 4 + 16 * math.sin(k));
        }

        _box(canvas, o, 0.34, 0.19, 4, _concreteDark);
        for (var i = 0; i < n; i++) {
          _fill(canvas, [arc(-0.34, i), arc(-0.34, i + 1), arc(0.34, i + 1), arc(0.34, i)],
              ModelPainter._shade(_composite, 0.8 + 0.22 * math.sin(math.pi * (i + 1.5) / n)));
        }
        _fill(canvas, [for (var i = 0; i <= n; i++) arc(0.34, i)], _glassBlue);
        for (final x in const [-0.17, 0.02, 0.21]) {
          _lines(canvas, Path()..addPolygon([for (var i = n ~/ 2; i <= n; i++) arc(x, i)], false), _solarCell, 4 * o.s);
        }
        _glow(canvas, o.p(-0.34, 0.19, 4), o.p(0.34, 0.19, 4), 1.3);
        _container(canvas, o, -0.14, 0.32, _composite);
        _container(canvas, o, 0.08, 0.33, const Color(0xFF5E7C86));
        _container(canvas, o, -0.03, 0.325, _composite, z0: 6);
        top = 24;
    }
    _flag(canvas, o.p(-0.34, 0, top - 6), owner, t, height: 10);
    return top + 6;
  }

  // Sawmill ----------------------------------------------------------------------

  double _sawmillOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.24, 0.18, 14);
    final shed = _Iso(o.p(-0.06, -0.08), o.s);
    final double top;
    if (e == 2) {
      _box(canvas, shed, 0.24, 0.17, 11, ModelPainter._wood);
      _courses(canvas, shed, 0.24, 0.17, 11, step: 2.6);
      _doorRight(canvas, shed, 0.24, -0.08, 0.08, 0, 8);
      _gable(canvas, shed, 0.24, 0.17, 11, 16, _thatch, ModelPainter._wood);
      top = 27;
    } else if (e == 1) {
      // an open shed: posts under a low tiled roof
      _box(canvas, shed, 0.24, 0.02, 11, _mud);
      for (final (x, y) in const [(-0.24, 0.17), (0.0, 0.17), (0.24, 0.17), (0.24, -0.17)]) {
        _box(canvas, _Iso(shed.p(x, y), o.s), 0.025, 0.025, 11, _lime);
      }
      _gable(canvas, shed, 0.25, 0.18, 11, 5, _terracotta, _mud);
      top = 16;
    } else {
      top = _body(canvas, shed, e, 0.24, 0.16, 12, works: true);
    }
    switch (e) {
      case 1:
        // a wheel in the water drives the frame saw
        _wheel(canvas, o.p(-0.3, 0.12, 8), 9 * o.s, ModelPainter._wood);
        _quad(canvas, o, -0.44, 0.1, -0.16, 0.2, 0.8, const Color(0xFF5E8590));
      case 4:
        _stroke(canvas, o.p(-0.3, 0.16, 16), o.p(-0.05, 0.36, 6), _iron, 1);
      case 5:
        _stroke(canvas, o.p(0.24, 0.32, 2), o.p(-0.2, 0.32, 2), _concreteDark, 3);
      case 6:
        _glow(canvas, o.p(0.24, 0.32, 2), o.p(-0.2, 0.32, 2), 1.6);
    }
    // the saw, the sign of the mill in every era
    final saw = o.p(-0.05, 0.34, 7);
    _box(canvas, _Iso(o.p(-0.05, 0.34), o.s), 0.09, 0.025, 3, const [_mud, ModelPainter._wood, _quoin, _iron, _concrete, _composite][e - 1]);
    _saw(canvas, saw, const [5.0, 5.5, 6.0, 6.5, 6.0, 5.5][e - 1] * o.s, t);
    _logs(canvas, o.p(0.3, 0.26), o.s);
    _flag(canvas, shed.p(-0.24, 0, top - 4), owner, t, height: 9);
    return math.max(22, top + 6);
  }

  // Mill -------------------------------------------------------------------------

  double _millOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.16, 0.16, 26);
    switch (e) {
      case 1:
        // a mill stone turned by a long beam, beside a hut of clay
        final hut = _Iso(o.p(-0.2, -0.2), o.s);
        _body(canvas, hut, 1, 0.14, 0.12, 10);
        final stone = _Iso(o.p(0.08, 0.1), o.s);
        _drum(canvas, stone, 0.2, 0.2, 0, 3, _lime);
        _drum(canvas, stone, 0.12, 0.12, 3, 8, _rubble);
        _frustum(canvas, stone, 0.07, 0.07, 0.035, 0.035, 8, 17, _quoin);
        _beamWheel(canvas, stone.p(0, 0, 16), o.s, t);
        _sacks(canvas, o, [(-0.22, 0.14), (-0.14, 0.22)]);
        _flag(canvas, hut.p(-0.14, 0, 12), owner, t, height: 9);
        return 30;
      case 2:
        // a post mill: a wooden house turning on its trestle
        for (final (x, y) in const [(-0.14, 0.0), (0.0, -0.14), (0.14, 0.0), (0.0, 0.14)]) {
          _stroke(canvas, o.p(x, y), o.p(x * 0.15, y * 0.15, 11), _beam, 2);
        }
        _box(canvas, o, 0.11, 0.11, 17, ModelPainter._wood, z0: 9);
        _courses(canvas, o, 0.11, 0.11, 17, z0: 9, step: 2.6);
        _door(canvas, o, 0.11, -0.03, 0.03, 10, 17);
        _gableY(canvas, o, 0.11, 0.11, 26, 11, _thatch, ModelPainter._wood, over: 0.02);
        _flag(canvas, o.p(0, 0, 37), owner, t, height: 8);
        _sails(canvas, o.p(0.02, 0.16, 26), 19 * o.s, t);
        return 46;
      case 3:
        // a tower mill of stone with a copper cap
        _frustum(canvas, o, 0.17, 0.17, 0.11, 0.11, 0, 27, _render);
        for (final z in const [9.0, 18.0]) {
          _panel(canvas, _front(o, 0.15 - z * 0.002), -0.022, 0.022, z, z + 5, const Color(0xFF34424C));
        }
        _arch(canvas, _front(o, 0.17), 0, 0.04, 0, 8, _beam);
        _box(canvas, o, 0.13, 0.13, 2, _quoin, z0: 27);
        _dome(canvas, o.p(0, 0, 30), 9 * o.s, _copper, lantern: false);
        _flag(canvas, o.p(0, 0, 39), owner, t, height: 8);
        _sails(canvas, o.p(0.05, 0.19, 27), 18 * o.s, t);
        return 46;
      case 4:
        // a steam mill: tall brick block, chimney and a turning fly wheel
        final block = _Iso(o.p(-0.04, -0.06), o.s);
        _box(canvas, block, 0.17, 0.14, 24, _brick);
        _works(canvas, block, 0.17, 0.14, 24, floors: 3);
        _box(canvas, block, 0.185, 0.155, 1.6, const Color(0xFFC2A586), z0: 24);
        _gable(canvas, block, 0.17, 0.14, 25.6, 7, _sooty, _brick);
        _chimney(canvas, o, -0.29, -0.06, 0, 42, r: 0.05);
        _flyWheel(canvas, o.p(0.02, 0.24, 10), 9 * o.s, t);
        _sacks(canvas, o, [(0.28, 0.14), (0.3, 0.24)]);
        _flag(canvas, block.p(0.17, 0, 30), owner, t, height: 9);
        return 48;
      case 5:
        // concrete grain silos with their elevator house and a wind pump
        for (final x in const [-0.2, -0.02]) {
          final silo = _Iso(o.p(x, -0.08), o.s);
          _drum(canvas, silo, 0.1, 0.1, 0, 30, _concrete);
          _drum(canvas, silo, 0.1, 0.03, 30, 33, _concreteDark);
        }
        final lift = _Iso(o.p(0.17, -0.02), o.s);
        _box(canvas, lift, 0.075, 0.08, 40, _concreteDark);
        _ribbons(canvas, lift, 0.075, 0.08, 8, z0: 30, floors: 1);
        _flatRoof(canvas, lift, 0.075, 0.08, 40, _concrete);
        final mast = _Iso(o.p(-0.12, 0.26), o.s);
        _stroke(canvas, mast.p(-0.04, 0), mast.p(0, 0, 20), _iron, 1);
        _stroke(canvas, mast.p(0.04, 0), mast.p(0, 0, 20), _iron, 1);
        _rotorWheel(canvas, mast.p(0, 0.01, 21), 8 * o.s, t);
        _sacks(canvas, o, [(0.18, 0.28), (0.26, 0.25)]);
        _flag(canvas, lift.p(0, 0, 42), owner, t, height: 8);
        return 52;
      default:
        // a slim wind turbine over a glass mill pod
        final pod = _Iso(o.p(-0.16, -0.1), o.s);
        _drum(canvas, pod, 0.14, 0.14, 0, 11, _glassBlue);
        _drum(canvas, pod, 0.15, 0.11, 11, 14, _composite);
        _glow(canvas, pod.p(-0.1, 0.1, 3), pod.p(0.1, 0.1, 3));
        final foot = _Iso(o.p(0.1, 0.06), o.s);
        _drum(canvas, foot, 0.045, 0.02, 0, 40, _composite);
        _turbine(canvas, foot.p(0.02, 0.03, 41), 23 * o.s, t);
        _flag(canvas, pod.p(0, 0, 14), owner, t, height: 9);
        return 66;
    }
  }

  /// The beam that walks round a mill stone.
  void _beamWheel(Canvas canvas, Offset hub, double s, double t) {
    if (_recording(canvas, t, (c, t) => _beamWheel(c, hub, s, t))) return;
    final a = t * 0.9 + 0.6;
    final d = Offset(math.cos(a) * 18 * s, math.sin(a) * 9 * s);
    _stroke(canvas, hub - d, hub + d, ModelPainter._wood, 2.2);
    _stroke(canvas, hub + d, hub + d + Offset(0, 6 * s), _beam, 1.4);
    _dot(canvas, hub, 2 * s, _beam);
  }

  /// The turning fly wheel of a steam engine.
  void _flyWheel(Canvas canvas, Offset hub, double r, double t) {
    if (_recording(canvas, t, (c, t) => _flyWheel(c, hub, r, t))) return;
    _wheel(canvas, hub, r, _iron, turn: t * 2.4);
    _wheel(canvas, hub, r - 1.6, _opening, turn: t * 2.4);
    _dot(canvas, hub, 2, _opening);
  }

  /// The many short blades of a wind pump.
  void _rotorWheel(Canvas canvas, Offset hub, double r, double t) {
    if (_recording(canvas, t, (c, t) => _rotorWheel(c, hub, r, t))) return;
    for (var i = 0; i < 10; i++) {
      final a = t * 2 + i * math.pi / 5;
      final d = Offset(math.cos(a), math.sin(a));
      _stroke(canvas, hub + d * r * 0.3, hub + d * r, _composite, 1.6);
    }
    _line
      ..color = _iron
      ..strokeWidth = 0.8;
    canvas.drawCircle(hub, r, _line);
    _dot(canvas, hub, 1.5, _opening);
  }

  /// Three long slim blades.
  void _turbine(Canvas canvas, Offset hub, double r, double t) {
    if (_recording(canvas, t, (c, t) => _turbine(c, hub, r, t))) return;
    for (var i = 0; i < 3; i++) {
      final a = t * 1.4 + i * math.pi * 2 / 3;
      final d = Offset(math.cos(a), math.sin(a)), side = Offset(-d.dy, d.dx);
      _fill(canvas, [hub, hub + d * r * 0.3 + side * 2.6, hub + d * r], _composite);
      _stroke(canvas, hub, hub + d * r, _concreteDark, 0.5);
    }
    _dot(canvas, hub, 2, _concreteDark);
  }

  // Mason's lodge ------------------------------------------------------------------

  void _blocks(Canvas canvas, _Iso o, Color c) {
    for (final (x, y) in const [(0.33, 0.05), (0.33, 0.22), (0.2, 0.34)]) {
      _box(canvas, _Iso(o.p(x, y), o.s), 0.055, 0.055, 5, c);
    }
    _box(canvas, _Iso(o.p(0.33, 0.135), o.s), 0.05, 0.05, 4, c, z0: 5);
  }

  double _masonsLodgeOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    final lodge = _Iso(o.p(-0.06, -0.08), o.s);
    _groundShadow(canvas, lodge, 0.22, 0.16, 14);
    final top = _body(canvas, lodge, e, 0.21, 0.15, 11, gableFront: true, works: true);
    switch (e) {
      case 1:
        // a ramp of earth and a block on rollers, columns half made
        _fill(canvas, [o.p(-0.4, 0.2), o.p(-0.1, 0.2, 7), o.p(-0.1, 0.34, 7), o.p(-0.4, 0.34)], const Color(0xFFA8916A));
        _box(canvas, _Iso(o.p(-0.17, 0.27), o.s), 0.06, 0.05, 6, _lime, z0: 6);
        for (final (x, h) in const [(0.02, 12.0), (0.1, 7.0)]) {
          _drum(canvas, _Iso(o.p(x, 0.34), o.s), 0.035, 0.035, 0, h, _lime);
        }
        _blocks(canvas, o, _lime);
      case 2:
        // a tread wheel crane
        final wheel = o.p(-0.26, 0.28, 9);
        _wheel(canvas, wheel, 9 * o.s, ModelPainter._wood, turn: 0.2);
        final tip = o.p(0.0, 0.3, 27);
        _stroke(canvas, o.p(-0.22, 0.27, 2), tip, _beam, 1.8);
        _stroke(canvas, tip, o.p(0.0, 0.3, 10), _opening, 0.5);
        _box(canvas, _Iso(o.p(0, 0.3), o.s), 0.045, 0.045, 5, _rubble, z0: 5);
        _blocks(canvas, o, _rubble);
      case 3:
        // shear legs over a block, a finished statue
        for (final x in const [-0.3, -0.06]) {
          _stroke(canvas, o.p(x, 0.3), o.p(-0.18, 0.3, 27), ModelPainter._wood, 1.6);
        }
        _stroke(canvas, o.p(-0.18, 0.3, 27), o.p(-0.18, 0.3, 11), _opening, 0.5);
        _box(canvas, _Iso(o.p(-0.18, 0.3), o.s), 0.055, 0.05, 6, _render, z0: 5);
        final plinth = _Iso(o.p(0.06, 0.34), o.s);
        _box(canvas, plinth, 0.04, 0.04, 5, _quoin);
        _stroke(canvas, plinth.p(0, 0, 5), plinth.p(0, 0, 13), const Color(0xFFEDE6D4), 3 * o.s);
        _dot(canvas, plinth.p(0, 0, 15), 2.2 * o.s, const Color(0xFFEDE6D4));
        _blocks(canvas, o, _render);
      case 4:
        // an iron travelling crane
        for (final x in const [-0.34, 0.08]) {
          _stroke(canvas, o.p(x, 0.3), o.p(x, 0.3, 20), _iron, 1.8);
        }
        _stroke(canvas, o.p(-0.36, 0.3, 20), o.p(0.1, 0.3, 20), _iron, 3);
        _stroke(canvas, o.p(-0.1, 0.3, 20), o.p(-0.1, 0.3, 11), _opening, 0.6);
        _box(canvas, _Iso(o.p(-0.1, 0.3), o.s), 0.06, 0.05, 6, _quoin, z0: 5);
        _blocks(canvas, o, _quoin);
      case 5:
        // a tower crane
        final foot = o.p(-0.3, 0.2), head = o.p(-0.3, 0.2, 42);
        _stroke(canvas, foot, head, const Color(0xFFA98E45), 2.6);
        if (_fine) {
          for (var z = 4.0; z < 40; z += 6) {
            _stroke(canvas, o.p(-0.315, 0.2, z), o.p(-0.285, 0.2, z + 6), _opening, 0.5);
          }
        }
        final tip = o.p(0.18, 0.3, 42);
        _stroke(canvas, o.p(-0.4, 0.18, 42), tip, const Color(0xFFA98E45), 2);
        _box(canvas, _Iso(o.p(-0.4, 0.18), o.s), 0.035, 0.035, 5, _concreteDark, z0: 38);
        _stroke(canvas, tip, o.p(0.18, 0.3, 14), _opening, 0.5);
        _box(canvas, _Iso(o.p(0.18, 0.3), o.s), 0.06, 0.04, 5, _concrete, z0: 9);
        _blocks(canvas, o, _concrete);
      default:
        // a tall gantry that prints columns, and a cutting arm
        for (final x in const [-0.36, 0.12]) {
          _stroke(canvas, o.p(x, 0.24, 0), o.p(x, 0.24, 40), _concrete, 2.2);
          _stroke(canvas, o.p(x, 0.36, 0), o.p(x, 0.36, 40), _composite, 2.2);
          _stroke(canvas, o.p(x, 0.24, 40), o.p(x, 0.36, 40), _composite, 2.4);
        }
        _stroke(canvas, o.p(-0.36, 0.3, 40), o.p(0.12, 0.3, 40), _composite, 3.4);
        _glow(canvas, o.p(-0.36, 0.3, 38), o.p(0.12, 0.3, 38), 1.1);
        final head = o.p(-0.12, 0.3, 30);
        _stroke(canvas, o.p(-0.12, 0.3, 40), head, _iron, 2);
        _glow(canvas, head, o.p(-0.12, 0.3, 22), 1);
        _drum(canvas, _Iso(o.p(-0.12, 0.3), o.s), 0.055, 0.055, 0, 22, _composite, top: _concrete);
        final base = _Iso(o.p(0.28, -0.04), o.s);
        _drum(canvas, base, 0.06, 0.05, 0, 5, _concreteDark);
        final knee = base.p(0, 0, 24), tip = base.p(0.0, 0.16, 16);
        _stroke(canvas, base.p(0, 0, 5), knee, _composite, 3.2 * o.s);
        _stroke(canvas, knee, tip, _composite, 2.4 * o.s);
        _dot(canvas, knee, 2.4 * o.s, _iron);
        _blocks(canvas, o, _composite);
    }
    _flag(canvas, lodge.p(-0.21, 0, top - 3), owner, t, height: 9);
    return math.max(e >= 5 ? 46.0 : 32.0, top + 8);
  }

  // Granary ----------------------------------------------------------------------

  double _granaryOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.34, 0.24, 18);
    final double top;
    switch (e) {
      case 1:
        // tall round stores of clay, filled from the top
        for (final (x, y, h) in const [(-0.2, -0.18, 20.0), (0.14, -0.18, 17.0), (-0.16, 0.14, 15.0), (0.18, 0.12, 19.0)]) {
          final hive = _Iso(o.p(x, y), o.s);
          _drum(canvas, hive, 0.135, 0.14, 0, h * 0.5, _lime);
          _drum(canvas, hive, 0.14, 0.09, h * 0.5, h * 0.85, _lime);
          _drum(canvas, hive, 0.09, 0.025, h * 0.85, h, _mud);
          _panel(canvas, _front(hive, 0.14), -0.02, 0.02, 4, 8, _opening);
        }
        _jars(canvas, o, [(0.0, 0.34), (0.08, 0.35)]);
        top = 24;
      case 2:
        // a thatched store raised on stone feet
        for (final (x, y) in const [(-0.26, -0.16), (0.26, -0.16), (-0.26, 0.16), (0.0, 0.16), (0.26, 0.16)]) {
          _box(canvas, _Iso(o.p(x, y), o.s), 0.045, 0.045, 5, ModelPainter._stoneDark);
        }
        _box(canvas, o, 0.31, 0.21, 11, ModelPainter._wood, z0: 5);
        _courses(canvas, o, 0.31, 0.21, 11, z0: 5, step: 2.4);
        _door(canvas, o, 0.21, -0.07, 0.07, 5, 13);
        _gable(canvas, o, 0.31, 0.21, 16, 16, _thatch, ModelPainter._wood, over: 0.08);
        _sacks(canvas, o, [(-0.2, 0.32), (-0.1, 0.35), (0.16, 0.33)]);
        top = 36;
      case 3:
        // a stone magazine with many little vents and buttresses
        _box(canvas, o, 0.32, 0.2, 18, _render);
        for (final (f, half) in _faces(o, 0.32, 0.2)) {
          for (final z in const [6.0, 12.0]) {
            for (final u in _EraKit._spread(half, (half * 18).round())) {
              _panel(canvas, f, u - 0.012, u + 0.012, z, z + 3, _opening);
            }
          }
        }
        for (final x in const [-0.3, -0.1, 0.1, 0.3]) {
          _frustum(canvas, _Iso(o.p(x, 0.22), o.s), 0.028, 0.045, 0.02, 0.012, 0, 13, _quoin);
        }
        _box(canvas, o, 0.335, 0.215, 1.8, _quoin, z0: 18);
        _hip(canvas, o, 0.32, 0.2, 19.8, 11, _slate);
        _box(canvas, o, 0.04, 0.04, 6, _render, z0: 28);
        _cone(canvas, o, 0.06, 34, 5, _copper);
        _sacks(canvas, o, [(-0.2, 0.34), (-0.1, 0.36), (0.2, 0.35)]);
        top = 40;
      case 4:
        // an iron silo with its elevator beside a brick store
        final store = _Iso(o.p(-0.1, 0.02), o.s);
        _box(canvas, store, 0.2, 0.18, 14, _brick);
        _works(canvas, store, 0.2, 0.18, 14, floors: 1);
        _gable(canvas, store, 0.2, 0.18, 14, 7, _sooty, _brick, over: 0.015);
        final silo = _Iso(o.p(0.22, -0.08), o.s);
        _silo(canvas, silo, 0.13, 30, const Color(0xFF6E7376));
        _stroke(canvas, o.p(0.02, 0.2, 2), silo.p(0, 0.02, 36), _iron, 2.6 * o.s);
        _sacks(canvas, o, [(0.16, 0.26), (0.26, 0.28), (0.34, 0.2)]);
        top = 40;
      case 5:
        // a battery of concrete silos under one gallery
        for (final y in const [-0.13, 0.09]) {
          for (final x in const [-0.22, 0.0, 0.22]) {
            _drum(canvas, _Iso(o.p(x, y), o.s), 0.11, 0.11, 0, 28, y > 0 ? _concrete : _concreteDark);
          }
        }
        final gallery = _Iso(o.p(0, -0.02), o.s);
        _box(canvas, gallery, 0.3, 0.09, 6, _concrete, z0: 28);
        _ribbons(canvas, gallery, 0.3, 0.09, 6, z0: 28, floors: 1);
        _flatRoof(canvas, gallery, 0.3, 0.09, 34, _concreteDark);
        _container(canvas, o, 0.0, 0.33, const Color(0xFF8B8578));
        top = 40;
      default:
        // tall wide silos of composite on the ground, joined by a glass gallery
        for (final (x, y, h) in const [(-0.21, -0.14, 36.0), (0.19, -0.14, 42.0), (-0.01, 0.16, 32.0)]) {
          final silo = _Iso(o.p(x, y), o.s);
          _drum(canvas, silo, 0.16, 0.16, 0, 3, _concreteDark);
          _drum(canvas, silo, 0.15, 0.15, 3, h, _composite);
          _drum(canvas, silo, 0.16, 0.1, h, h + 3, _glassBlue, top: _composite);
          for (final z in [h * 0.45, h - 5]) {
            _lines(canvas, Path()..addPolygon([silo.p(-0.106, 0.106, z), silo.p(0.106, 0.106, z), silo.p(0.106, -0.106, z)], false),
                _lamp, 1.2);
          }
          _panel(canvas, _front(silo, 0.152), -0.022, 0.022, 3, 10, _band);
        }
        _stroke(canvas, o.p(-0.21, -0.14, 41), o.p(0.19, -0.14, 47), _glassBlue, 4.4);
        _stroke(canvas, o.p(-0.21, -0.14, 43), o.p(0.19, -0.14, 49), _composite, 1.4);
        _solar(canvas, o, 0.2, 0.42, 0.14, 0.34, 2, 9);
        _sacks(canvas, o, [(-0.28, 0.26), (-0.2, 0.32)]);
        top = 52;
    }
    _flag(canvas, o.p(-0.34, 0, top - 14), owner, t, height: 10);
    return top;
  }

  // Lighthouse -------------------------------------------------------------------

  void _fire(Canvas canvas, Offset c, double r) {
    _dot(canvas, c, r * 1.7, const Color(0x55E8B060));
    _fill(canvas, [c.translate(-r, r * 0.3), c.translate(-r * 0.3, -r * 0.7), c.translate(0, -r * 1.8), c.translate(r * 0.5, -r * 0.5),
      c.translate(r, r * 0.3)], const Color(0xFFD08840));
    _dot(canvas, c.translate(0, -r * 0.1), r * 0.5, const Color(0xFFF2D58A));
  }

  double _lighthouseOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.14, 0.14, 30);
    final double top;
    switch (e) {
      case 1:
        // three square steps of pale stone and a brazier
        _box(canvas, o, 0.19, 0.19, 12, _lime);
        _courses(canvas, o, 0.19, 0.19, 12);
        _box(canvas, o, 0.135, 0.135, 12, _lime, z0: 12);
        _courses(canvas, o, 0.135, 0.135, 12, z0: 12);
        _box(canvas, o, 0.085, 0.085, 9, _mud, z0: 24);
        _box(canvas, o, 0.105, 0.105, 1.6, _terracotta, z0: 33);
        _door(canvas, o, 0.19, -0.04, 0.04, 0, 7);
        _fire(canvas, o.p(0, 0, 38), 4 * o.s);
        top = 46;
      case 2:
        // a round tower of rubble with an iron fire basket
        _drum(canvas, o, 0.16, 0.12, 0, 28, _rubble);
        for (final z in const [8.0, 17.0]) {
          _panel(canvas, _front(o, 0.13), -0.015, 0.015, z, z + 4, _opening);
        }
        _drum(canvas, o, 0.15, 0.15, 28, 31, ModelPainter._stoneDark);
        _crenels(canvas, o, 0.1, 0.1, 31, ModelPainter._stoneDark, n: 2);
        for (final x in const [-0.06, 0.06]) {
          _stroke(canvas, o.p(x, 0, 31), o.p(x, 0, 39), _opening, 1);
        }
        _fire(canvas, o.p(0, 0, 40), 4.5 * o.s);
        top = 48;
      case 3:
        // a tall white tower with a glazed copper lantern
        _box(canvas, o, 0.17, 0.17, 5, _quoin);
        _drum(canvas, o, 0.13, 0.085, 5, 33, const Color(0xFFE6E0D2));
        for (final z in const [12.0, 22.0]) {
          _panel(canvas, _front(o, 0.11), -0.015, 0.015, z, z + 4, const Color(0xFF34424C));
        }
        _drum(canvas, o, 0.12, 0.12, 33, 35, _quoin);
        _drum(canvas, o, 0.075, 0.075, 35, 40, const Color(0xFFE8D699));
        _dome(canvas, o.p(0, 0, 40), 6 * o.s, _copper);
        top = 52;
      case 4:
        // red and white iron with a gallery
        _box(canvas, o, 0.16, 0.16, 5, _brickDark);
        const n = 4;
        for (var i = 0; i < n; i++) {
          _drum(canvas, o, 0.125 - i * 0.011, 0.125 - (i + 1) * 0.011, 5 + i * 7.5, 5 + (i + 1) * 7.5,
              i.isEven ? const Color(0xFF94534A) : const Color(0xFFDDD8CC));
        }
        _drum(canvas, o, 0.135, 0.135, 35, 36.5, _iron);
        _drum(canvas, o, 0.07, 0.07, 36.5, 43, const Color(0xFFE8D699));
        for (final x in const [-0.05, 0.05]) {
          _stroke(canvas, o.p(x, 0.05, 36.5), o.p(x, 0.05, 43), _iron, 0.8);
        }
        _cone(canvas, o, 0.09, 43, 6, _iron);
        top = 52;
      case 5:
        // a smooth concrete shaft with an open lamp and its two beams
        _box(canvas, o, 0.17, 0.17, 6, _concreteDark);
        _box(canvas, o, 0.075, 0.075, 30, _concrete, z0: 6);
        _panel(canvas, _front(o, 0.075), -0.014, 0.014, 8, 32, _band);
        _drum(canvas, o, 0.13, 0.13, 36, 38, _concreteDark);
        final lamp = o.p(0, 0, 43);
        _fill(canvas, [lamp, lamp.translate(-23 * o.s, -7 * o.s), lamp.translate(-23 * o.s, 4 * o.s)], const Color(0x66F6E7A8));
        _fill(canvas, [lamp, lamp.translate(23 * o.s, -2 * o.s), lamp.translate(23 * o.s, 9 * o.s)], const Color(0x66F6E7A8));
        _drum(canvas, o, 0.07, 0.07, 38, 47, const Color(0xFFF4E3A0));
        _dot(canvas, lamp, 7 * o.s, const Color(0x66F6E7A8));
        _dot(canvas, lamp, 3.4 * o.s, const Color(0xFFFFF6D2));
        _drum(canvas, o, 0.1, 0.02, 47, 51, _concreteDark);
        top = 54;
      default:
        // a slim glass needle with a ring of light
        _drum(canvas, o, 0.18, 0.12, 0, 5, _composite);
        _drum(canvas, o, 0.075, 0.035, 5, 46, _glassBlue);
        _stroke(canvas, o.p(-0.053, 0.053, 5), o.p(-0.025, 0.025, 46), _composite, 1.2);
        _stroke(canvas, o.p(0.053, -0.053, 5), o.p(0.025, -0.025, 46), _composite, 1.2);
        _drum(canvas, o, 0.1, 0.1, 20, 22, _composite);
        _lines(canvas, Path()..addPolygon([o.p(-0.071, 0.071, 22), o.p(0.071, 0.071, 22), o.p(0.071, -0.071, 22)], false), _lamp, 1.4);
        final lamp = o.p(0, 0, 46);
        _fill(canvas, [lamp, lamp.translate(-22 * o.s, -6 * o.s), lamp.translate(-22 * o.s, 4 * o.s)], const Color(0x55BFE3D2));
        _fill(canvas, [lamp, lamp.translate(22 * o.s, -2 * o.s), lamp.translate(22 * o.s, 8 * o.s)], const Color(0x55BFE3D2));
        _drum(canvas, o, 0.11, 0.11, 38, 40, _composite);
        _oval(canvas, o.p(0, 0, 45), 15 * o.s, 9 * o.s, const Color(0x66BFE3D2));
        _oval(canvas, o.p(0, 0, 46), 7 * o.s, 7 * o.s, const Color(0xFFEAF4EA));
        _drum(canvas, o, 0.05, 0.004, 49, 57, _composite);
        top = 60;
    }
    _flag(canvas, o.p(0.17, 0.17, 6), owner, t, height: 11);
    return top;
  }

  // Harbour ----------------------------------------------------------------------

  double _harbourOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    final deck = const [_mud, ModelPainter._wood, _quoin, ModelPainter._wood, _concrete, _composite][e - 1];
    final wide = e >= 5 ? 0.12 : 0.1;
    // the pier over the water
    _quad(canvas, o, -wide, -0.45, wide, 0.45, 2, deck);
    for (var i = 0; i < 5; i++) {
      final y = -0.4 + i * 0.2;
      _stroke(canvas, o.p(wide, y, 2), o.p(wide, y, -3), e == 4 ? _iron : ModelPainter._shade(deck, 0.6), e == 1 || e == 3 ? 3 : 1.4);
    }
    if (e == 6) _glow(canvas, o.p(wide, -0.45, 2), o.p(wide, 0.45, 2));
    final store = _Iso(o.p(-0.25, -0.2), o.s);
    final top = _body(canvas, store, e, 0.14, 0.14, 10, gableFront: e == 2, chimney: false);
    switch (e) {
      case 1:
        // a mast with a yard to swing jars ashore
        final mast = o.p(0.02, 0.18, 2), head = o.p(0.02, 0.18, 22);
        _stroke(canvas, mast, head, ModelPainter._wood, 1.8);
        _stroke(canvas, o.p(-0.1, 0.1, 17), o.p(0.28, 0.34, 24), ModelPainter._wood, 1.3);
        _stroke(canvas, o.p(0.28, 0.34, 24), o.p(0.28, 0.34, 9), _beam, 0.5);
        _jars(canvas, _Iso(o.p(0.28, 0.34, 3), o.s), [(0, 0)]);
        _jars(canvas, o, [(-0.04, -0.28), (0.02, -0.22), (-0.04, -0.16)]);
      case 2:
        // a crane house turned by a tread wheel
        final crane = _Iso(o.p(0.0, 0.2), o.s);
        _box(canvas, crane, 0.08, 0.08, 17, ModelPainter._wood, z0: 2);
        _wheel(canvas, crane.p(0, 0.085, 10), 6 * o.s, _beam);
        _cone(canvas, crane, 0.12, 19, 13, _shingle);
        _stroke(canvas, crane.p(0.06, 0.02, 17), o.p(0.3, 0.36, 24), _beam, 1.8);
        _stroke(canvas, o.p(0.3, 0.36, 24), o.p(0.3, 0.36, 8), _opening, 0.5);
        _sacks(canvas, _Iso(o.p(0.0, -0.1, 2), o.s), [(0, 0), (0.04, 0.07)]);
      case 3:
        // a stone quay with bollards and a capstan crane
        _quad(canvas, o, -0.42, 0.02, -wide, 0.45, 2, _quoin);
        for (var i = 0; i < 4; i++) {
          _box(canvas, _Iso(o.p(0.08, -0.3 + i * 0.22), o.s), 0.018, 0.018, 3, _iron, z0: 2);
        }
        final post = _Iso(o.p(-0.22, 0.24), o.s);
        _drum(canvas, post, 0.07, 0.055, 2, 11, _render);
        _cone(canvas, post, 0.085, 11, 6, _copper);
        _stroke(canvas, post.p(0, 0, 10), o.p(0.24, 0.34, 23), _beam, 1.8);
        _stroke(canvas, o.p(0.24, 0.34, 23), o.p(0.24, 0.34, 8), _opening, 0.5);
        _jars(canvas, _Iso(o.p(-0.32, 0.36, 2), o.s), [(0, 0), (0.08, 0.02)]);
      case 4:
        // a riveted iron crane with its steam cab
        final crane = _Iso(o.p(0.0, 0.2), o.s);
        _box(canvas, crane, 0.08, 0.08, 8, _brickDark, z0: 2);
        _chimney(canvas, crane, -0.04, -0.04, 10, 9, r: 0.022, c: _iron);
        final tip = o.p(0.34, 0.4, 32);
        _stroke(canvas, crane.p(0.02, 0, 8), tip, _iron, 2);
        _stroke(canvas, crane.p(0.06, 0.04, 6), tip.translate(0, 3), _iron, 0.9);
        _stroke(canvas, crane.p(0, 0, 22), tip, _iron, 0.6);
        _stroke(canvas, crane.p(0, 0, 8), crane.p(0, 0, 22), _iron, 1.4);
        _stroke(canvas, tip, o.p(0.34, 0.4, 9), _opening, 0.6);
        _box(canvas, _Iso(o.p(0.34, 0.4), o.s), 0.045, 0.045, 5, _thatch, z0: 5);
      case 5:
        // a yellow gantry and freight boxes
        _container(canvas, _Iso(o.p(0, 0, 2), o.s), 0, -0.3, const Color(0xFF7E5A48), alongX: false);
        _container(canvas, _Iso(o.p(0, 0, 2), o.s), 0, -0.08, const Color(0xFF52667A), alongX: false);
        _container(canvas, _Iso(o.p(0, 0, 8), o.s), 0, -0.19, const Color(0xFF6B7455), alongX: false);
        _gantry(canvas, o, const Color(0xFFA98E45));
      default:
        // a white automatic gantry and sealed freight
        _container(canvas, _Iso(o.p(0, 0, 2), o.s), 0, -0.28, _composite, alongX: false);
        _container(canvas, _Iso(o.p(0, 0, 2), o.s), 0, -0.06, const Color(0xFF5E7C86), alongX: false);
        _container(canvas, _Iso(o.p(0, 0, 8), o.s), 0, -0.17, _composite, alongX: false);
        _archCrane(canvas, o);
        final mast = _Iso(o.p(-0.36, 0.08), o.s);
        _drum(canvas, mast, 0.035, 0.025, 0, 24, _composite);
        _drum(canvas, mast, 0.04, 0.07, 24, 28, _glassBlue, top: _composite);
    }
    _flag(canvas, store.p(0, 0, top), owner, t, height: 8);
    return e == 6 ? 44 : 34;
  }

  /// The crane of the digital age: two curved ribs with a lit track.
  void _archCrane(Canvas canvas, _Iso o) {
    Offset at(double y, int i) {
      final k = math.pi * i / 10;
      return o.p(0.1 - 0.26 * math.cos(k), y, 2 + 38 * math.sin(k));
    }

    for (final y in const [0.1, 0.3]) {
      _lines(canvas, Path()..addPolygon([for (var i = 0; i <= 10; i++) at(y, i)], false),
          ModelPainter._shade(_composite, y < 0.2 ? 0.78 : 1), 3);
    }
    _stroke(canvas, at(0.1, 5), at(0.3, 5), _composite, 2.4);
    _glow(canvas, at(0.1, 5), at(0.3, 5), 1);
    _stroke(canvas, at(0.2, 5), o.p(0.1, 0.2, 12), _opening, 0.6);
    _box(canvas, _Iso(o.p(0.1, 0.2), o.s), 0.05, 0.08, 5, _composite, z0: 7);
  }

  void _gantry(Canvas canvas, _Iso o, Color c) {
    for (final (x, y) in const [(-0.12, 0.1), (0.13, 0.1), (-0.12, 0.3), (0.13, 0.3)]) {
      _stroke(canvas, o.p(x, y, 2), o.p(x, y, 26), ModelPainter._shade(c, y < 0.2 ? 0.75 : 1), 1.6);
    }
    for (final y in const [0.1, 0.3]) {
      _stroke(canvas, o.p(-0.18, y, 26), o.p(0.38, y, 26), c, 2.4);
    }
    _box(canvas, _Iso(o.p(0.24, 0.2), o.s), 0.05, 0.11, 3, c, z0: 26);
    _stroke(canvas, o.p(0.32, 0.2, 26), o.p(0.32, 0.2, 11), _opening, 0.6);
    _box(canvas, _Iso(o.p(0.32, 0.2), o.s), 0.045, 0.085, 5, _concreteDark, z0: 6);
  }

  // Dam --------------------------------------------------------------------------

  /// The water held behind a dam, up to [z].
  void _reservoir(Canvas canvas, _Iso o, double z) {
    _fill(canvas, [o.p(-0.47, -0.44, z), o.p(0.47, -0.44, z), o.p(0.47, -0.08, z), o.p(-0.47, -0.08, z)], const Color(0xFF5E9DBA));
    _fill(canvas, [o.p(0.47, -0.44, z), o.p(0.47, -0.08, z), o.p(0.47, -0.08), o.p(0.47, -0.44)], const Color(0xFF47788F));
    _stroke(canvas, o.p(-0.3, -0.3, z), o.p(-0.1, -0.3, z), const Color(0x99E8F6FB), 0.9);
    _stroke(canvas, o.p(0.05, -0.22, z), o.p(0.28, -0.22, z), const Color(0x99E8F6FB), 0.9);
  }

  /// A dam from era II on.
  double _damOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    const water = Color(0xFF6FB4D2), spray = Color(0xAAE8F6FB);
    _groundShadow(canvas, o, 0.45, 0.13, 14);
    void gates(Color frame, {bool arched = true, double w = 0.045, double h = 7}) {
      for (var i = 0; i < 3; i++) {
        final x = -0.3 + i * 0.3;
        if (arched) {
          _arch(canvas, _front(o, 0.13), x, w + 0.015, 0, h + 1.5, frame);
          _arch(canvas, _front(o, 0.132), x, w, 0, h, water);
        } else {
          _panel(canvas, _front(o, 0.13), x - w - 0.012, x + w + 0.012, 0, h + 1.5, frame);
          _panel(canvas, _front(o, 0.132), x - w, x + w, 0, h, water);
        }
        _fill(canvas, [o.p(x - w, 0.14), o.p(x + w, 0.14), o.p(x + w + 0.02, 0.32), o.p(x - w - 0.02, 0.32)], spray);
      }
    }

    final double top;
    switch (e) {
      case 2:
        // a sloped bank of rubble and timber sluices
        _frustum(canvas, o, 0.45, 0.19, 0.44, 0.08, 0, 11, _rubble, top: const Color(0xFF7C7A55));
        for (var i = 0; i < 3; i++) {
          final x = -0.3 + i * 0.3;
          _box(canvas, _Iso(o.p(x, 0.16), o.s), 0.065, 0.035, 9, ModelPainter._wood);
          _panel(canvas, _front(o, 0.196), x - 0.035, x + 0.035, 0, 5, water);
          for (final dx in const [-0.05, 0.05]) {
            _stroke(canvas, o.p(x + dx, 0.19, 9), o.p(x + dx, 0.19, 15), _beam, 1.4);
          }
          _stroke(canvas, o.p(x - 0.06, 0.19, 14), o.p(x + 0.06, 0.19, 14), _beam, 1.4);
          _fill(canvas, [o.p(x - 0.035, 0.2), o.p(x + 0.035, 0.2), o.p(x + 0.055, 0.34), o.p(x - 0.055, 0.34)], spray);
        }
        top = 20;
      case 3:
        // a broad wall of dressed stone holding back the water, arched sluices
        _reservoir(canvas, o, 12);
        _box(canvas, o, 0.47, 0.12, 13, _render);
        _courses(canvas, o, 0.47, 0.12, 13, step: 3);
        gates(_quoin);
        _box(canvas, o, 0.48, 0.135, 2, _quoin, z0: 13);
        final hut = _Iso(o.p(-0.37, 0), o.s);
        _box(canvas, hut, 0.05, 0.05, 6, _render, z0: 15);
        _hip(canvas, hut, 0.05, 0.05, 21, 5, _slate, over: 0.012);
        top = 26;
      case 4:
        // a high wall of brick with buttresses, iron gates and their wheels
        _reservoir(canvas, o, 15);
        _box(canvas, o, 0.47, 0.11, 16, _brick);
        _courses(canvas, o, 0.47, 0.11, 16, step: 2.6);
        gates(_iron, arched: false, h: 9);
        for (final x in const [-0.45, -0.15, 0.15, 0.45]) {
          _frustum(canvas, _Iso(o.p(x, 0.14), o.s), 0.03, 0.05, 0.025, 0.015, 0, 16, _brickDark);
        }
        _box(canvas, o, 0.48, 0.125, 2, const Color(0xFFC2A586), z0: 16);
        for (final x in const [-0.3, 0.0, 0.3]) {
          _wheel(canvas, o.p(x, 0.04, 22), 3.6 * o.s, _iron);
        }
        _stroke(canvas, o.p(-0.47, 0.11, 22), o.p(0.47, 0.11, 22), _iron, 0.8);
        top = 30;
      case 5:
        // a high concrete wall with long spillways, a power house and a pylon
        final pylon = _Iso(o.p(0.36, -0.14), o.s);
        for (final x in const [-0.05, 0.05]) {
          _stroke(canvas, pylon.p(x, 0, 0), pylon.p(0, 0, 36), _iron, 1);
        }
        for (final z in const [28.0, 33.0]) {
          _stroke(canvas, pylon.p(-0.07, 0, z), pylon.p(0.07, 0, z), _iron, 0.9);
        }
        _frustum(canvas, o, 0.46, 0.17, 0.45, 0.08, 0, 20, _concrete);
        for (var i = 0; i < 3; i++) {
          final x = -0.26 + i * 0.22;
          _fill(canvas, [o.p(x - 0.04, 0.085, 20), o.p(x + 0.04, 0.085, 20), o.p(x + 0.055, 0.176, 0), o.p(x - 0.055, 0.176, 0)], water);
          _fill(canvas, [o.p(x - 0.055, 0.176, 0), o.p(x + 0.055, 0.176, 0), o.p(x + 0.08, 0.34), o.p(x - 0.08, 0.34)], spray);
        }
        _box(canvas, o, 0.45, 0.08, 2, _concreteDark, z0: 20);
        final power = _Iso(o.p(-0.36, 0.22), o.s);
        _box(canvas, power, 0.08, 0.09, 10, _concreteDark);
        _ribbons(canvas, power, 0.08, 0.09, 10, floors: 1);
        _flatRoof(canvas, power, 0.08, 0.09, 10, _concrete);
        top = 38;
      default:
        // a slim arched crest of composite with lit turbine windows
        Offset crest(int i, double z, double out) {
          final x = -0.45 + i * 0.9 / 8;
          return o.p(x, 0.09 - 0.14 * (x / 0.45) * (x / 0.45) + out, z);
        }

        for (var i = 0; i < 8; i++) {
          _fill(canvas, [crest(i, 0, 0.07), crest(i + 1, 0, 0.07), crest(i + 1, 24, 0), crest(i, 24, 0)],
              ModelPainter._shade(_composite, 0.98 - (i / 8 - 0.3).abs() * 0.3));
          _fill(canvas, [crest(i, 24, 0), crest(i + 1, 24, 0), crest(i + 1, 24, -0.07), crest(i, 24, -0.07)], _concrete);
          if (i.isOdd) {
            _fill(canvas, [crest(i, 13, 0.032), crest(i + 1, 13, 0.032), crest(i + 1, 4, 0.058), crest(i, 4, 0.058)], _glassBlue);
            _fill(canvas, [crest(i, 0, 0.07), crest(i + 1, 0, 0.07), crest(i + 1, 0, 0.25), crest(i, 0, 0.25)], spray);
          }
        }
        for (var i = 0; i < 8; i++) {
          _glow(canvas, crest(i, 21, 0.01), crest(i + 1, 21, 0.01), 1.2);
        }
        _solar(canvas, o, -0.4, -0.2, -0.24, -0.1, 24, 30);
        final spire = _Iso(o.p(0.3, -0.1), o.s);
        _drum(canvas, spire, 0.05, 0.035, 0, 40, _composite);
        _drum(canvas, spire, 0.05, 0.09, 40, 45, _glassBlue, top: _composite);
        _glow(canvas, spire.p(0.03, 0.03, 4), spire.p(0.025, 0.025, 39), 1);
        top = 48;
    }
    _panel(canvas, _front(o, e == 6 ? 0.2 : (e == 5 ? 0.14 : 0.135)), -0.08, 0.08, e == 2 ? 6 : 10, e == 2 ? 9 : 12.5,
        ModelPainter._shade(owner, 0.85));
    _flag(canvas, o.p(0.44, 0, e == 2 ? 11 : 17), owner, t, height: 9);
    return top;
  }
}
