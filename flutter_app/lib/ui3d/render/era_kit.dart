part of 'models.dart';

/// A face of a box that is seen: the point at [u] along it, [z] up.
typedef _Face = Offset Function(double u, double z);

// The colours of the eras, muted like the rest of the map.
// I
const Color _lime = Color(0xFFD9C79F);
const Color _mud = Color(0xFFB59A72);
const Color _terracotta = Color(0xFFA5603F);
// II
const Color _rubble = Color(0xFF8E897F);
const Color _timberWall = Color(0xFFCFC0A0);
const Color _beam = Color(0xFF4E3A2A);
const Color _thatch = Color(0xFF9C8550);
const Color _shingle = Color(0xFF735537);
const Color _spire = Color(0xFF45494F);
const Color _slate = Color(0xFF526270);
// III
const Color _render = Color(0xFFDCCFAE);
const Color _quoin = Color(0xFFB5ADA0);
const Color _copper = Color(0xFF5F7E72);
// IV
const Color _brick = Color(0xFF87493B);
const Color _brickDark = Color(0xFF693A31);
const Color _iron = Color(0xFF43474B);
const Color _sooty = Color(0xFF4A4A4E);
// V
const Color _concrete = Color(0xFFBDBAB1);
const Color _concreteDark = Color(0xFF98968F);
const Color _band = Color(0xFF34414A);
// VI
const Color _glassBlue = Color(0xFF6D8796);
const Color _composite = Color(0xFFD2D6D4);
const Color _solarCell = Color(0xFF2C3C55);
const Color _lamp = Color(0xFFBFE3D2);

const Color _opening = Color(0xFF2B2622);

/// What the six eras are built of (see [BuildingEras]): materials, roofs,
/// windows and the plain house or hall of each era. Every era has its own
/// shape of roof, kind of wall and window, so that it shows at a glance and not
/// only by colour: I flat terracotta roofs and columns, II steep roofs over
/// stone and timber, III hipped roofs over rows of framed windows, IV saw-tooth
/// roofs, brick and chimneys, V flat concrete with bands of glass, VI glass,
/// pale composite and solar panels.
extension _EraKit on ModelPainter {
  // Faces and openings ---------------------------------------------------------

  _Face _front(_Iso o, double ay) => (u, z) => o.p(u, ay + 0.002, z);
  _Face _side(_Iso o, double ax) => (u, z) => o.p(ax + 0.002, u, z);

  void _panel(Canvas canvas, _Face f, double u0, double u1, double z0, double z1, Color c) =>
      _fill(canvas, [f(u0, z0), f(u1, z0), f(u1, z1), f(u0, z1)], c);

  /// An opening with a round top, [half] wide to each side of [u].
  void _arch(Canvas canvas, _Face f, double u, double half, double z0, double h, Color c) => _fill(canvas, [
        f(u - half, z0),
        f(u + half, z0),
        f(u + half, z0 + h * 0.6),
        f(u + half * 0.7, z0 + h * 0.88),
        f(u, z0 + h),
        f(u - half * 0.7, z0 + h * 0.88),
        f(u - half, z0 + h * 0.6),
      ], c);

  /// Places spread over [-a, a].
  static Iterable<double> _spread(double a, int n) sync* {
    for (var i = 0; i < n; i++) {
      yield -a + 2 * a * (i + 0.5) / n;
    }
  }

  /// Both seen faces, with the half length of each.
  List<(_Face, double)> _faces(_Iso o, double ax, double ay) => [(_front(o, ay), ax), (_side(o, ax), ay)];

  static int _count(double half) => math.max(1, (half / 0.085).round());

  // Roofs and solids -------------------------------------------------------------

