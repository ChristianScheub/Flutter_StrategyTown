part of 'models.dart';

/// The buildings of the city in each era: the centre, houses, the places of
/// learning, the market and the arena. [e] is the era (1 to 6).
extension _EraCivic on ModelPainter {
  double _cityCentre(Canvas canvas, _Iso o, int e, Color owner, int level, double t) {
    final houses = <(double, double)>[(-0.3, -0.28), (0.28, -0.3), (-0.32, 0.18), (0.3, 0.22)];
    final shown = math.min(houses.length, 1 + level);
    // A paved square under the town, so the city stands out from the land
    // around it also when zoomed out.
    const a = 0.46;
    final paving = const [Color(0xC4D6BD8C), Color(0xC4ADA38F), Color(0xC4CFC3A6), Color(0xC48F857A), Color(0xC4AEADA8), Color(0xC4D4D8D6)];
    _fill(canvas, [o.p(-a, -a), o.p(a, -a), o.p(a, a), o.p(-a, a)], paving[e - 1]);
    const f = 0.3;
    _fill(canvas, [o.p(-f, -f), o.p(f, -f), o.p(f, f), o.p(-f, f)], const Color(0x30FFFFFF));
    if (e == 6 && _fine) {
      final ring = Path()..addPolygon([o.p(-f, -f), o.p(f, -f), o.p(f, f), o.p(-f, f)], true);
      _lines(canvas, ring, _lamp, 1);
    }
    _groundShadow(canvas, o, 0.22, 0.22, 34);

    void house(int i) {
      final (x, y) = houses[i];
      final h = _Iso(o.p(x, y), o.s);
      final ax = e == 5 ? 0.09 : 0.1;
      _groundShadow(canvas, h, ax, 0.08, 9);
      _body(canvas, h, e, ax, 0.08, const [8.0, 8.0, 10.0, 10.0, 15.0, 13.0][e - 1], variant: i, gableFront: i.isOdd);
    }

    for (var i = 0; i < shown; i++) {
      if (houses[i].$1 + houses[i].$2 <= 0) house(i);
    }
    final grow = level * 1.5;
    final double top;
    switch (e) {
      case 1:
        // A temple on two steps: columns round the cella, a low tiled gable.
        _box(canvas, o, 0.24, 0.24, 3, _lime);
        _box(canvas, o, 0.21, 0.21, 3, _lime, z0: 3);
        final h = 17 + grow;
        _box(canvas, o, 0.12, 0.12, h, _mud, z0: 6);
        _panel(canvas, _front(o, 0.12), -0.035, 0.035, 6, 16, _opening);
        for (final (f, half) in _faces(o, 0.19, 0.19)) {
          _columns(canvas, f, half, 4, 6, 6 + h, const Color(0xFFF1E7CC), w: 2.4);
        }
        _box(canvas, o, 0.21, 0.21, 2.5, _lime, z0: 6 + h);
        _gableY(canvas, o, 0.2, 0.2, 8.5 + h, 7, _terracotta, _lime, over: 0.03);
        _flag(canvas, o.p(0, 0, 15.5 + h), owner, t, height: 13);
        top = h + 29;
      case 2:
        // The keep with its battlements and a turret with a pointed roof.
        final h = 27 + grow;
        _box(canvas, o, 0.19, 0.19, h, _rubble);
        _courses(canvas, o, 0.19, 0.19, h);
        for (final (f, half) in _faces(o, 0.19, 0.19)) {
          for (final u in _EraKit._spread(half, 2)) {
            _arch(canvas, f, u, 0.02, 13, 6, _opening);
          }
        }
        _arch(canvas, _front(o, 0.19), 0, 0.05, 0, 11, _beam);
        _box(canvas, o, 0.22, 0.22, 4, ModelPainter._stoneDark, z0: h);
        _crenels(canvas, o, 0.22, 0.22, h + 4, ModelPainter._stoneDark, n: 3);
        final turret = _Iso(o.p(-0.16, 0.16), o.s);
        _drum(canvas, turret, 0.075, 0.075, 0, h + 9, _rubble);
        _cone(canvas, turret, 0.1, h + 9, 16, _spire);
        _banner(canvas, o, 0.19, h - 3, h - 14, owner);
        _flag(canvas, o.p(0.04, -0.04, h + 4), owner, t, height: 17);
        top = h + 27;
      case 3:
        // A town hall of framed windows with a clock tower under a copper dome.
        _box(canvas, o, 0.23, 0.2, 16, _render);
        _framedRows(canvas, o, 0.23, 0.2, 16);
        _arch(canvas, _front(o, 0.2), 0, 0.045, 0, 10, _beam);
        _box(canvas, o, 0.25, 0.22, 2, _quoin, z0: 16);
        _mansard(canvas, o, 0.22, 0.19, 18, _slate, rise: 7);
        final h = 34 + grow;
        _box(canvas, o, 0.09, 0.09, h - 20, _render, z0: 20);
        _box(canvas, o, 0.11, 0.11, 2, _quoin, z0: h);
        _clock(canvas, o.p(0, 0.092, h - 6), o.s);
        _dome(canvas, o.p(0, 0, h + 2), 9 * o.s, _copper);
        _banner(canvas, o, 0.2, 15, 7, owner, x: 0.14);
        _flag(canvas, o.p(0, 0, h + 16), owner, t, height: 10);
        top = h + 28;
      case 4:
        // A brick town hall and its tall clock tower with a pointed iron roof.
        _box(canvas, o, 0.23, 0.19, 17, _brick);
        _works(canvas, o, 0.23, 0.19, 17);
        _box(canvas, o, 0.245, 0.205, 1.6, const Color(0xFFC2A586), z0: 17);
        _gable(canvas, o, 0.23, 0.19, 18.6, 8, _sooty, _brick);
        final h = 42 + grow;
        final tower = _Iso(o.p(-0.1, 0.1), o.s);
        _box(canvas, tower, 0.08, 0.08, h, _brick);
        _courses(canvas, tower, 0.08, 0.08, h, step: 3);
        _clock(canvas, tower.p(0, 0.082, h - 8), o.s);
        _box(canvas, tower, 0.095, 0.095, 2, const Color(0xFFC2A586), z0: h);
        _hip(canvas, tower, 0.08, 0.08, h + 2, 15, _iron, over: 0.01);
        _banner(canvas, o, 0.19, 15, 7, owner, x: 0.1);
        _flag(canvas, tower.p(0, 0, h + 17), owner, t, height: 8);
        top = h + 27;
      case 5:
        // An office tower: bands of glass, a flat roof and an antenna.
        final h = 44 + grow * 1.2;
        _box(canvas, o, 0.23, 0.21, 9, _concreteDark);
        _ribbons(canvas, o, 0.23, 0.21, 9, floors: 1);
        _flatRoof(canvas, o, 0.23, 0.21, 9, _concrete);
        _box(canvas, o, 0.14, 0.14, h - 9, _concrete, z0: 9);
        _ribbons(canvas, o, 0.14, 0.14, h - 11, z0: 10, floors: 5);
        _flatRoof(canvas, o, 0.14, 0.14, h, _concrete);
        _box(canvas, _Iso(o.p(-0.04, -0.03), o.s), 0.05, 0.05, 4, _concreteDark, z0: h + 2);
        _banner(canvas, o, 0.14, h - 6, h - 20, owner);
        _flag(canvas, o.p(0.05, 0.03, h + 2), owner, t, height: 16);
        top = h + 18;
      default:
        // A tapering tower of glass with a slanted crown and light on its edges.
        final h = 50 + grow * 1.2;
        _glassBody(canvas, o, 0.23, 0.21, 9);
        _frustum(canvas, o, 0.14, 0.14, 0.09, 0.09, 9, h, _glassBlue, top: _composite);
        if (_fine) {
          final floors = Path();
          for (var z = 15.0; z < h - 3; z += 6) {
            final r = 0.14 - 0.05 * (z - 9) / (h - 9);
            _segment(floors, o.p(-r, r, z), o.p(r, r, z));
            _segment(floors, o.p(r, r, z), o.p(r, -r, z));
          }
          _lines(canvas, floors, const Color(0x80E4E6E3), 0.6);
        }
        _glow(canvas, o.p(0.14, 0.14, 9), o.p(0.09, 0.09, h), 1.3);
        _stroke(canvas, o.p(-0.14, 0.14, 9), o.p(-0.09, 0.09, h), _composite, 1.6);
        _stroke(canvas, o.p(0.14, -0.14, 9), o.p(0.09, -0.09, h), _composite, 1.6);
        // the slanted crown
        _fill(canvas, [o.p(0.09, 0.09, h), o.p(0.09, -0.09, h), o.p(0.09, -0.09, h + 11)], ModelPainter._shade(_composite, 0.72));
        _fill(canvas, [o.p(-0.09, -0.09, h + 11), o.p(0.09, -0.09, h + 11), o.p(0.09, 0.09, h), o.p(-0.09, 0.09, h)], _composite);
        _solar(canvas, o, -0.075, 0.075, -0.075, 0.07, h + 1.5, h + 10);
        _banner(canvas, o, 0.135, 32, 20, owner);
        _flag(canvas, o.p(0, -0.09, h + 11), owner, t, height: 11);
        top = h + 22;
    }
    for (var i = 0; i < shown; i++) {
      if (houses[i].$1 + houses[i].$2 > 0) house(i);
    }
    return top;
  }

