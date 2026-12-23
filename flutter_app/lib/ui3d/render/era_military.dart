part of 'models.dart';

/// What a wall of an era is made of.
typedef _WallStyle = ({Color face, Color cap, double height, double width});

/// The buildings of defence and war in each era. [e] is the era (1 to 6).
extension _EraMilitary on ModelPainter {
  // Barracks ---------------------------------------------------------------------

  double _barracksOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    final hall = _Iso(o.p(-0.03, -0.12), o.s);
    _groundShadow(canvas, hall, 0.4, 0.15, 14);
    final double top;
    if (e == 1) {
      top = _body(canvas, hall, 1, 0.39, 0.13, 11);
      _columns(canvas, _front(hall, 0.17), 0.39, 7, 0, 11, const Color(0xFFF1E7CC), w: 1.8);
      _stroke(canvas, hall.p(-0.39, 0.17, 11), hall.p(0.39, 0.17, 11), _terracotta, 3);
    } else if (e == 3) {
      top = _body(canvas, hall, 3, 0.4, 0.14, 13, chimney: false);
      final gate = _Iso(hall.p(0, 0.06), o.s);
      _box(canvas, gate, 0.075, 0.1, 17, _render);
      _arch(canvas, _front(gate, 0.1), 0, 0.04, 0, 11, _beam);
      _gableY(canvas, gate, 0.075, 0.1, 17, 7, _slate, _render, over: 0.012);
    } else {
      top = _body(canvas, hall, e, 0.4, 0.14, e == 5 ? 10 : 11, chimney: false);
    }
    // the training yard
    switch (e) {
      case 1:
        for (final (x, y) in const [(0.16, 0.28), (0.28, 0.25), (0.38, 0.2)]) {
          final p = o.p(x, y);
          _oval(canvas, p.translate(0, -4 * o.s), 6.5 * o.s, 8 * o.s, const Color(0xFF8A5A3A));
          _dot(canvas, p.translate(0, -4 * o.s), 1.3 * o.s, const Color(0xFFC0A060));
        }
        _spears(canvas, o, const Color(0xFFB08D57));
      case 2:
        _post(canvas, o);
        _spears(canvas, o, ModelPainter._steel);
      case 3:
        _spears(canvas, o, _iron);
        for (final (x, y, z) in const [(0.22, 0.28, 0.0), (0.3, 0.28, 0.0), (0.26, 0.33, 0.0), (0.26, 0.29, 3.6)]) {
          _dot(canvas, o.p(x, y, z + 2.2), 2.4 * o.s, const Color(0xFF34373A));
        }
      case 4:
        // a gateway in the middle of the long hall and the drill square before it
        final gate = _Iso(hall.p(0, 0.1), o.s);
        _box(canvas, gate, 0.085, 0.07, 17, _brick);
        _arch(canvas, _front(gate, 0.07), 0, 0.06, 0, 13, const Color(0xFFC2A586));
        _arch(canvas, _front(gate, 0.072), 0, 0.045, 0, 11, _opening);
        _gableY(canvas, gate, 0.085, 0.07, 17, 6, _sooty, _brick, over: 0.01);
        _fill(canvas, [o.p(-0.14, 0.1), o.p(0.38, 0.1), o.p(0.38, 0.44), o.p(-0.14, 0.44)], const Color(0xFFB7A585));
        for (var row = 0; row < 2; row++) {
          for (var i = 0; i < 4; i++) {
            final p = o.p(-0.04 + i * 0.1, 0.22 + row * 0.13);
            _stroke(canvas, p, p.translate(0, -4.5 * o.s), const Color(0xFF34424C), 2);
            _dot(canvas, p.translate(0, -5.8 * o.s), 1.3 * o.s, const Color(0xFFC9A583));
          }
        }
      case 5:
        // sandbags and a parked truck
        final truck = _Iso(o.p(0.24, 0.27), o.s);
        _box(canvas, truck, 0.11, 0.055, 5, const Color(0xFF626B4E), z0: 2.5);
        _box(canvas, _Iso(truck.p(0.08, 0), o.s), 0.035, 0.05, 4, const Color(0xFF7A8362), z0: 7.5);
        for (final x in const [-0.06, 0.07]) {
          _dot(canvas, truck.p(x, 0.06, 2.6), 2.4 * o.s, _opening);
        }
        for (var i = 0; i < 4; i++) {
          _oval(canvas, o.p(-0.34 + i * 0.09, 0.3, 2), 8 * o.s, 4.4 * o.s, const Color(0xFF9C8C66));
        }
      default:
        // a command tower behind the hall
        final post = _Iso(hall.p(0.36, -0.12), o.s);
        _drum(canvas, post, 0.05, 0.04, 0, 26, _composite);
        _drum(canvas, post, 0.05, 0.09, 26, 31, _glassBlue, top: _composite);
        _glow(canvas, post.p(0.03, 0.03, 4), post.p(0.03, 0.03, 25), 1);
        // a training pad with two drones over it
        _fill(canvas, [o.p(-0.36, 0.14), o.p(0.36, 0.14), o.p(0.36, 0.42), o.p(-0.36, 0.42)], const Color(0xFF6D757A));
        _lines(canvas, Path()..addPolygon([o.p(-0.3, 0.18), o.p(0.3, 0.18), o.p(0.3, 0.38), o.p(-0.3, 0.38)], true), _lamp, 1);
        for (final (x, y) in const [(-0.14, 0.28), (0.16, 0.3)]) {
          final d = o.p(x, y, 13);
          _box(canvas, _Iso(d, o.s), 0.04, 0.03, 3, _composite);
          for (final k in const [-7.0, 7.0]) {
            _oval(canvas, d.translate(k * o.s, -1), 8 * o.s, 2.4 * o.s, const Color(0x80E4E6E3));
          }
        }
    }
    _flag(canvas, hall.p(-0.4, 0, top - 2), owner, t, height: 12);
    return math.max(e == 6 ? 40 : 24, top + 8);
  }

  void _spears(Canvas canvas, _Iso o, Color tip) {
    for (final y in const [0.18, 0.34]) {
      _stroke(canvas, o.p(-0.22, y), o.p(-0.22, y, 5), ModelPainter._wood, 1.2);
    }
    _stroke(canvas, o.p(-0.22, 0.16, 4), o.p(-0.22, 0.36, 4), ModelPainter._wood, 1.2);
    for (final y in const [0.21, 0.26, 0.31]) {
      _stroke(canvas, o.p(-0.19, y), o.p(-0.25, y, 9), tip, 0.8);
    }
  }

  void _post(Canvas canvas, _Iso o) {
    final post = o.p(0.24, 0.26);
    _stroke(canvas, post, post.translate(0, -8 * o.s), ModelPainter._wood, 1.8);
    _stroke(canvas, post.translate(-3 * o.s, -6 * o.s), post.translate(3 * o.s, -6 * o.s), ModelPainter._wood, 1.4);
  }

  // Defensive tower ----------------------------------------------------------------

  double _defensiveTowerOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.17, 0.17, 30);
    switch (e) {
      case 1:
        // a square tower of clay brick leaning in, stepped merlons
        _frustum(canvas, o, 0.19, 0.19, 0.14, 0.14, 0, 26, _lime);
        _slits(canvas, o, 0.155, 0.155, 17);
        _panel(canvas, _front(o, 0.19), -0.04, 0.04, 0, 8, _opening);
        _box(canvas, o, 0.18, 0.18, 3, _mud, z0: 26);
        _steppedMerlons(canvas, o, 0.18, 29, _lime);
        _flag(canvas, o.p(0, 0, 29), owner, t);
        return 44;
      case 2:
        // a round tower with battlements and a pointed slate roof
        _drum(canvas, o, 0.15, 0.14, 0, 30, _rubble);
        for (final z in const [10.0, 21.0]) {
          _panel(canvas, _front(o, 0.145), -0.014, 0.014, z, z + 5, _opening);
        }
        _drum(canvas, o, 0.18, 0.18, 29, 34, ModelPainter._stoneDark);
        _crenels(canvas, o, 0.12, 0.12, 34, ModelPainter._stoneDark, n: 3);
        _cone(canvas, o, 0.15, 36, 18, _spire);
        _flag(canvas, o.p(0, 0, 54), owner, t, height: 9);
        return 64;
      case 3:
        // a low thick gun tower with a sloped foot and embrasures
        _drum(canvas, o, 0.29, 0.23, 0, 8, _rubble);
        _drum(canvas, o, 0.22, 0.22, 8, 20, _render);
        _drum(canvas, o, 0.24, 0.24, 8, 9.6, _quoin);
        for (final (x, y) in const [(-0.156, 0.156), (0.0, 0.22), (0.156, 0.156), (0.22, 0.0)]) {
          final p = o.p(x, y, 14);
          _oval(canvas, p, 5 * o.s, 4 * o.s, _opening);
          _stroke(canvas, p, p.translate((x - y) * 14, (x + y) * 8), const Color(0xFF34373A), 2.2);
        }
        _drum(canvas, o, 0.25, 0.25, 20, 23, _quoin);
        _cone(canvas, o, 0.22, 23, 9, _slate);
        _flag(canvas, o.p(0, 0, 32), owner, t, height: 10);
        return 46;
      case 4:
        // brick with an iron gun cupola
        _box(canvas, o, 0.17, 0.17, 25, _brick);
        _courses(canvas, o, 0.17, 0.17, 25, step: 2.6);
        _arch(canvas, _front(o, 0.17), 0, 0.045, 0, 8, _iron);
        for (final (f, half) in _faces(o, 0.17, 0.17)) {
          for (final u in _EraKit._spread(half, 2)) {
            _arch(canvas, f, u, 0.022, 14, 6, _opening);
          }
        }
        _box(canvas, o, 0.2, 0.2, 3, _iron, z0: 25);
        _drum(canvas, o, 0.13, 0.13, 28, 34, const Color(0xFF5D6266));
        _dome(canvas, o.p(0, 0, 34), 8 * o.s, _iron, lantern: false);
        _stroke(canvas, o.p(0, 0.1, 32), o.p(0.0, 0.36, 33), _opening, 2.6);
        _flag(canvas, o.p(0, 0, 40), owner, t, height: 11);
        return 54;
      case 5:
        // a concrete bunker tower with a wide head and slits
        _frustum(canvas, o, 0.16, 0.16, 0.12, 0.12, 0, 22, _concreteDark);
        _panel(canvas, _front(o, 0.16), -0.035, 0.035, 0, 7, _opening);
        _frustum(canvas, o, 0.12, 0.12, 0.23, 0.23, 22, 26, _concrete);
        _box(canvas, o, 0.23, 0.23, 10, _concrete, z0: 26);
        for (final (f, half) in _faces(o, 0.23, 0.23)) {
          _panel(canvas, f, -half * 0.8, half * 0.8, 29.5, 32, _opening);
        }
        _box(canvas, o, 0.25, 0.25, 2.5, _concreteDark, z0: 36);
        _stroke(canvas, o.p(0.0, 0.23, 31), o.p(0.0, 0.38, 31), _opening, 1.8);
        _stroke(canvas, o.p(-0.14, -0.1, 38), o.p(-0.14, -0.1, 50), _iron, 0.9);
        _flag(canvas, o.p(0.08, 0.04, 38), owner, t, height: 12);
        return 56;
      default:
        // a slim composite mast with a sensor ring and a turret
        _drum(canvas, o, 0.2, 0.12, 0, 5, _concreteDark);
        _drum(canvas, o, 0.075, 0.055, 5, 30, _composite);
        _glow(canvas, o.p(0.04, 0.04, 6), o.p(0.03, 0.03, 29), 1.2);
        _drum(canvas, o, 0.15, 0.15, 24, 26, _glassBlue);
        _drum(canvas, o, 0.1, 0.18, 30, 34, _composite);
        _drum(canvas, o, 0.18, 0.14, 34, 39, _glassBlue, top: _composite);
        _lines(canvas, Path()..addPolygon([o.p(-0.127, 0.127, 34), o.p(0.127, 0.127, 34), o.p(0.127, -0.127, 34)], false), _lamp, 1.1);
        _box(canvas, o, 0.06, 0.05, 4, _concrete, z0: 39);
        _stroke(canvas, o.p(0, 0.04, 41), o.p(0, 0.3, 42), _iron, 2);
        _flag(canvas, o.p(-0.08, -0.08, 39), owner, t, height: 12);
        return 56;
    }
  }

  /// Merlons with a step, as on the walls of the first cities.
  void _steppedMerlons(Canvas canvas, _Iso o, double a, double h, Color c) {
    for (final (x, y) in [(-a + 0.04, a - 0.03), (0.0, a - 0.03), (a - 0.04, a - 0.03), (a - 0.03, 0.0), (a - 0.03, -a + 0.04)]) {
      final m = _Iso(o.p(x, y, h), o.s);
      _box(canvas, m, 0.042, 0.03, 3, c);
      _box(canvas, m, 0.022, 0.02, 2.6, c, z0: 3);
    }
  }

  // Fortress ---------------------------------------------------------------------

  /// A fortress from era II on.
  double _fortressOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.4, 0.4, 14);
    switch (e) {
      case 2:
        return _castle(canvas, o, owner, t);
      case 3:
        // a star fort: low sloped ramparts with pointed bastions round a block
        const rim = [(-0.3, -0.3), (0.0, -0.22), (0.3, -0.3), (0.22, 0.0), (0.3, 0.3), (0.0, 0.22), (-0.3, 0.3), (-0.22, 0.0)];
        const k = 1.5;
        for (var i = 0; i < rim.length; i++) {
          final (x, y) = rim[i];
          final (x2, y2) = rim[(i + 1) % rim.length];
          final lit = (x + x2) < (y + y2);
          if (x + x2 + y + y2 < 0) continue;
          _fill(canvas, [o.p(x * k, y * k), o.p(x2 * k, y2 * k), o.p(x2 * 1.3, y2 * 1.3, 9), o.p(x * 1.3, y * 1.3, 9)],
              ModelPainter._shade(_brick, lit ? 1.1 : 0.78));
        }
        _fill(canvas, [for (final (x, y) in rim) o.p(x * 1.3, y * 1.3, 9)], _quoin);
        _fill(canvas, [for (final (x, y) in rim) o.p(x * 1.05, y * 1.05, 9)], const Color(0xFF75774F));
        for (final (x, y) in const [(0.33, 0.33), (-0.33, 0.33), (0.33, -0.33)]) {
          final gun = o.p(x, y, 10.5);
          _stroke(canvas, gun, gun.translate((x - y) * 16, (x + y) * 8), const Color(0xFF34373A), 2.4);
          _dot(canvas, gun, 1.8 * o.s, _opening);
        }
        final block = _Iso(o.p(-0.02, -0.02), o.s);
        _box(canvas, block, 0.19, 0.17, 14, _render, z0: 9);
        _framedRows(canvas, block, 0.19, 0.17, 14, z0: 9, floors: 1);
        _mansard(canvas, block, 0.19, 0.17, 23, _slate, rise: 8);
        _flag(canvas, block.p(0, 0, 34), owner, t, height: 14);
        return 50;
      case 4:
        // a polygon fort of brick with iron gun turrets
        const pts = [(-0.18, -0.42), (0.18, -0.42), (0.42, -0.18), (0.42, 0.18), (0.18, 0.42), (-0.18, 0.42), (-0.42, 0.18), (-0.42, -0.18)];
        _fill(canvas, [for (final (x, y) in pts) o.p(x, y, 0.5)], const Color(0xFF6E655A));
        void face(int i) {
          final (x, y) = pts[i];
          final (x2, y2) = pts[(i + 1) % 8];
          _fill(canvas, [o.p(x, y), o.p(x2, y2), o.p(x2, y2, 11), o.p(x, y, 11)],
              ModelPainter._shade(_brick, (x + x2) < (y + y2) ? 1 : 0.74));
          _stroke(canvas, o.p(x, y, 11), o.p(x2, y2, 11), const Color(0xFFC2A586), 2.4);
          for (final k in const [0.3, 0.7]) {
            _dot(canvas, o.p(x + (x2 - x) * k, y + (y2 - y) * k, 5), 1.5 * o.s, _opening);
          }
        }

        for (final i in const [7, 0, 6, 1]) {
          final (x, y) = pts[i];
          final (x2, y2) = pts[(i + 1) % 8];
          _stroke(canvas, o.p(x, y, 9), o.p(x2, y2, 9), _brickDark, 4);
        }
        final block = _Iso(o.p(-0.06, -0.08), o.s);
        _box(canvas, block, 0.17, 0.13, 20, _brick);
        _works(canvas, block, 0.17, 0.13, 20);
        _box(canvas, block, 0.185, 0.145, 2, _iron, z0: 20);
        _flag(canvas, block.p(0.06, 0, 22), owner, t, height: 18);
        for (final i in const [2, 3, 4, 5]) {
          face(i);
        }
        for (final (x, y) in const [(-0.26, 0.26), (0.26, -0.26), (0.28, 0.28)]) {
          final turret = _Iso(o.p(x, y), o.s);
          _drum(canvas, turret, 0.09, 0.09, 8, 14, const Color(0xFF5D6266));
          _dome(canvas, turret.p(0, 0, 14), 6 * o.s, _iron, lantern: false);
          _stroke(canvas, turret.p(0.02, 0.02, 15), turret.p(x * 0.75, y * 0.75, 16), _opening, 2.2);
        }
        return 46;
      case 5:
        // a concrete ring with gun turrets and a buried command post
        _frustum(canvas, o, 0.45, 0.45, 0.38, 0.38, 0, 9, _concreteDark, top: _concrete);
        _fill(canvas, [o.p(-0.27, -0.27, 9), o.p(0.27, -0.27, 9), o.p(0.27, 0.27, 9), o.p(-0.27, 0.27, 9)], const Color(0xFF6C6E66));
        _panel(canvas, _front(o, 0.44), -0.07, 0.07, 0, 6, _opening);
        final post = _Iso(o.p(-0.05, -0.05), o.s);
        _frustum(canvas, post, 0.19, 0.17, 0.14, 0.12, 9, 20, _concrete);
        for (final (f, half) in _faces(post, 0.17, 0.15)) {
          _panel(canvas, f, -half * 0.75, half * 0.75, 13.5, 15.5, _opening);
        }
        _stroke(canvas, post.p(0, 0, 20), post.p(0, 0, 36), _iron, 0.9);
        _oval(canvas, post.p(0, 0, 36), 9 * o.s, 4 * o.s, _concreteDark);
        _flag(canvas, post.p(-0.1, 0.02, 20), owner, t, height: 13);
        for (final (x, y) in const [(0.3, -0.3), (-0.3, 0.3), (0.3, 0.3)]) {
          final turret = _Iso(o.p(x, y), o.s);
          _drum(canvas, turret, 0.11, 0.09, 9, 14, const Color(0xFF7C7E74));
          _stroke(canvas, turret.p(0, 0, 13), turret.p(x * 0.85, y * 0.85, 14), _opening, 2.4);
        }
        return 46;
      default:
        // a six-sided citadel of composite with shield pylons
        const n = 6;
        Offset at(double r, int i, double z) => o.p(r * math.cos(i * math.pi / 3 + 0.26), r * math.sin(i * math.pi / 3 + 0.26), z);
        void wall(double r0, double r1, double z0, double z1, Color c) {
          for (var i = 0; i < n; i++) {
            final mid = i * math.pi / 3 + 0.26 + math.pi / 6;
            if (math.cos(mid) + math.sin(mid) < -0.2) continue;
            _fill(canvas, [at(r0, i, z0), at(r0, i + 1, z0), at(r1, i + 1, z1), at(r1, i, z1)],
                ModelPainter._shade(c, 0.86 + 0.16 * math.sin(mid - math.pi / 4)));
          }
          _fill(canvas, [for (var i = 0; i < n; i++) at(r1, i, z1)], ModelPainter._shade(c, 1.08));
        }

        wall(0.48, 0.41, 0, 10, _concrete);
        for (var i = 0; i < n; i++) {
          _glow(canvas, at(0.41, i, 10), at(0.41, i + 1, 10), 1.1);
        }
        void pylon(int i) {
          final foot = at(0.4, i, 10), head = at(0.4, i, 26);
          _stroke(canvas, foot, head, _composite, 3.2);
          _dot(canvas, head, 3 * o.s, _lamp);
          _dot(canvas, head, 1.4 * o.s, const Color(0xFFF4FBF6));
        }

        pylon(3);
        pylon(4);
        pylon(5);
        wall(0.23, 0.18, 10, 24, _glassBlue);
        wall(0.2, 0.08, 24, 30, _composite);
        _flag(canvas, o.p(0, 0, 30), owner, t, height: 13);
        pylon(0);
        pylon(2);
        pylon(1);
        return 48;
    }
  }

  /// The castle of era II.
  double _castle(Canvas canvas, _Iso o, Color owner, double t) {
    const a = 0.4, wh = 12.0, w = 0.05;
    void tower(double x, double y) {
      final at = _Iso(o.p(x, y), o.s);
      _drum(canvas, at, 0.085, 0.085, 0, wh + 8, _rubble);
      _cone(canvas, at, 0.11, wh + 8, 13, _shingle);
    }

    // back walls
    _box(canvas, _Iso(o.p(0, -a + w), o.s), a, w, wh, _rubble);
    _box(canvas, _Iso(o.p(-a + w, 0), o.s), w, a, wh, _rubble);
    tower(-a * 0.92, -a * 0.92);
    tower(a * 0.92, -a * 0.92);
    tower(-a * 0.92, a * 0.92);
    // the keep
    _box(canvas, o, 0.16, 0.16, 26, _rubble);
    _courses(canvas, o, 0.16, 0.16, 26);
    _arch(canvas, _front(o, 0.16), 0, 0.03, 15, 6, _opening);
    _crenels(canvas, o, 0.17, 0.17, 26, ModelPainter._stoneDark, n: 3);
    _hip(canvas, o, 0.12, 0.12, 28, 14, _shingle, over: 0);
    _flag(canvas, o.p(0, 0, 42), owner, t, height: 12);
    // front walls with battlements
    for (final (x, y, ax, ay) in const [(a - w, 0.0, w, a), (0.0, a - w, a, w)]) {
      final side = _Iso(o.p(x, y), o.s);
      _box(canvas, side, ax, ay, wh, _rubble);
      _courses(canvas, side, ax, ay, wh);
      _crenels(canvas, side, ax, ay, wh, ModelPainter._stoneDark, n: 6);
    }
    _arch(canvas, _front(_Iso(o.p(0, a - w), o.s), w), 0, 0.075, 0, 10, _beam);
    _panel(canvas, _front(o, a), -0.26, -0.15, 3, 10, owner);
    tower(a * 0.92, a * 0.92);
    return 56;
  }

  // Walls ------------------------------------------------------------------------

  static const List<_WallStyle> _walls = [
    (face: _lime, cap: _terracotta, height: 12, width: 0.14),
    (face: _rubble, cap: ModelPainter._stoneDark, height: 14, width: 0.13),
    (face: Color(0xFF9A6D57), cap: _quoin, height: 11, width: 0.19),
    (face: _brick, cap: _iron, height: 14, width: 0.12),
    (face: _concrete, cap: _concreteDark, height: 14, width: 0.09),
    (face: _composite, cap: _glassBlue, height: 16, width: 0.1),
  ];

  /// What stands on the top of a wall of era [e], along [a] to [b] (points on
  /// the top at height zero, [at] gives a point of the stretch).
  void _wallCrown(Canvas canvas, _Iso Function(double f, double across) at, int n, int e, double length, double w,
      _WallStyle style) {
    switch (e) {
      case 1:
        for (var i = 1; i <= n; i += 2) {
          final m = at((i - 0.3) / (n + 0.4), 0);
          _box(canvas, m, 0.065, 0.065, 2.5, _lime);
          _box(canvas, m, 0.035, 0.035, 2.5, _lime, z0: 2.5);
        }
        _stroke(canvas, at(0, w).g, at(1, w).g, _terracotta, 1.8);
      case 2:
        for (var i = 1; i <= n; i++) {
          _box(canvas, at((i - 0.3) / (n + 0.4), 0), 0.045, 0.045, 4, style.cap);
        }
      case 3:
        // a turfed top behind a stone cordon, a gun port now and then
        _stroke(canvas, at(0, 0).g, at(1, 0).g, const Color(0xFF6F7A4A), 5);
        _stroke(canvas, at(0, w).g.translate(0, 2), at(1, w).g.translate(0, 2), _quoin, 1.8);
      case 4:
        _stroke(canvas, at(0, w).g, at(1, w).g, const Color(0xFFC2A586), 1.6);
        final spikes = Path();
        for (var i = 0; i <= n * 2; i++) {
          final p = at(i / (n * 2), 0).g;
          _segment(spikes, p, p.translate(0, -5));
        }
        _lines(canvas, spikes, _iron, 1);
        _stroke(canvas, at(0, 0).g.translate(0, -3), at(1, 0).g.translate(0, -3), _iron, 0.9);
      case 5:
        // slab joints and a coil of wire on brackets
        for (var i = 1; i < 3; i++) {
          final p = at(i / 3, w).g;
          _stroke(canvas, p, p.translate(0, style.height), _concreteDark, 1.2);
        }
        for (final f in const [0.15, 0.85]) {
          final p = at(f, 0).g;
          _stroke(canvas, p, p.translate(0, -5), _iron, 1);
        }
        final wire = Path();
        for (var i = 0; i < 12; i++) {
          final p = at(i / 12, 0).g.translate(0, i.isEven ? -5.5 : -2.5);
          i == 0 ? wire.moveTo(p.dx, p.dy) : wire.lineTo(p.dx, p.dy);
        }
        _lines(canvas, wire, const Color(0xFF5B6064), 0.8);
      default:
        _stroke(canvas, at(0, 0).g.translate(0, -1), at(1, 0).g.translate(0, -1), _glassBlue, 2.4);
        _glow(canvas, at(0, 0).g.translate(0, -3), at(1, 0).g.translate(0, -3), 1.1);
        _glow(canvas, at(0.1, w).g.translate(0, style.height * 0.55), at(0.9, w).g.translate(0, style.height * 0.55), 0.8);
    }
  }

  /// A wall that runs on to its neighbours: a post in the middle and a
  /// stretch of wall towards every wall or tower it joins, so a line of
  /// walls reads as one wall. Lengths stay at map scale so stretches meet;
  /// only the height grows with the level.
  double _joinedWall(Canvas canvas, Offset ground, double s, List<WallLink> links, Color owner, int e) {
    final o = _Iso(ground);
    final style = _walls[e - 1];
    final h = style.height * s;
    // Back stretches first, then the sides, the post, the front ones.
    final ordered = [...links]..sort((a, b) => (a.dx + a.dy).compareTo(b.dx + b.dy));
    var post = false;
    for (final l in ordered) {
      if (!post && l.dx + l.dy > 0) {
        _wallPost(canvas, o, h, owner, e);
        post = true;
      }
      _wallStretch(canvas, o, l, h, l.dx != 0 && l.dy != 0 ? style.width * 1.25 : style.width, e);
    }
    if (!post) _wallPost(canvas, o, h, owner, e);
    return h + 10;
  }

  void _wallPost(Canvas canvas, _Iso o, double h, Color owner, int e) {
    switch (e) {
      case 1:
        _frustum(canvas, o, 0.2, 0.2, 0.17, 0.17, 0, h + 4, _lime);
        _steppedMerlons(canvas, o, 0.17, h + 4, _lime);
      case 2:
        _box(canvas, o, 0.18, 0.18, h + 4, ModelPainter._stoneDark);
        _crenels(canvas, o, 0.18, 0.18, h + 4, ModelPainter._shade(ModelPainter._stoneDark, 0.9), n: 2);
      case 3:
        // a little bastion with a sentry box
        _frustum(canvas, o, 0.25, 0.25, 0.19, 0.19, 0, h + 2, const Color(0xFF9A6D57), top: const Color(0xFF6F7A4A));
        _box(canvas, o, 0.2, 0.2, 1.6, _quoin, z0: h + 1);
        _drum(canvas, o, 0.065, 0.065, h + 2, h + 9, _render);
        _cone(canvas, o, 0.085, h + 9, 6, _copper);
      case 4:
        _box(canvas, o, 0.17, 0.17, h + 4, _brick);
        _box(canvas, o, 0.19, 0.19, 2, const Color(0xFFC2A586), z0: h + 4);
        _hip(canvas, o, 0.14, 0.14, h + 6, 6, _iron, over: 0);
      case 5:
        _frustum(canvas, o, 0.16, 0.16, 0.13, 0.13, 0, h + 5, _concrete);
        _panel(canvas, _front(o, 0.145), -0.08, 0.08, h - 1, h + 1.5, _opening);
        _box(canvas, o, 0.17, 0.17, 2.5, _concreteDark, z0: h + 5);
      default:
        _drum(canvas, o, 0.16, 0.13, 0, h + 3, _composite);
        _drum(canvas, o, 0.09, 0.09, h + 3, h + 8, _glassBlue);
        _dot(canvas, o.p(0, 0, h + 10), 2.6 * o.s, _lamp);
    }
    _panel(canvas, _front(o, e == 3 ? 0.225 : 0.175), -0.05, 0.05, h - 5, h - 1, owner);
  }

  void _wallStretch(Canvas canvas, _Iso o, WallLink l, double h, double w, int e) {
    final style = _walls[e - 1];
    final len = math.sqrt(l.dx * l.dx + l.dy * l.dy);
    final ux = l.dx / len, uy = l.dy / len; // along
    final px = -uy, py = ux; // across
    final reach = l.reach * len;
    final ex = ux * reach, ey = uy * reach;
    final climb = l.rise * (l.reach / 0.5);
    // Footprint: from the middle to the end, w to either side; the far end
    // follows the ground to the neighbour. The foot of a rampart is wider.
    final foot = e == 3 ? 1.35 : 1.0, head = e == 3 ? 0.8 : 1.0;
    Offset at(double x, double y, double z, bool far) => o.p(x, y, z + (far ? climb : 0));
    (double, double) corner(double side, bool far, double k) =>
        ((far ? ex : 0) + px * w * side * k, (far ? ey : 0) + py * w * side * k);
    final Color face = style.face;
    void quad((double, double) a, (double, double) b, (double, double) c, (double, double) d, bool farB, double za, double zc, Color col) =>
        _fill(canvas, [at(a.$1, a.$2, za, false), at(b.$1, b.$2, za, farB), at(c.$1, c.$2, zc, farB), at(d.$1, d.$2, zc, false)], col);
    // The side that is seen faces +x and +y.
    final double seen = px + py > 0 ? 1 : (px + py < 0 ? -1 : (px > 0 ? 1 : -1));
    final nx = px * seen, ny = py * seen;
    final shade = (nx * nx * 0.72 + ny * ny).clamp(0.6, 1.0);
    quad(corner(seen, false, foot), corner(seen, true, foot), corner(seen, true, head), corner(seen, false, head), true, 0, h,
        ModelPainter._shade(face, shade));
    // The end facing the viewer (it meets the next stretch or a tower).
    if (ux + uy > 0) {
      _fill(canvas, [
        at(corner(1, true, foot).$1, corner(1, true, foot).$2, 0, true),
        at(corner(-1, true, foot).$1, corner(-1, true, foot).$2, 0, true),
        at(corner(-1, true, head).$1, corner(-1, true, head).$2, h, true),
        at(corner(1, true, head).$1, corner(1, true, head).$2, h, true),
      ], ModelPainter._shade(face, 0.8));
    }
    // Top and what stands on it.
    quad(corner(1, false, head), corner(1, true, head), corner(-1, true, head), corner(-1, false, head), true, h, h,
        ModelPainter._shade(face, 1.12));
    _Iso along(double f, double across) => _Iso(o.p(ex * f + nx * across, ey * f + ny * across, h + climb * f), o.s);
    _wallCrown(canvas, along, (reach / 0.14).floor(), e, reach, w * head, (face: face, cap: style.cap, height: h, width: w));
  }

  /// A single stretch of wall between two posts, running along x.
  double _singleWall(Canvas canvas, _Iso o, int e, Color owner) {
    final style = _walls[e - 1];
    final h = style.height, w = style.width * 0.75;
    _groundShadow(canvas, o, 0.42, 0.11, 12);
    if (e == 3) {
      _frustum(canvas, o, 0.38, w * 1.35, 0.36, w * 0.8, 0, h, style.face);
    } else {
      _box(canvas, o, 0.36, w, h, style.face);
      if (e == 1 || e == 2 || e == 4) _courses(canvas, o, 0.36, w, h, step: 2.8);
    }
    _Iso along(double f, double across) => _Iso(o.p(-0.36 + 0.72 * f, across, h), o.s);
    _wallCrown(canvas, along, 5, e, 0.72, w, style);
    for (final x in const [-0.4, 0.4]) {
      final post = _Iso(o.p(x, 0), o.s * 0.8);
      _wallPost(canvas, post, h * 1.25, owner, e);
    }
    _panel(canvas, _front(o, e == 3 ? w * 1.25 : w), -0.06, 0.06, h - 6, h - 2.5, ModelPainter._shade(owner, 0.8));
    return h + 14;
  }

  // Airfield and flak --------------------------------------------------------------

  /// An airfield from era V on.
  double _airfieldOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    final h = _Iso(o.p(-0.2, -0.3), o.s);
    if (e == 5) {
      _quad(canvas, o, -0.48, -0.12, 0.48, 0.12, 0, const Color(0xFF55585A));
      for (var i = 0; i < 4; i++) {
        _quad(canvas, o, -0.4 + i * 0.22, -0.015, -0.3 + i * 0.22, 0.015, 0, const Color(0xFFEDEDED));
      }
      // an arched steel hangar
      _hangar(canvas, h, const Color(0xFF9DA4A8), false);
      final tower = _Iso(o.p(0.14, -0.33), o.s);
      _box(canvas, tower, 0.045, 0.045, 16, _concrete);
      _box(canvas, tower, 0.08, 0.08, 5, _band, z0: 16);
      _flatRoof(canvas, tower, 0.08, 0.08, 21, _concrete);
      final mast = o.p(0.36, -0.28), tip = mast.translate(0, -15 * o.s);
      _stroke(canvas, mast, tip, _opening, 0.9);
      _fill(canvas, [tip, tip.translate(10, 2), tip.translate(9, 4), tip.translate(0, 4)], const Color(0xFFB5764C));
      _flag(canvas, h.p(-0.17, 0, 14), owner, t, height: 8);
      return 32;
    }
    // a landing strip with lights and a round pad for drones
    _quad(canvas, o, -0.48, -0.12, 0.48, 0.13, 0, const Color(0xFF454C55));
    for (var i = 0; i < 6; i++) {
      final x = -0.44 + i * 0.175;
      for (final y in const [-0.11, 0.12]) {
        _dot(canvas, o.p(x, y, 0.5), 1.1, _lamp);
      }
    }
    _glow(canvas, o.p(-0.4, 0), o.p(0.4, 0), 0.8);
    _hangar(canvas, h, _composite, true);
    final pad = _Iso(o.p(0.22, 0.29), o.s);
    _drum(canvas, pad, 0.14, 0.14, 0, 2, _concrete);
    _lines(canvas, Path()..addPolygon(_ring(pad, 0.09, 2), true), _lamp, 0.9);
    _box(canvas, pad, 0.035, 0.03, 3, _composite, z0: 4);
    for (final (dx, dy) in const [(-7.0, -2.0), (7.0, -2.0), (-5.0, 3.0), (5.0, 3.0)]) {
      _oval(canvas, pad.p(0, 0, 7).translate(dx * o.s, dy * o.s), 7 * o.s, 2.4 * o.s, const Color(0x80E4E6E3));
    }
    final tower = _Iso(o.p(0.2, -0.32), o.s);
    _drum(canvas, tower, 0.04, 0.028, 0, 28, _composite);
    _glow(canvas, tower.p(0.025, 0.025, 3), tower.p(0.02, 0.02, 26), 0.9);
    _drum(canvas, tower, 0.05, 0.095, 28, 33, _glassBlue, top: _composite);
    _stroke(canvas, tower.p(0, 0, 33), tower.p(0, 0, 40), _iron, 0.9);
    _flag(canvas, h.p(-0.17, 0, 14), owner, t, height: 8);
    return 46;
  }

  void _hangar(Canvas canvas, _Iso o, Color c, bool solar) {
    const n = 8;
    Offset arc(double x, int i) {
      final k = math.pi * i / n;
      return o.p(x, -0.14 * math.cos(k), 13 * math.sin(k));
    }

    for (var i = 0; i < n; i++) {
      _fill(canvas, [arc(-0.17, i), arc(-0.17, i + 1), arc(0.17, i + 1), arc(0.17, i)],
          ModelPainter._shade(c, 0.74 + 0.3 * math.sin(math.pi * (i + 2) / (n + 2))));
      if (solar && i >= n ~/ 2 && i < n - 1) {
        _fill(canvas, [arc(-0.13, i), arc(-0.13, i + 1), arc(0.13, i + 1), arc(0.13, i)], _solarCell);
      }
    }
    _fill(canvas, [for (var i = 0; i <= n; i++) arc(0.17, i)], solar ? _glassBlue : const Color(0xFF3C4246));
    _lines(canvas, Path()..addPolygon([for (var i = 0; i <= n; i++) arc(0.17, i)], false), solar ? _lamp : _concreteDark, 1.3);
  }

  /// A flak tower from era V on.
  double _flakTowerOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.2, 0.2, 30);
    if (e == 5) {
      _box(canvas, o, 0.18, 0.18, 24, _concrete);
      _panel(canvas, _front(o, 0.18), -0.04, 0.04, 0, 7, _opening);
      _panel(canvas, _front(o, 0.182), -0.14, 0.14, 15, 17, _opening);
      _box(canvas, o, 0.25, 0.25, 6, _concreteDark, z0: 24);
      for (final (x, y) in const [(-0.13, -0.13), (0.13, -0.13), (-0.13, 0.13), (0.13, 0.13)]) {
        final base = o.p(x, y, 30);
        for (final k in const [-1.6, 1.6]) {
          _stroke(canvas, base.translate(k, 0), base.translate(k + 5, -10), _opening, 1.4);
        }
        _box(canvas, _Iso(base, o.s), 0.035, 0.035, 3, const Color(0xFF5E605C));
      }
      _panel(canvas, _front(o, 0.252), -0.21, 0.21, 25.5, 28.5, owner);
      return 44;
    }
    // a composite shaft carrying a radar dome and two rail guns
    _frustum(canvas, o, 0.2, 0.2, 0.11, 0.11, 0, 22, _composite);
    _glow(canvas, o.p(0.2, 0.2, 0), o.p(0.11, 0.11, 22), 1.2);
    _drum(canvas, o, 0.2, 0.22, 22, 28, _glassBlue, top: _composite);
    for (final y in const [-0.13, 0.13]) {
      final back = o.p(-0.06, y, 30), tip = o.p(0.3, y, 40);
      _stroke(canvas, back, tip, _iron, 3);
      _stroke(canvas, back.translate(0, -2), tip.translate(0, -2), _concrete, 1);
      _glow(canvas, Offset.lerp(back, tip, 0.45)!, Offset.lerp(back, tip, 0.85)!, 0.9);
    }
    final dome = o.p(-0.04, -0.02, 36);
    _dot(canvas, dome, 7.5 * o.s, _concrete);
    _dot(canvas, dome.translate(-1.8 * o.s, -2 * o.s), 5 * o.s, _composite);
    _panel(canvas, _front(o, 0.16), -0.09, 0.09, 18, 21, owner);
    _flag(canvas, dome.translate(0, -7 * o.s), owner, t, height: 8);
    return 54;
  }
}