  /// A body that narrows from the footprint +-ax0, +-ay0 to +-ax1, +-ay1.
  void _frustum(Canvas canvas, _Iso o, double ax0, double ay0, double ax1, double ay1, double z0, double z1, Color c,
      {Color? top}) {
    _fill(canvas, [o.p(ax0, -ay0, z0), o.p(ax0, ay0, z0), o.p(ax1, ay1, z1), o.p(ax1, -ay1, z1)], ModelPainter._shade(c, 0.72));
    _fill(canvas, [o.p(-ax0, ay0, z0), o.p(ax0, ay0, z0), o.p(ax1, ay1, z1), o.p(-ax1, ay1, z1)], c);
    _fill(canvas, [o.p(-ax1, -ay1, z1), o.p(ax1, -ay1, z1), o.p(ax1, ay1, z1), o.p(-ax1, ay1, z1)],
        top ?? ModelPainter._shade(c, 1.12));
  }

  /// A flat roof with a raised rim.
  void _flatRoof(Canvas canvas, _Iso o, double ax, double ay, double h, Color rim, {Color? floor, double up = 1.8}) {
    _box(canvas, o, ax + 0.015, ay + 0.015, up, rim, z0: h);
    final ix = ax - 0.03, iy = ay - 0.03;
    if (ix > 0 && iy > 0) {
      _fill(canvas, [o.p(-ix, -iy, h + up), o.p(ix, -iy, h + up), o.p(ix, iy, h + up), o.p(-ix, iy, h + up)],
          floor ?? ModelPainter._shade(rim, 0.82));
    }
  }

  /// Saw-tooth roof: [teeth] slopes rising along x, each ending in a row of glass.
  void _sawRoof(Canvas canvas, _Iso o, double ax, double ay, double h, double rise, {int teeth = 3, Color roof = _sooty}) {
    final w = 2 * ax / teeth;
    for (var i = 0; i < teeth; i++) {
      final x0 = -ax + i * w, x1 = x0 + w;
      _fill(canvas, [o.p(x0, -ay, h), o.p(x0, ay, h), o.p(x1, ay, h + rise), o.p(x1, -ay, h + rise)], roof);
      _fill(canvas, [o.p(x1, -ay, h), o.p(x1, ay, h), o.p(x1, ay, h + rise), o.p(x1, -ay, h + rise)],
          const Color(0xFF8FA3AB));
      _fill(canvas, [o.p(x0, ay, h), o.p(x1, ay, h), o.p(x1, ay, h + rise)], _brickDark);
      _stroke(canvas, o.p(x1, -ay, h + rise), o.p(x1, ay, h + rise), _iron, 0.9);
    }
  }

  /// A mansard: a steep lower slope and a flat hipped top.
  void _mansard(Canvas canvas, _Iso o, double ax, double ay, double h, Color roof, {double rise = 7}) {
    _frustum(canvas, o, ax + 0.025, ay + 0.025, ax * 0.72, ay * 0.62, h, h + rise, roof);
    _hip(canvas, o, ax * 0.72, ay * 0.62, h + rise, rise * 0.4, ModelPainter._shade(roof, 1.08), over: 0);
  }

  /// A dome [r] base pixels wide on [c], with a lantern on top.
  void _dome(Canvas canvas, Offset c, double r, Color color, {bool lantern = true}) {
    final rect = Rect.fromCenter(center: c, width: r * 2, height: r * 2);
    _p
      ..style = PaintingStyle.fill
      ..color = ModelPainter._shade(color, 0.75);
    canvas.drawArc(rect, math.pi, math.pi, true, _p);
    canvas.drawOval(Rect.fromCenter(center: c, width: r * 2, height: r * 0.7), _p);
    _p.color = color;
    canvas.drawArc(Rect.fromLTRB(rect.left, rect.top, rect.right - r * 0.55, rect.bottom), math.pi, math.pi, true, _p);
    if (lantern) {
      _stroke(canvas, c.translate(0, -r), c.translate(0, -r - 4), _quoin, 2.4);
      _stroke(canvas, c.translate(0, -r - 4), c.translate(0, -r - 6), color, 1.6);
    }
  }