  /// The owner's cloth hung on the shaded face at x = [ax].
  void _banner(Canvas canvas, _Iso o, double ax, double z1, double z0, Color owner, {double x = 0}) {
    _fill(canvas, [o.p(ax + 0.003, x - 0.05, z1), o.p(ax + 0.003, x + 0.05, z1), o.p(ax + 0.003, x + 0.05, z0), o.p(ax + 0.003, x, z0 + 3),
      o.p(ax + 0.003, x - 0.05, z0)], ModelPainter._shade(owner, 0.82));
  }

  void _clock(Canvas canvas, Offset c, double s) {
    _dot(canvas, c, 3 * s, _quoin);
    _dot(canvas, c, 2.2 * s, const Color(0xFFF0E9D6));
    _stroke(canvas, c, c.translate(0, -1.8 * s), _opening, 0.7);
    _stroke(canvas, c, c.translate(1.3 * s, 0.4 * s), _opening, 0.7);
  }

  double _housing(Canvas canvas, _Iso o, int e, int level) {
    final spots = [(-0.2, -0.18), (0.18, -0.16), (-0.02, 0.16), if (level >= 2) (0.26, 0.2), if (level >= 3) (-0.28, 0.22)]
      ..sort((a, b) => (a.$1 + a.$2).compareTo(b.$1 + b.$2));
    var i = 0;
    var top = 16.0;
    for (final (x, y) in spots) {
      final h = _Iso(o.p(x, y), o.s);
      _groundShadow(canvas, h, 0.1, 0.09, 8);
      switch (e) {
        case 1:
          // broad houses of clay under low tiled gables
          final wall = i.isEven ? _lime : _mud;
          _box(canvas, h, 0.13, 0.095, 8, wall);
          _panel(canvas, _front(h, 0.095), -0.025, 0.025, 0, 6, _opening);
          for (final x in const [-0.08, 0.08]) {
            _panel(canvas, _front(h, 0.095), x - 0.017, x + 0.017, 3.5, 6, _opening);
          }
          _gable(canvas, h, 0.13, 0.095, 8, 6, _terracotta, wall, over: 0.035);
        case 2:
          top = math.max(top, _body(canvas, h, 2, 0.095, 0.09, 8, variant: i, gableFront: i.isEven));
        case 3:
          // taller town houses
          top = math.max(top, _body(canvas, h, 3, 0.095, 0.085, 13, variant: i));
        case 4:
          // narrow brick terraces with their stacks
          _box(canvas, h, 0.085, 0.11, 11, _brick);
          _works(canvas, h, 0.085, 0.11, 11);
          _gableY(canvas, h, 0.085, 0.11, 11, 7, _sooty, _brickDark, over: 0.01);
          _chimney(canvas, h, -0.02, -0.07, 13, 10, r: 0.022, smoke: false);
          top = 24;
        case 5:
          // slab blocks of flats
          final tall = i.isEven ? 22.0 : 17.0;
          _box(canvas, h, 0.1, 0.075, tall, i.isEven ? _concrete : _concreteDark);
          _ribbons(canvas, h, 0.1, 0.075, tall, floors: (tall / 5.5).floor());
          _flatRoof(canvas, h, 0.1, 0.075, tall, _concrete);
          top = 27;
        default:
          // towers of flats with green balconies under slanted solar roofs
          final tall = i.isEven ? 24.0 : 19.0;
          top = math.max(top, _body(canvas, h, 6, 0.1, 0.085, tall, variant: i) + 4);
          for (var z = 6.0; z < tall - 2; z += 6) {
            _stroke(canvas, h.p(-0.1, 0.092, z), h.p(0.02, 0.092, z), const Color(0xFF6E8F55), 2);
            _stroke(canvas, h.p(0.108, 0.05, z + 2), h.p(0.108, -0.05, z + 2), _composite, 1.6);
          }
      }
      i++;
    }
    return top;
  }