  /// Columns on a face, from [z0] to [z1].
  void _columns(Canvas canvas, _Face f, double half, int n, double z0, double z1, Color c, {double w = 1.8}) {
    for (final u in _spread(half, n)) {
      _stroke(canvas, f(u, z0), f(u, z1), c, w);
      _stroke(canvas, f(u - 0.022, z1), f(u + 0.022, z1), c, 1.1);
    }
  }

  /// A chimney stack with a band and a little smoke.
  void _chimney(Canvas canvas, _Iso o, double x, double y, double z0, double h,
      {double r = 0.045, Color c = _brickDark, bool smoke = true}) {
    final at = _Iso(o.p(x, y), o.s);
    _frustum(canvas, at, r, r, r * 0.75, r * 0.75, z0, z0 + h, c, top: _opening);
    _box(canvas, at, r * 0.95, r * 0.95, 1.6, _iron, z0: z0 + h - 3);
    if (!smoke) return;
    final m = at.p(0, 0, z0 + h);
    for (var i = 0; i < 3; i++) {
      _dot(canvas, m.translate((2.5 + i * 3.6) * o.s, (-3.5 - i * 2.6) * o.s), (2.2 + i * 0.9) * o.s,
          const Color(0x88CFCBC4));
    }
  }

  /// A panel of solar cells rising from its front edge to its back.
  void _solar(Canvas canvas, _Iso o, double x0, double x1, double y0, double y1, double zLow, double zHigh) {
    final a = o.p(x0, y1, zLow), b = o.p(x1, y1, zLow), c = o.p(x1, y0, zHigh), d = o.p(x0, y0, zHigh);
    _fill(canvas, [a, b, c, d], _solarCell);
    final grid = Path();
    for (var i = 1; i < 4; i++) {
      _segment(grid, Offset.lerp(a, b, i / 4)!, Offset.lerp(d, c, i / 4)!);
    }
    _segment(grid, Offset.lerp(a, d, 0.5)!, Offset.lerp(b, c, 0.5)!);
    if (_fine) _lines(canvas, grid, const Color(0x668FA8C8), 0.5);
    _stroke(canvas, d, c, _composite, 1);
  }

  /// A quiet strip of light.
  void _glow(Canvas canvas, Offset a, Offset b, [double w = 1.1]) => _stroke(canvas, a, b, _lamp, w);

  /// A glass body in a pale frame with floor lines and one light strip.
  void _glassBody(Canvas canvas, _Iso o, double ax, double ay, double h, {double z0 = 0, Color glass = _glassBlue}) {
    _box(canvas, o, ax, ay, h, glass, z0: z0, top: _composite);
    for (final (f, half) in _faces(o, ax, ay)) {
      // the pale plinth and the eaves
      _panel(canvas, f, -half, half, z0, z0 + 1.8, _composite);
      _panel(canvas, f, -half, half, z0 + h - 1.6, z0 + h, _composite);
      // a slant of sky on the glass
      _fill(canvas, [f(-half * 0.7, z0 + 1.8), f(-half * 0.2, z0 + 1.8), f(half * 0.35, z0 + h - 1.6), f(-half * 0.15, z0 + h - 1.6)],
          const Color(0x2EFFFFFF));
      if (_fine) {
        final m = Path();
        for (final u in _spread(half, _count(half) + 1)) {
          _segment(m, f(u, z0 + 1.8), f(u, z0 + h - 1.6));
        }
        for (var z = z0 + 6.5; z < z0 + h - 3; z += 5) {
          _segment(m, f(-half, z), f(half, z));
        }
        _lines(canvas, m, const Color(0x80E4E6E3), 0.5);
      }
    }
    _glow(canvas, o.p(-ax, ay, z0 + h - 1.6), o.p(ax, ay, z0 + h - 1.6), 0.8);
  }