  double _library(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.27, 0.21, 18);
    switch (e) {
      case 1:
        // a porch of columns before a low hall, a pediment with a copper shield
        _box(canvas, o, 0.3, 0.24, 2.5, _lime);
        _box(canvas, o, 0.24, 0.16, 13, _mud, z0: 2.5);
        _panel(canvas, _front(o, 0.16), -0.035, 0.035, 2.5, 10, _opening);
        _columns(canvas, _front(o, 0.22), 0.26, 5, 2.5, 15.5, const Color(0xFFF1E7CC), w: 2);
        _columns(canvas, _side(o, 0.26), 0.2, 3, 2.5, 15.5, const Color(0xFFD9CFB4), w: 2);
        _box(canvas, o, 0.27, 0.23, 2, _lime, z0: 15.5);
        _gableY(canvas, o, 0.26, 0.22, 17.5, 7, _terracotta, _lime, over: 0.02);
        _dot(canvas, o.p(0, 0.245, 20), 2 * o.s, _copper);
        return 28;
      case 2:
        // a scriptorium: tall pointed windows, a very steep roof, a bell turret
        _box(canvas, o, 0.26, 0.17, 15, _rubble);
        _courses(canvas, o, 0.26, 0.17, 15);
        for (final (f, half) in _faces(o, 0.26, 0.17)) {
          for (final u in _EraKit._spread(half, half > 0.2 ? 3 : 1)) {
            _arch(canvas, f, u, 0.026, 3, 10, const Color(0xFF3A5058));
          }
        }
        _gable(canvas, o, 0.26, 0.17, 15, 16, _shingle, _rubble, over: 0.02);
        final turret = _Iso(o.p(-0.22, 0.13), o.s);
        _box(canvas, turret, 0.05, 0.05, 30, _rubble);
        _arch(canvas, _front(turret, 0.05), 0, 0.022, 22, 6, _opening);
        _hip(canvas, turret, 0.05, 0.05, 30, 13, _spire, over: 0.012);
        return 42;
      case 3:
        _box(canvas, o, 0.27, 0.2, 16, _render);
        _framedRows(canvas, o, 0.27, 0.2, 16, floors: 1);
        _columns(canvas, _front(o, 0.215), 0.09, 4, 0, 16, const Color(0xFFF1E7CC), w: 1.6);
        _arch(canvas, _front(o, 0.21), 0, 0.035, 0, 9, _beam);
        _box(canvas, o, 0.29, 0.22, 2, _quoin, z0: 16);
        _mansard(canvas, o, 0.27, 0.2, 18, _slate, rise: 8);
        return 30;
      case 4:
        // a brick reading hall under an iron and glass lantern
        _box(canvas, o, 0.27, 0.21, 16, _brick);
        _works(canvas, o, 0.27, 0.21, 16, floors: 1);
        _box(canvas, o, 0.285, 0.225, 2, const Color(0xFFC2A586), z0: 16);
        _flatRoof(canvas, o, 0.26, 0.2, 18, _brickDark, floor: _sooty);
        final c = o.p(0, 0, 21);
        _dome(canvas, c, 12 * o.s, _iron);
        if (_fine) {
          for (final k in const [-0.6, 0.0, 0.6]) {
            _stroke(canvas, c.translate(k * 11 * o.s, -1), c.translate(k * 3 * o.s, -12 * o.s), const Color(0xFFC2A586), 0.9);
          }
        }
        return 38;
      case 5:
        // a block with tall upright fins, like books on a shelf
        _box(canvas, o, 0.27, 0.21, 4, _concreteDark);
        _panel(canvas, _front(o, 0.21), -0.2, 0.2, 0, 3, _band);
        _box(canvas, o, 0.29, 0.23, 15, _band, z0: 4);
        for (final (f, half) in _faces(o, 0.29, 0.23)) {
          for (final u in _EraKit._spread(half, (half * 28).round())) {
            _stroke(canvas, f(u, 4), f(u, 19), _concrete, 2);
          }
        }
        _flatRoof(canvas, o, 0.3, 0.24, 19, _concrete, up: 3);
        return 26;
      default:
        // floors of glass shifted over one another
        _glassBody(canvas, o, 0.22, 0.17, 8);
        _box(canvas, o, 0.27, 0.21, 2, _composite, z0: 8);
        final mid = _Iso(o.p(0.04, -0.02), o.s);
        _glassBody(canvas, mid, 0.24, 0.18, 8, z0: 10, glass: const Color(0xFF5E7C86));
        _box(canvas, mid, 0.27, 0.21, 2, _composite, z0: 18);
        final up = _Iso(o.p(-0.04, 0.01), o.s);
        _glassBody(canvas, up, 0.17, 0.14, 7, z0: 20);
        _fill(canvas, [up.p(0.17, 0.14, 27), up.p(0.17, -0.14, 27), up.p(0.17, -0.14, 38)], ModelPainter._shade(_composite, 0.72));
        _fill(canvas, [up.p(-0.17, -0.14, 38), up.p(0.17, -0.14, 38), up.p(0.17, 0.14, 27), up.p(-0.17, 0.14, 27)], _composite);
        _solar(canvas, up, -0.15, 0.15, -0.12, 0.11, 28.5, 37);
        return 36;
    }
  }

  double _university(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.34, 0.26, 24);
    switch (e) {
      case 1:
        // a colonnade round a court with a round temple in it
        _box(canvas, o, 0.36, 0.3, 2.5, _lime);
        final back = _Iso(o.p(0, -0.22), o.s);
        _box(canvas, back, 0.32, 0.05, 13, _mud, z0: 2.5);
        _gable(canvas, back, 0.32, 0.06, 15.5, 4, _terracotta, _mud, over: 0.02);
        final left = _Iso(o.p(-0.3, 0.02), o.s);
        _box(canvas, left, 0.045, 0.22, 11, _mud, z0: 2.5);
        _gableY(canvas, left, 0.06, 0.22, 13.5, 3, _terracotta, _mud, over: 0.01);
        final round = _Iso(o.p(0.04, 0.02), o.s);
        _drum(canvas, round, 0.11, 0.11, 2.5, 14, _mud);
        for (var i = 0; i < 7; i++) {
          final a = math.pi * (-0.2 + i * 0.2);
          _stroke(canvas, round.p(0.16 * math.cos(a), 0.16 * math.sin(a), 2.5), round.p(0.16 * math.cos(a), 0.16 * math.sin(a), 17),
              const Color(0xFFF1E7CC), 2);
        }
        _drum(canvas, round, 0.18, 0.18, 17, 19, _lime);
        _cone(canvas, round, 0.18, 19, 10, _terracotta);
        _flag(canvas, round.p(0, 0, 29), owner, t, height: 8);
        return 40;
      case 2:
        // a college: four low wings round a green court, a gate tower in front
        void wing(double x, double y, double ax, double ay, {bool along = true}) {
          final w = _Iso(o.p(x, y), o.s);
          _box(canvas, w, ax, ay, 10, _rubble);
          _courses(canvas, w, ax, ay, 10);
          if (along) {
            for (final u in _EraKit._spread(ax, 4)) {
              _arch(canvas, _front(w, ay), u, 0.022, 0, 7, _opening);
            }
            _gable(canvas, w, ax, ay, 10, 7, _shingle, _rubble, over: 0.015);
          } else {
            _gableY(canvas, w, ax, ay, 10, 7, _shingle, _rubble, over: 0.015);
          }
        }

        _fill(canvas, [o.p(-0.34, -0.3), o.p(0.34, -0.3), o.p(0.34, 0.3), o.p(-0.34, 0.3)], const Color(0xFF9A9484));
        _fill(canvas, [o.p(-0.22, -0.18, 0.5), o.p(0.22, -0.18, 0.5), o.p(0.22, 0.18, 0.5), o.p(-0.22, 0.18, 0.5)],
            const Color(0xFF66803F));
        wing(0, -0.27, 0.33, 0.065);
        wing(-0.29, 0, 0.065, 0.2, along: false);
        _stroke(canvas, o.p(-0.22, 0, 1), o.p(0.22, 0, 1), const Color(0xFFB9B09C), 2);
        _stroke(canvas, o.p(0, -0.18, 1), o.p(0, 0.18, 1), const Color(0xFFB9B09C), 2);
        wing(0.29, 0, 0.065, 0.2, along: false);
        wing(-0.21, 0.27, 0.13, 0.055);
        wing(0.23, 0.27, 0.11, 0.055);
        final gate = _Iso(o.p(0.01, 0.28), o.s);
        _box(canvas, gate, 0.085, 0.07, 24, _rubble);
        _courses(canvas, gate, 0.085, 0.07, 24);
        _arch(canvas, _front(gate, 0.07), 0, 0.045, 0, 11, _beam);
        _arch(canvas, _front(gate, 0.07), 0, 0.025, 15, 6, _opening);
        _crenels(canvas, gate, 0.095, 0.08, 24, ModelPainter._stoneDark, n: 2);
        _hip(canvas, gate, 0.07, 0.055, 25, 13, _spire, over: 0);
        _flag(canvas, gate.p(0, 0, 38), owner, t, height: 8);
        return 48;
      case 3:
        _box(canvas, o, 0.33, 0.22, 17, _render);
        _framedRows(canvas, o, 0.33, 0.22, 17);
        _arch(canvas, _front(o, 0.222), 0, 0.045, 0, 10, _beam);
        _box(canvas, o, 0.35, 0.24, 2, _quoin, z0: 17);
        _mansard(canvas, o, 0.33, 0.22, 19, _slate, rise: 6);
        _drum(canvas, o, 0.12, 0.12, 24, 33, _render);
        for (var i = 0; i < 5; i++) {
          final a = math.pi * (i * 0.22 - 0.2);
          _stroke(canvas, o.p(0.12 * math.cos(a), 0.12 * math.sin(a), 25), o.p(0.12 * math.cos(a), 0.12 * math.sin(a), 32), _quoin, 1.4);
        }
        final c = o.p(0, 0, 33);
        _dome(canvas, c, 11 * o.s, _copper);
        _flag(canvas, c.translate(0, -11 * o.s - 6), owner, t, height: 9);
        return 56;
      case 4:
        _box(canvas, o, 0.34, 0.2, 18, _brick);
        _works(canvas, o, 0.34, 0.2, 18);
        _box(canvas, o, 0.355, 0.215, 1.8, const Color(0xFFC2A586), z0: 18);
        _gable(canvas, o, 0.34, 0.2, 19.8, 8, _sooty, _brick);
        for (final x in const [-0.27, 0.27]) {
          final gable = _Iso(o.p(x, 0.1), o.s);
          _box(canvas, gable, 0.075, 0.11, 22, _brick);
          _arch(canvas, _front(gable, 0.11), 0, 0.03, 5, 13, const Color(0xFF2D3438));
          _gableY(canvas, gable, 0.075, 0.11, 22, 9, _sooty, _brick, over: 0.01);
        }
        _box(canvas, o, 0.08, 0.08, 16, _brick, z0: 24);
        _clock(canvas, o.p(0, 0.082, 35), o.s);
        _box(canvas, o, 0.095, 0.095, 2, const Color(0xFFC2A586), z0: 40);
        _dome(canvas, o.p(0, 0, 43), 8 * o.s, _iron);
        _flag(canvas, o.p(0, 0, 43).translate(0, -8 * o.s - 6), owner, t, height: 8);
        return 66;
      case 5:
        // a low wing of seminar rooms and a slab tower
        final tower = _Iso(o.p(-0.14, -0.1), o.s);
        _box(canvas, tower, 0.17, 0.08, 40, _concrete);
        _ribbons(canvas, tower, 0.17, 0.08, 38, z0: 1, floors: 6);
        _flatRoof(canvas, tower, 0.17, 0.08, 40, _concrete);
        _flag(canvas, tower.p(-0.1, 0, 42), owner, t, height: 12);
        final wing = _Iso(o.p(0.06, 0.14), o.s);
        _box(canvas, wing, 0.3, 0.11, 10, _concreteDark);
        _ribbons(canvas, wing, 0.3, 0.11, 10, floors: 1);
        _flatRoof(canvas, wing, 0.3, 0.11, 10, _concrete);
        final hall = _Iso(o.p(0.22, -0.1), o.s);
        _drum(canvas, hall, 0.11, 0.11, 0, 9, _concrete, top: _concreteDark);
        return 56;
      default:
        _glassBody(canvas, o, 0.34, 0.24, 10);
        _box(canvas, o, 0.36, 0.26, 2, _composite, z0: 10);
        _solar(canvas, o, -0.33, -0.16, -0.22, 0.2, 13, 17);
        _solar(canvas, o, 0.17, 0.33, -0.22, 0.2, 13, 17);
        _drum(canvas, o, 0.13, 0.11, 12, 30, _composite);
        _glow(canvas, o.p(0.085, 0.085, 14), o.p(0.075, 0.075, 28), 1);
        final c = o.p(0, 0, 40);
        _dot(canvas, c, 13 * o.s, const Color(0xFF6D8796));
        _dot(canvas, c.translate(-3 * o.s, -3 * o.s), 8 * o.s, const Color(0xFF8AA3AE));
        if (_fine) {
          _line
            ..color = const Color(0xB3E4E6E3)
            ..strokeWidth = 0.6;
          for (final w in const [8.0, 18.0]) {
            canvas.drawOval(Rect.fromCenter(center: c, width: w * o.s, height: 26 * o.s), _line);
          }
          canvas.drawOval(Rect.fromCenter(center: c, width: 26 * o.s, height: 9 * o.s), _line);
        }
        _glow(canvas, c.translate(-13 * o.s, 0), c.translate(13 * o.s, 0));
        _flag(canvas, c.translate(0, -13 * o.s), owner, t, height: 9);
        return 64;
    }
  }

  double _greatLibrary(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.36, 0.28, 24);
    switch (e) {
      case 1:
        _box(canvas, o, 0.4, 0.32, 3, _lime);
        _box(canvas, o, 0.36, 0.28, 3, _lime, z0: 3);
        _box(canvas, o, 0.26, 0.18, 17, _mud, z0: 6);
        _panel(canvas, _front(o, 0.18), -0.05, 0.05, 6, 17, _opening);
        _columns(canvas, _front(o, 0.25), 0.32, 7, 6, 23, const Color(0xFFF7F0DE), w: 2.3);
        _columns(canvas, _side(o, 0.32), 0.24, 5, 6, 23, const Color(0xFFDDD4BC), w: 2.3);
        _box(canvas, o, 0.34, 0.27, 3, _lime, z0: 23);
        _gableY(canvas, o, 0.33, 0.26, 26, 10, _terracotta, _lime, over: 0.02);
        _dot(canvas, o.p(0, 0.285, 29), 2.6 * o.s, _copper);
        _flag(canvas, o.p(0, 0, 36), owner, t, height: 10);
        return 48;
      case 2:
        // a great hall of pointed windows between two spires
        _box(canvas, o, 0.28, 0.2, 22, _rubble);
        _courses(canvas, o, 0.28, 0.2, 22);
        for (final (f, half) in _faces(o, 0.28, 0.2)) {
          for (final u in _EraKit._spread(half, half > 0.24 ? 3 : 1)) {
            _arch(canvas, f, u, 0.03, 6, 13, const Color(0xFF3A5058));
          }
        }
        _arch(canvas, _front(o, 0.202), 0, 0.05, 0, 9, _beam);
        _gableY(canvas, o, 0.28, 0.2, 22, 18, _shingle, _rubble, over: 0.015);
        _dot(canvas, o.p(0, 0.202, 29), 3.4 * o.s, const Color(0xFF3A5058));
        for (final x in const [-0.3, 0.3]) {
          final s = _Iso(o.p(x, 0.18), o.s);
          _box(canvas, s, 0.065, 0.065, 30, _rubble);
          _arch(canvas, _front(s, 0.065), 0, 0.022, 20, 7, _opening);
          _hip(canvas, s, 0.065, 0.065, 30, 20, _spire, over: 0.01);
          if (x > 0) _flag(canvas, s.p(0, 0, 50), owner, t, height: 8);
        }
        return 58;
      case 3:
        for (final x in const [-0.26, 0.26]) {
          final wing = _Iso(o.p(x, -0.02), o.s);
          _box(canvas, wing, 0.13, 0.2, 18, _render);
          _framedRows(canvas, wing, 0.13, 0.2, 18);
          _box(canvas, wing, 0.145, 0.215, 1.8, _quoin, z0: 18);
          _mansard(canvas, wing, 0.13, 0.2, 19.8, _slate, rise: 7);
          if (x < 0) {
            _box(canvas, o, 0.15, 0.22, 24, _render);
            _framedRows(canvas, o, 0.15, 0.22, 24);
            _columns(canvas, _front(o, 0.235), 0.13, 4, 0, 22, const Color(0xFFF7F0DE), w: 2);
            _arch(canvas, _front(o, 0.228), 0, 0.045, 0, 11, _beam);
            _box(canvas, o, 0.17, 0.24, 2.5, _quoin, z0: 24);
          }
        }
        _drum(canvas, o, 0.12, 0.12, 26.5, 34, _render);
        final c = o.p(0, 0, 34);
        _dome(canvas, c, 13 * o.s, _copper);
        _flag(canvas, c.translate(0, -13 * o.s - 6), owner, t, height: 10);
        return 64;
      case 4:
        _box(canvas, o, 0.36, 0.27, 18, _brick);
        _works(canvas, o, 0.36, 0.27, 18);
        _box(canvas, o, 0.375, 0.285, 2, const Color(0xFFC2A586), z0: 18);
        _flatRoof(canvas, o, 0.35, 0.26, 20, _brickDark, floor: _sooty);
        _drum(canvas, o, 0.2, 0.2, 22, 28, _brick);
        final c = o.p(0, 0, 28);
        _dome(canvas, c, 20 * o.s, _iron);
        if (_fine) {
          for (final k in const [-0.75, -0.35, 0.0, 0.35, 0.75]) {
            _stroke(canvas, c.translate(k * 19 * o.s, -2), c.translate(k * 6 * o.s, -20 * o.s), const Color(0xFFC2A586), 1);
          }
        }
        for (final x in const [-0.3, 0.3]) {
          _box(canvas, _Iso(o.p(x, 0.2), o.s), 0.05, 0.05, 12, _brick, z0: 20);
          _hip(canvas, _Iso(o.p(x, 0.2), o.s), 0.05, 0.05, 32, 9, _iron, over: 0.008);
        }
        _flag(canvas, c.translate(0, -20 * o.s - 6), owner, t, height: 9);
        return 64;
      case 5:
        _box(canvas, o, 0.4, 0.32, 3, _concreteDark);
        _box(canvas, o, 0.28, 0.2, 20, _band, z0: 3);
        _columns(canvas, _front(o, 0.27), 0.34, 9, 3, 23, _concrete, w: 1.6);
        _columns(canvas, _side(o, 0.34), 0.26, 7, 3, 23, _concreteDark, w: 1.6);
        _box(canvas, o, 0.37, 0.29, 7, _concrete, z0: 23);
        _flatRoof(canvas, o, 0.37, 0.29, 30, _concrete);
        _box(canvas, o, 0.2, 0.15, 8, _concreteDark, z0: 31.8);
        _ribbons(canvas, o, 0.2, 0.15, 8, z0: 31.8, floors: 1);
        _flatRoof(canvas, o, 0.2, 0.15, 39.8, _concrete);
        _flag(canvas, o.p(0, 0, 41.6), owner, t, height: 10);
        return 54;
      default:
        // a pyramid of glass on a pale base
        _box(canvas, o, 0.4, 0.32, 4, _composite);
        _glow(canvas, o.p(-0.4, 0.32, 2), o.p(0.4, 0.32, 2));
        final apex = o.p(0, 0, 46);
        final l = o.p(-0.32, 0.26, 4), f = o.p(0.32, 0.26, 4), r = o.p(0.32, -0.26, 4);
        _fill(canvas, [l, f, apex], _glassBlue);
        _fill(canvas, [f, r, apex], const Color(0xFF52697A));
        if (_fine) {
          final grid = Path();
          for (var i = 1; i < 5; i++) {
            final k = i / 5;
            _segment(grid, Offset.lerp(l, apex, k)!, Offset.lerp(f, apex, k)!);
            _segment(grid, Offset.lerp(f, apex, k)!, Offset.lerp(r, apex, k)!);
            _segment(grid, Offset.lerp(l, f, k)!, apex);
          }
          _lines(canvas, grid, const Color(0x73E4E6E3), 0.5);
        }
        _stroke(canvas, l, apex, _composite, 1.4);
        _glow(canvas, f, apex, 1.4);
        _stroke(canvas, r, apex, _composite, 1.4);
        _panel(canvas, _front(o, 0.262), -0.05, 0.05, 4, 11, _lamp);
        _flag(canvas, apex, owner, t, height: 10);
        return 58;
    }
  }

  /// Stalls with striped awnings, at the places [at].
  void _stalls(Canvas canvas, _Iso o, Color owner, List<(double, double, Color)> at) {
    for (final (x, y, c) in at) {
      final s = _Iso(o.p(x, y), o.s);
      _groundShadow(canvas, s, 0.12, 0.1, 8);
      _box(canvas, s, 0.11, 0.09, 4, ModelPainter._wood);
      for (final (px, py) in const [(-0.11, 0.09), (0.11, 0.09), (0.11, -0.09)]) {
        _stroke(canvas, s.p(px, py, 4), s.p(px, py, 9), ModelPainter._shade(ModelPainter._wood, 0.7), 0.8);
      }
      for (var k = 0; k < 4; k++) {
        final x0 = -0.13 + k * 0.065, x1 = x0 + 0.065;
        _fill(canvas, [s.p(x0, -0.11, 11), s.p(x1, -0.11, 11), s.p(x1, 0.12, 8), s.p(x0, 0.12, 8)],
            k.isEven ? c : const Color(0xFFD6CDB8));
      }
      _dot(canvas, s.p(0, 0.09, 5), 1.2 * o.s, const Color(0xFFB98A45));
    }
  }

  /// A market opens in era III.
  double _marketOf(Canvas canvas, _Iso o, int e, Color owner, double t) {
    switch (e) {
      case 3:
        // an arcaded market hall with a hipped copper roof
        final hall = _Iso(o.p(-0.04, -0.16), o.s);
        _groundShadow(canvas, hall, 0.34, 0.16, 16);
        _box(canvas, hall, 0.34, 0.15, 13, _render);
        for (final (f, half) in _faces(hall, 0.34, 0.15)) {
          for (final u in _EraKit._spread(half, (half * 14).round())) {
            _arch(canvas, f, u, 0.04, 0, 10, const Color(0xFF4C4034));
          }
        }
        _box(canvas, hall, 0.36, 0.17, 1.8, _quoin, z0: 13);
        _mansard(canvas, hall, 0.34, 0.15, 14.8, _slate, rise: 8);
        _flag(canvas, hall.p(0, 0, 26), owner, t, height: 9);
        _stalls(canvas, o, owner, [(-0.24, 0.2, const Color(0xFF95564A)), (0.04, 0.24, ModelPainter._shade(owner, 0.75)), (0.3, 0.16, const Color(0xFF5E7283))]);
        return 36;
      case 4:
        // a hall of iron and glass under round roofs, stalls before it
        final whole = o;
        final o4 = _Iso(o.p(-0.02, -0.12), o.s);
        {
        final o = o4;
        _groundShadow(canvas, o, 0.36, 0.2, 18);
        _box(canvas, o, 0.34, 0.2, 10, _brick);
        _works(canvas, o, 0.34, 0.2, 10, floors: 1);
        for (final x in const [-0.18, 0.18]) {
          const n = 6;
          Offset arc(double y, int i) {
            final a = math.pi * i / n;
            return o.p(x - 0.18 * math.cos(a), y, 10 + 13 * math.sin(a));
          }

          for (var i = 0; i < n; i++) {
            _fill(canvas, [arc(-0.2, i), arc(-0.2, i + 1), arc(0.2, i + 1), arc(0.2, i)],
                ModelPainter._shade(_sooty, 1.25 - i * 0.09));
            _stroke(canvas, arc(-0.2, i), arc(0.2, i), _iron, 0.7);
          }
          final end = [for (var i = 0; i <= n; i++) arc(0.202, i)];
          _fill(canvas, end, const Color(0xFF8E9EA2));
          if (_fine) {
            for (var i = 1; i < n; i++) {
              _stroke(canvas, o.p(x, 0.203, 10), end[i], _iron, 0.6);
            }
          }
          _lines(canvas, Path()..addPolygon(end, false), _iron, 1.4);
        }
        _stroke(canvas, o.p(0, 0, 18), o.p(0, 0, 28), _iron, 1);
        _flag(canvas, o.p(0, 0, 28), owner, t, height: 8);
        }
        _stalls(canvas, whole, owner, [(-0.27, 0.25, const Color(0xFF95564A)), (0.0, 0.3, ModelPainter._shade(owner, 0.75)), (0.28, 0.22, const Color(0xFF5E7283))]);
        return 40;
      case 5:
        // a flat shopping hall with a long canopy and its car park
        _fill(canvas, [o.p(-0.42, 0.06), o.p(0.42, 0.06), o.p(0.42, 0.4), o.p(-0.42, 0.4)], const Color(0xFF65686A));
        final hall = _Iso(o.p(0, -0.14), o.s);
        _groundShadow(canvas, hall, 0.4, 0.2, 14);
        _box(canvas, hall, 0.4, 0.18, 12, _concrete);
        _panel(canvas, _front(hall, 0.18), -0.34, 0.34, 1, 7, const Color(0xFF6E8792));
        _panel(canvas, _front(hall, 0.182), -0.2, 0.2, 8.5, 11, ModelPainter._shade(owner, 0.8));
        _flatRoof(canvas, hall, 0.4, 0.18, 12, _concrete, floor: const Color(0xFF6F7071));
        _box(canvas, _Iso(hall.p(-0.18, -0.02), o.s), 0.08, 0.06, 4, _concreteDark, z0: 13.8);
        _fill(canvas, [o.p(-0.4, 0.04, 8), o.p(0.4, 0.04, 8), o.p(0.4, 0.13, 7), o.p(-0.4, 0.13, 7)], _concreteDark);
        _stalls(canvas, o, owner, [(-0.24, 0.24, const Color(0xFF95564A)), (0.04, 0.28, ModelPainter._shade(owner, 0.75))]);
        for (var i = 0; i < 2; i++) {
          final car = _Iso(o.p(0.27 + i * 0.12, 0.24), o.s);
          _box(canvas, car, 0.035, 0.07, 3, i == 0 ? const Color(0xFF52667A) : const Color(0xFFB9BBB6), z0: 1);
          _box(canvas, car, 0.028, 0.035, 2, _band, z0: 4);
        }
        _flag(canvas, hall.p(0.36, -0.1, 14), owner, t, height: 12);
        return 30;
      default:
        // stalls under a wide tented canopy of pale composite
        _groundShadow(canvas, o, 0.34, 0.34, 10);
        _drum(canvas, o, 0.42, 0.42, 0, 1.6, _composite);
        _stalls(canvas, o, owner, [(-0.22, 0.1, const Color(0xFF5E7C86)), (0.1, -0.22, ModelPainter._shade(owner, 0.75))]);
        _stroke(canvas, o.p(0, 0), o.p(0, 0, 24), _composite, 2.4);
        final apex = o.p(0, 0, 34);
        const pts = [(-0.3, 0.02, 20.0), (-0.06, 0.3, 16.0), (0.3, 0.06, 20.0), (0.06, -0.3, 16.0)];
        final rim = [for (final (x, y, z) in pts) o.p(x, y, z)];
        _fill(canvas, [rim[3], rim[0], apex], ModelPainter._shade(_composite, 0.92));
        _fill(canvas, [rim[2], rim[3], apex], ModelPainter._shade(_composite, 0.8));
        _fill(canvas, [rim[0], rim[1], apex], _composite);
        _fill(canvas, [rim[1], rim[2], apex], ModelPainter._shade(_composite, 0.72));
        for (final i in const [0, 1, 2]) {
          _glow(canvas, rim[i], rim[(i + 1) % 4]);
          _stroke(canvas, o.p(pts[i].$1, pts[i].$2), rim[i], _concreteDark, 1);
        }
        _flag(canvas, apex, owner, t, height: 9);
        return 46;
    }
  }

  double _arena(Canvas canvas, _Iso o, int e, Color owner, double t) {
    _groundShadow(canvas, o, 0.42, 0.42, 14);
    const n = 24;
    Offset at(double r, int i, double z) => o.p(r * math.cos(i / n * 2 * math.pi), r * math.sin(i / n * 2 * math.pi), z);
    List<Offset> ring(double r, double z) => [for (var i = 0; i < n; i++) at(r, i, z)];
    void wall(double r, double z0, double z1, Color c, {int from = 0, int to = n}) {
      for (var i = from; i < to; i++) {
        _fill(canvas, [at(r, i, z0), at(r, i + 1, z0), at(r, i + 1, z1), at(r, i, z1)],
            ModelPainter._shade(c, 0.8 + 0.2 * math.sin(i / n * 2 * math.pi)));
      }
    }

    // The half of the wall that is seen reaches from -45° to 135°.
    void arches(double z, double h, Color c) {
      for (var i = -3; i < 9; i++) {
        _fill(canvas, [at(0.422, i, z), at(0.422, i, z + h), at(0.422, i, z + h + 1.2), at(0.422, i, z + h)], c);
        _stroke(canvas, at(0.422, i, z), at(0.422, i, z + h), c, 2.4 * o.s);
      }
    }

    void bowl(double h, Color seats, Color sand) {
      _fill(canvas, ring(0.42, h), ModelPainter._shade(seats, 1.1));
      _fill(canvas, ring(0.37, h - 2), ModelPainter._shade(seats, 0.72));
      _fill(canvas, ring(0.3, h - 6), ModelPainter._shade(seats, 0.92));
      _fill(canvas, ring(0.23, h - 9), ModelPainter._shade(seats, 0.7));
      _fill(canvas, ring(0.18, 3), sand);
    }

    const sand = Color(0xFFBCA676);
    const grass = Color(0xFF6F8652);
    switch (e) {
      case 1:
        wall(0.42, 0, 15, _lime);
        bowl(15, _lime, sand);
        arches(1, 4, const Color(0xFF4A3A2A));
        arches(8, 4, const Color(0xFF4A3A2A));
        wall(0.424, 6.4, 7.6, const Color(0xFFEFE4C6), from: -3, to: 9);
        _flag(canvas, o.p(0.3, -0.3, 15), owner, t, height: 10);
        return 28;
      case 2:
        // a tilting ground: a palisade, wooden stands and pointed tents
        _fill(canvas, ring(0.42, 0.5), const Color(0xFFA89466));
        _stroke(canvas, o.p(-0.2, 0.08, 2), o.p(0.24, 0.08, 2), _beam, 2);
        for (final (x, y) in const [(-0.04, -0.3), (-0.3, -0.04)]) {
          final stand = _Iso(o.p(x, y), o.s);
          final along = x > y;
          final sx = along ? 0.2 : 0.07, sy = along ? 0.07 : 0.2;
          _box(canvas, stand, sx, sy, 8, ModelPainter._wood);
          if (along) {
            _gable(canvas, stand, sx, sy, 13, 8, _thatch, _timberWall, over: 0.02);
          } else {
            _gableY(canvas, stand, sx, sy, 13, 8, _thatch, _timberWall, over: 0.02);
          }
          for (final k in const [-0.85, 0.0, 0.85]) {
            final p = along ? (sx * k, sy) : (sx, sy * k);
            _stroke(canvas, stand.p(p.$1, p.$2, 8), stand.p(p.$1, p.$2, 13), _beam, 1);
          }
        }
        for (final (x, y, c) in [(0.28, -0.14, ModelPainter._shade(owner, 0.85)), (-0.14, 0.28, const Color(0xFFCFC4A8))]) {
          final tent = _Iso(o.p(x, y), o.s);
          _drum(canvas, tent, 0.085, 0.085, 0, 6, c);
          _cone(canvas, tent, 0.1, 6, 12, c);
          _flag(canvas, tent.p(0, 0, 18), owner, t, height: 6);
        }
        for (var i = -3; i < 9; i++) {
          _stroke(canvas, at(0.43, i, 0), at(0.43, i, 5), _beam, 1.6);
          _stroke(canvas, at(0.43, i, 3.5), at(0.43, i + 1, 3.5), ModelPainter._wood, 1.2);
        }
        return 36;
      case 3:
        // a closed round house with a roofed gallery
        wall(0.42, 0, 17, _render);
        bowl(17, ModelPainter._wood, sand);
        for (var i = -3; i < 9; i++) {
          _stroke(canvas, at(0.424, i, 3), at(0.424, i, 8), const Color(0xFF34424C), 2 * o.s);
          _stroke(canvas, at(0.424, i, 11), at(0.424, i, 15), const Color(0xFF34424C), 2 * o.s);
        }
        wall(0.425, 9.2, 10.4, _quoin, from: -3, to: 9);
        for (var i = 0; i < n; i++) {
          final back = math.sin((i + 0.5) / n * 2 * math.pi) + math.cos((i + 0.5) / n * 2 * math.pi) < 0;
          _fill(canvas, [at(0.45, i, 17), at(0.45, i + 1, 17), at(0.3, i + 1, 23), at(0.3, i, 23)],
              ModelPainter._shade(_slate, back ? 0.75 : 1.05));
        }
        _fill(canvas, ring(0.3, 23), ModelPainter._shade(_slate, 0.55));
        _fill(canvas, ring(0.22, 23), sand);
        _flag(canvas, at(0.38, 21, 20), owner, t, height: 11);
        return 34;
      case 4:
        // a brick ground with a pitch and iron-roofed stands
        wall(0.42, 0, 11, _brick);
        bowl(11, const Color(0xFF8B7B6C), grass);
        arches(1, 5, const Color(0xFF2D2A2A));
        for (var i = 11; i < 20; i++) {
          _stroke(canvas, at(0.4, i, 11), at(0.4, i, 22), _iron, 1);
        }
        for (var i = 11; i < 19; i++) {
          _fill(canvas, [at(0.46, i, 21), at(0.46, i + 1, 21), at(0.3, i + 1, 24), at(0.3, i, 24)],
              ModelPainter._shade(_sooty, i.isEven ? 1.05 : 0.9));
          _stroke(canvas, at(0.3, i, 24), at(0.3, i + 1, 24), const Color(0xFFC2A586), 1.2);
        }
        _flag(canvas, at(0.38, 21, 11), owner, t, height: 14);
        return 34;
      case 5:
        // a concrete bowl with four floodlight masts
        void mast(int i) {
          final foot = at(0.45, i, 0), head = at(0.45, i, 34);
          _stroke(canvas, foot, head, _iron, 1.4);
          _fill(canvas, [head.translate(-4, -4), head.translate(4, -4), head.translate(4, 1), head.translate(-4, 1)], _concreteDark);
          if (_fine) {
            for (final dx in const [-2.4, 0.0, 2.4]) {
              _dot(canvas, head.translate(dx, -1.5), 0.9, const Color(0xFFF4EFD8));
            }
          }
        }

        mast(15);
        wall(0.42, 0, 13, _concrete);
        bowl(13, _concrete, grass);
        _lines(canvas, Path()..addPolygon(ring(0.12, 3), true), const Color(0x99FFFFFF), 0.6);
        wall(0.424, 7, 9, _band, from: -3, to: 9);
        for (var i = -3; i < 9; i += 2) {
          _stroke(canvas, at(0.43, i, 0), at(0.45, i, 14), _concreteDark, 1.6);
        }
        mast(9);
        mast(21);
        mast(3);
        _flag(canvas, at(0.4, 18, 13), owner, t, height: 10);
        return 40;
      default:
        // a bowl wrapped in glass under a floating ring roof
        wall(0.42, 0, 13, _glassBlue);
        bowl(13, _composite, grass);
        wall(0.424, 0, 2, _composite, from: -3, to: 9);
        for (var i = -3; i < 9; i++) {
          _stroke(canvas, at(0.424, i, 2), at(0.424, i + 1, 13), const Color(0x99E4E6E3), 0.8);
        }
        for (var i = -2; i < n; i += 4) {
          _stroke(canvas, at(0.43, i, 12), at(0.45, i, 21), _composite, 1.2);
        }
        for (var i = 0; i < n; i++) {
          final back = math.sin((i + 0.5) / n * 2 * math.pi) + math.cos((i + 0.5) / n * 2 * math.pi) < 0;
          _fill(canvas, [at(0.48, i, 20), at(0.48, i + 1, 20), at(0.33, i + 1, 24), at(0.33, i, 24)],
              ModelPainter._shade(_composite, back ? 0.82 : 1));
          _glow(canvas, at(0.33, i, 24), at(0.33, i + 1, 24), 0.9);
        }
        final span = [
          for (var i = 0; i <= 12; i++)
            o.p(-0.4 * math.cos(i / 12 * math.pi), 0.4 * math.cos(i / 12 * math.pi), 20 + 30 * math.sin(i / 12 * math.pi))
        ];
        _lines(canvas, Path()..addPolygon(span, false), _composite, 2.8);
        _lines(canvas, Path()..addPolygon([for (final p in span) p.translate(0, 2.2)], false), _lamp, 0.9);
        for (final i in const [3, 6, 9]) {
          _stroke(canvas, span[i], span[i].translate(0, 30 * math.sin(i / 12 * math.pi) - 2), _concreteDark, 0.6);
        }
        _flag(canvas, at(0.4, 21, 22), owner, t, height: 10);
        return 52;
    }
  }
}