  /// Dark bands of window all along both faces, one per floor.
  void _ribbons(Canvas canvas, _Iso o, double ax, double ay, double h, {double z0 = 0, int floors = 2}) {
    final step = h / floors;
    for (var k = 0; k < floors; k++) {
      for (final (f, half) in _faces(o, ax, ay)) {
        final a = z0 + k * step + step * 0.38, b = z0 + k * step + step * 0.82;
        _panel(canvas, f, -half * 0.93, half * 0.93, a, b, _band);
        if (_fine) {
          for (final u in _spread(half * 0.93, _count(half))) {
            _stroke(canvas, f(u, a), f(u, b), _concreteDark, 0.6);
          }
        }
      }
    }
  }

  /// Rows of tall windows in pale frames, set evenly (III).
  void _framedRows(Canvas canvas, _Iso o, double ax, double ay, double h, {double z0 = 0, int floors = 2}) {
    final step = h / floors;
    for (final (f, half) in _faces(o, ax, ay)) {
      final n = _count(half);
      for (var k = 0; k < floors; k++) {
        final a = z0 + k * step + step * 0.24, b = z0 + k * step + step * 0.84;
        for (final u in _spread(half, n)) {
          _panel(canvas, f, u - 0.028, u + 0.028, a - 0.8, b + 0.8, const Color(0xFFF0E9D6));
          _panel(canvas, f, u - 0.017, u + 0.017, a, b, const Color(0xFF34424C));
        }
        if (k > 0 && _fine) _stroke(canvas, f(-half, z0 + k * step), f(half, z0 + k * step), _quoin, 1);
      }
      // stone corners
      for (final u in [-half + 0.015, half - 0.015]) {
        _stroke(canvas, f(u, z0), f(u, z0 + h), _quoin, 1.8);
      }
    }
  }

  /// Big arched windows with iron glazing, row over row (IV).
  void _works(Canvas canvas, _Iso o, double ax, double ay, double h, {double z0 = 0, int floors = 2}) {
    final step = h / floors;
    for (final (f, half) in _faces(o, ax, ay)) {
      for (var k = 0; k < floors; k++) {
        final a = z0 + k * step + step * 0.18;
        for (final u in _spread(half, _count(half))) {
          _arch(canvas, f, u, 0.03, a - 0.7, step * 0.74 + 1.2, const Color(0xFFC2A586));
          _arch(canvas, f, u, 0.022, a, step * 0.72, const Color(0xFF2D3438));
          if (_fine) _stroke(canvas, f(u, a), f(u, a + step * 0.68), const Color(0xFF7E8B91), 0.5);
        }
      }
    }
  }

  /// Small square openings high in the wall (I).
  void _slits(Canvas canvas, _Iso o, double ax, double ay, double z) {
    for (final (f, half) in _faces(o, ax, ay)) {
      for (final u in _spread(half, _count(half))) {
        _panel(canvas, f, u - 0.018, u + 0.018, z, z + 3, _opening);
      }
    }
  }

  /// Dark beams over pale plaster (II).
  void _halfTimber(Canvas canvas, _Iso o, double ax, double ay, double z0, double z1) {
    for (final (f, half) in _faces(o, ax, ay)) {
      _panel(canvas, f, -half, half, z0, z1, f(0, 0).dx <= o.g.dx ? _timberWall : ModelPainter._shade(_timberWall, 0.72));
      final beams = Path();
      final n = _count(half) + 1;
      for (var i = 0; i <= n; i++) {
        final u = -half + 2 * half * i / n;
        _segment(beams, f(u, z0), f(u, z1));
        if (i < n && i.isEven) _segment(beams, f(u, z0), f(u + 2 * half / n, z1));
      }
      _segment(beams, f(-half, z0), f(half, z0));
      _segment(beams, f(-half, z1), f(half, z1));
      _lines(canvas, beams, _beam, 1);
    }
  }

  // The plain building of each era -----------------------------------------------

  /// A house or hall of [era] over +-ax, +-ay with walls [h] high (from
  /// [z0]); returns the height of its roof. [variant] varies the roof between
  /// neighbours, [gableFront] turns a pitched roof to the viewer, [door] and
  /// [windows] may be left out, [chimney] is drawn in the eras that have them.
  double _body(Canvas canvas, _Iso o, int era, double ax, double ay, double h,
      {double z0 = 0, int variant = 0, bool gableFront = false, bool door = true, bool windows = true, bool chimney = true, bool works = false}) {
    final z1 = z0 + h;
    final small = ax < 0.15;
    switch (era) {
      case 1:
        final wall = variant.isOdd ? _mud : _lime;
        // walls that lean in a little
        _frustum(canvas, o, ax + 0.012, ay + 0.012, ax - 0.006, ay - 0.006, z0, z1, wall);
        if (windows) _slits(canvas, o, ax - 0.004, ay - 0.004, z0 + h * 0.62);
        if (door) _panel(canvas, _front(o, ay + 0.004), -0.03, 0.03, z0, z0 + math.min(8, h * 0.7), _opening);
        // a flat-pitched tiled roof
        if (gableFront) {
          _gableY(canvas, o, ax, ay, z1, 4, _terracotta, wall, over: 0.035);
        } else {
          _gable(canvas, o, ax, ay, z1, 4, _terracotta, wall, over: 0.035);
        }
        return z1 + 4;
      case 2:
        final low = h * 0.45;
        _box(canvas, o, ax, ay, low, _rubble, z0: z0);
        _courses(canvas, o, ax, ay, low, z0: z0, step: 2.4);
        _box(canvas, o, ax, ay, h - low, _timberWall, z0: z0 + low);
        _halfTimber(canvas, o, ax, ay, z0 + low, z1);
        if (windows) {
          for (final (f, half) in _faces(o, ax, ay)) {
            for (final u in _spread(half, small ? 1 : 2)) {
              _arch(canvas, f, u, 0.018, z0 + low + 1.2, math.max(3, h - low - 2.4), _opening);
            }
          }
        }
        if (door) _arch(canvas, _front(o, ay), 0, 0.034, z0, math.min(8, h * 0.7), _beam);
        // very steep roofs
        final rise = math.max(10.0, math.min(ay, ax) * 75);
        final roof = variant.isOdd ? _shingle : _thatch;
        if (gableFront) {
          _gableY(canvas, o, ax, ay, z1, rise, roof, _timberWall, over: 0.04);
        } else {
          _gable(canvas, o, ax, ay, z1, rise, roof, _timberWall, over: 0.04);
        }
        return z1 + rise;
      case 3:
        final wall = variant.isOdd ? const Color(0xFFCBA98A) : _render;
        _box(canvas, o, ax, ay, h, wall, z0: z0);
        if (windows) {
          _framedRows(canvas, o, ax, ay, h, z0: z0, floors: h > 9 ? 2 : 1);
        }
        if (door) {
          _arch(canvas, _front(o, ay + 0.002), 0, 0.045, z0, math.min(10, h * 0.6), const Color(0xFFF0E9D6));
          _arch(canvas, _front(o, ay + 0.004), 0, 0.03, z0, math.min(8.5, h * 0.52), _beam);
        }
        _box(canvas, o, ax + 0.02, ay + 0.02, 1.6, _quoin, z0: z1);
        final roof = variant.isOdd ? ModelPainter._shade(_slate, 1.12) : _slate;
        final rise = small ? 5.0 : 6.5;
        _mansard(canvas, o, ax, ay, z1 + 1.6, roof, rise: rise);
        if (chimney) _chimney(canvas, o, -ax * 0.45, -ay * 0.2, z1 + rise * 0.6, 6, r: 0.028, c: _quoin, smoke: false);
        return z1 + 1.6 + rise * 1.4;
      case 4:
        _box(canvas, o, ax, ay, h, _brick, z0: z0);
        _courses(canvas, o, ax, ay, h, z0: z0, step: 2.6);
        if (windows) _works(canvas, o, ax, ay, h, z0: z0, floors: h > 12 ? 2 : 1);
        if (door) _panel(canvas, _front(o, ay + 0.004), -0.035, 0.035, z0, z0 + math.min(8, h * 0.6), _iron);
        _box(canvas, o, ax + 0.012, ay + 0.012, 1.4, const Color(0xFFC2A586), z0: z1);
        if (small || !works) {
          final rise = small ? 5.5 : 9.0;
          _gable(canvas, o, ax, ay, z1 + 1.4, rise, _sooty, _brick, over: 0.015);
          // the stacks of a house: short, without the smoke of a works
          if (chimney) _chimney(canvas, o, -ax * 0.5, -ay * 0.3, z1 + 2, small ? 9 : 11, r: 0.026, smoke: false);
          return z1 + 14;
        }
        _sawRoof(canvas, o, ax, ay, z1 + 1.4, 7, teeth: ax > 0.3 ? 4 : 3);
        if (chimney) _chimney(canvas, o, -ax * 0.75, -ay * 0.55, z1, 19, r: 0.04);
        return z1 + 9;
      case 5:
        final wall = variant.isOdd ? _concreteDark : _concrete;
        _box(canvas, o, ax, ay, h, wall, z0: z0);
        if (windows) _ribbons(canvas, o, ax, ay, h, z0: z0, floors: math.max(1, (h / 7).floor()));
        if (door) {
          _panel(canvas, _front(o, ay + 0.004), -0.035, 0.035, z0, z0 + math.min(6, h * 0.55), _band);
          _fill(canvas, [o.p(-0.06, ay, z0 + 7), o.p(0.06, ay, z0 + 7), o.p(0.06, ay + 0.06, z0 + 7), o.p(-0.06, ay + 0.06, z0 + 7)],
              _concreteDark);
        }
        _flatRoof(canvas, o, ax, ay, z1, _concrete, floor: const Color(0xFF6F7071));
        _box(canvas, _Iso(o.p(-ax * 0.35, -ay * 0.25), o.s), ax * 0.28, ay * 0.3, 3.5, _concreteDark, z0: z1 + 1.8);
        if (chimney && !small) {
          _stroke(canvas, o.p(ax * 0.6, -ay * 0.5, z1), o.p(ax * 0.6, -ay * 0.5, z1 + 12), _iron, 0.8);
          _stroke(canvas, o.p(ax * 0.6 - 0.04, -ay * 0.5, z1 + 9), o.p(ax * 0.6 + 0.04, -ay * 0.5, z1 + 9), _iron, 0.8);
        }
        return z1 + 6;
      default:
        _glassBody(canvas, o, ax, ay, h, z0: z0, glass: variant.isOdd ? const Color(0xFF5E7C86) : _glassBlue);
        if (door) _panel(canvas, _front(o, ay + 0.004), -0.03, 0.03, z0, z0 + math.min(6, h * 0.55), _lamp);
        // a pale wedge of roof with solar panels
        final rise = small ? 5.0 : 7.0;
        _fill(canvas, [o.p(ax, ay, z1), o.p(ax, -ay, z1), o.p(ax, -ay, z1 + rise)], ModelPainter._shade(_composite, 0.72));
        _fill(canvas, [o.p(-ax, -ay, z1 + rise), o.p(ax, -ay, z1 + rise), o.p(ax, ay, z1), o.p(-ax, ay, z1)], _composite);
        _solar(canvas, o, -ax * 0.85, ax * 0.85, -ay * 0.82, ay * 0.75, z1 + rise * 0.12, z1 + rise * 0.93);
        return z1 + rise;
    }
  }
}
