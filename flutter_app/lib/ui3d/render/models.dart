import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import '../theme/ui3d_theme.dart';
import 'model_cache.dart';
import 'scene.dart' show SceneKind, SceneObject, WallLink;
import 'sprite_cache.dart';

part 'land_unit_models.dart';
part 'special_models.dart';

/// Points around one spot of the map: x and y in tiles (x down-right,
/// y down-left), z in base pixels upwards. Models are written in these units.
class _Iso {
  final Offset g;
  final double s; // scale of the model

  const _Iso(this.g, [this.s = 1]);

  Offset p(double x, double y, [double z = 0]) =>
      g + Offset((x - y) * IsoProjection.halfW * s, (x + y) * IsoProjection.halfH * s - z * s);
}

/// Draws the models of buildings, units and mines in base pixels. Light
/// comes from the left: faces towards +y (left on screen) are lit, faces
/// towards +x (right) are in shade. Keeps a small cache of laid out labels;
/// owned by the map widget.
class ModelPainter {
  /// [spriteSettleMs]: how long the zoom must stay as it is before sprites
  /// are made for it (see [spriteBelow]); [spriteBudgetUs]: most a frame
  /// spends making sprites, once it has made one; [spriteMaxPerFrame]: most
  /// sprites made in a frame (each is an image that the GPU has to draw
  /// into, however little time it takes to start one), [spriteMaxPixelsPerFrame]:
  /// most pixels of them (4 MB).
  ModelPainter({
    this.spriteSettleMs = 250,
    this.spriteBudgetUs = 6000,
    this.spriteMaxPerFrame = 24,
    this.spriteMaxPixelsPerFrame = 1 << 20,
  });

  final Map<String, TextPainter> _labels = {};
  final Paint _p = Paint()..isAntiAlias = true;
  final Paint _line = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static const Color _stone = Color(0xFFBDB3A3);
  static const Color _stoneDark = Color(0xFF9C9182);
  static const Color _wood = Color(0xFF9A6B3F);
  static const Color _plaster = Color(0xFFEDE1C6);
  static const Color _roofRed = Color(0xFFB0472E);
  static const Color _roofSlate = Color(0xFF55606E);
  static const Color _roofThatch = Color(0xFFC9A24B);
  static const Color _skin = Color(0xFFF0C49A);
  static const Color _dark = Color(0xFF2B2420);
  static const Color _steel = Color(0xFF7F8A93);

  TextPainter _label(String text, double size, Color color) {
    final key = '$text|$size|${color.toARGB32()}';
    return _labels[key] ??= TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: size, color: color, fontWeight: FontWeight.w700, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  // Basic shapes ---------------------------------------------------------------

  static Color _shade(Color c, double f) => Color(ColorMath.shade(c.toARGB32(), f));

  static Color _tint(Color c, Color owner, double t) => Color.lerp(c, owner, t)!;

  void _fill(Canvas canvas, List<Offset> pts, Color c) {
    _p
      ..style = PaintingStyle.fill
      ..color = c;
    canvas.drawPath(Path()..addPolygon(pts, true), _p);
  }

  void _stroke(Canvas canvas, Offset a, Offset b, Color c, double w) {
    _line
      ..color = c
      ..strokeWidth = w;
    canvas.drawLine(a, b, _line);
  }

  void _groundShadow(Canvas canvas, _Iso o, double ax, double ay, double h) {
    // The box's footprint pushed away from the sun.
    final d = Ui3dTheme.shadowDirection * h * o.s * 0.55;
    _fill(
        canvas,
        [
          o.p(-ax, -ay),
          o.p(ax, -ay) + d,
          o.p(ax, ay) + d,
          o.p(-ax, ay) + d,
          o.p(-ax, ay),
        ],
        Ui3dTheme.shadow);
    _fill(canvas, [o.p(-ax, -ay), o.p(ax, -ay), o.p(ax, -ay) + d, o.p(-ax, -ay) + d], Ui3dTheme.shadow);
  }

  /// A box from height [z0] to [z0] + [h] over the footprint +-ax, +-ay.
  void _box(Canvas canvas, _Iso o, double ax, double ay, double h, Color wall, {double z0 = 0, Color? top}) {
    final z1 = z0 + h;
    // right face (+x), shade
    _fill(canvas, [o.p(ax, -ay, z0), o.p(ax, ay, z0), o.p(ax, ay, z1), o.p(ax, -ay, z1)], _shade(wall, 0.72));
    // left face (+y), lit
    _fill(canvas, [o.p(-ax, ay, z0), o.p(ax, ay, z0), o.p(ax, ay, z1), o.p(-ax, ay, z1)], wall);
    // top
    _fill(canvas, [o.p(-ax, -ay, z1), o.p(ax, -ay, z1), o.p(ax, ay, z1), o.p(-ax, ay, z1)], top ?? _shade(wall, 1.12));
  }

  /// A dark opening on the lit (+y) face at x in [x0, x1], from z0 to z1.
  void _door(Canvas canvas, _Iso o, double ay, double x0, double x1, double z0, double z1, [Color c = _dark]) {
    final y = ay + 0.002;
    _fill(canvas, [o.p(x0, y, z0), o.p(x1, y, z0), o.p(x1, y, z1), o.p(x0, y, z1)], c);
  }

  /// An opening on the shaded (+x) face at y in [y0, y1].
  void _doorRight(Canvas canvas, _Iso o, double ax, double y0, double y1, double z0, double z1, [Color c = _dark]) {
    final x = ax + 0.002;
    _fill(canvas, [o.p(x, y0, z0), o.p(x, y1, z0), o.p(x, y1, z1), o.p(x, y0, z1)], c);
  }

  /// A gable roof on a box (eaves at [h]); the ridge runs along x.
  void _gable(Canvas canvas, _Iso o, double ax, double ay, double h, double rise, Color roof, Color gable,
      {double over = 0.04}) {
    final x0 = -ax - over, x1 = ax + over, y0 = -ay - over, y1 = ay + over;
    final r0 = o.p(x0, 0, h + rise), r1 = o.p(x1, 0, h + rise);
    // back slope
    _fill(canvas, [o.p(x0, y0, h), o.p(x1, y0, h), r1, r0], _shade(roof, 0.8));
    // gable end on the right (+x)
    _fill(canvas, [o.p(ax, -ay, h), o.p(ax, ay, h), o.p(ax, 0, h + rise)], _shade(gable, 0.72));
    // front slope (lit)
    _fill(canvas, [o.p(x0, y1, h), o.p(x1, y1, h), r1, r0], roof);
    _stroke(canvas, r0, r1, _shade(roof, 0.6), 0.8);
  }

  /// A gable roof whose ridge runs along y (the gable faces the viewer).
  void _gableY(Canvas canvas, _Iso o, double ax, double ay, double h, double rise, Color roof, Color gable,
      {double over = 0.04}) {
    final x0 = -ax - over, x1 = ax + over, y0 = -ay - over, y1 = ay + over;
    final r0 = o.p(0, y0, h + rise), r1 = o.p(0, y1, h + rise);
    _fill(canvas, [o.p(x0, y0, h), o.p(x0, y1, h), r1, r0], _shade(roof, 0.95));
    _fill(canvas, [o.p(-ax, ay, h), o.p(ax, ay, h), o.p(0, ay, h + rise)], gable);
    _fill(canvas, [o.p(x1, y0, h), o.p(x1, y1, h), r1, r0], _shade(roof, 0.7));
    _stroke(canvas, r0, r1, _shade(roof, 0.6), 0.8);
  }

  /// A pyramid (hip) roof.
  void _hip(Canvas canvas, _Iso o, double ax, double ay, double h, double rise, Color roof, {double over = 0.04}) {
    final x0 = -ax - over, x1 = ax + over, y0 = -ay - over, y1 = ay + over;
    final apex = o.p(0, 0, h + rise);
    _fill(canvas, [o.p(x0, y0, h), o.p(x1, y0, h), apex], _shade(roof, 0.85));
    _fill(canvas, [o.p(x0, y0, h), o.p(x0, y1, h), apex], _shade(roof, 1.05));
    _fill(canvas, [o.p(x1, y0, h), o.p(x1, y1, h), apex], _shade(roof, 0.7));
    _fill(canvas, [o.p(x0, y1, h), o.p(x1, y1, h), apex], roof);
  }

  /// A cone roof over a round tower of radius r (tiles).
  void _cone(Canvas canvas, _Iso o, double r, double h, double rise, Color roof) {
    final left = o.p(-r, r, h), right = o.p(r, -r, h), front = o.p(r, r, h), apex = o.p(0, 0, h + rise);
    _fill(canvas, [left, front, apex], roof);
    _fill(canvas, [front, right, apex], _shade(roof, 0.7));
  }

  /// Merlons along the two front edges of a box top.
  void _crenels(Canvas canvas, _Iso o, double ax, double ay, double h, Color c, {int n = 4}) {
    final w = 0.32 / n;
    for (var i = 0; i < n; i++) {
      final f = -ax + (2 * ax) * (i + 0.5) / n;
      final mx = 2 * ax / n * 0.45;
      _box(canvas, _Iso(o.p(f, ay - w / 2, h), o.s), mx, w / 2, 3, c);
    }
    for (var i = 0; i < n; i++) {
      final f = -ay + (2 * ay) * (i + 0.5) / n;
      final my = 2 * ay / n * 0.45;
      _box(canvas, _Iso(o.p(ax - w / 2, f, h), o.s), w / 2, my, 3, c);
    }
  }

  /// A pole with the owner's pennant.
  void _flag(Canvas canvas, Offset foot, Color owner, double t, {double height = 14}) {
    final top = foot.translate(0, -height);
    _stroke(canvas, foot, top, const Color(0xFF3B3330), 1);
    _pennant(canvas, foot, top, owner, t);
  }

  /// The waving cloth of [_flag] (the pole stands still).
  void _pennant(Canvas canvas, Offset foot, Offset top, Color owner, double t) {
    // The wave depends on where the flag stands, so that flags side by side
    // do not wave as one: sin(4 (t + x * 0.025)).
    if (_recording(canvas, t, (c, t) => _pennant(c, foot, top, owner, t), phasePerX: 0.1 / 4)) return;
    final wave = math.sin(t * 4 + foot.dx * 0.1) * 1.2;
    _fill(
        canvas,
        [
          top,
          top.translate(9, 2 + wave),
          top.translate(0, 5),
        ],
        owner);
  }

  // Buildings ----------------------------------------------------------------

  /// Draws [b] standing at [ground] in [owner]'s colour.
  void building(Canvas canvas, Building b, Offset ground, Color owner, double t, {List<WallLink> links = const []}) {
    final level = b.level.clamp(1, 8);
    final s = 1 + 0.06 * (math.min(level, 6) - 1);
    final o = _Iso(ground, s);
    final roof = _tint(_roofRed, owner, 0.3);
    double top; // height of the model's top, for the badges
    switch (b.type) {
      case BuildingType.cityCenter:
        top = _cityCenter(canvas, o, owner, roof, level, t);
      case BuildingType.farm:
        top = _farm(canvas, o, owner, t);
      case BuildingType.mine:
        top = _mine(canvas, o, owner, t);
      case BuildingType.lumberCamp:
        top = _lumberCamp(canvas, o, owner, t);
      case BuildingType.warehouse:
        _groundShadow(canvas, o, 0.3, 0.2, 14);
        _box(canvas, o, 0.3, 0.2, 13, _wood);
        _door(canvas, o, 0.2, -0.08, 0.08, 0, 9);
        _gable(canvas, o, 0.3, 0.2, 13, 9, _tint(_roofSlate, owner, 0.25), _wood);
        _flag(canvas, o.p(0.3, 0, 13 + 4), owner, t, height: 10);
        top = 26;
      case BuildingType.barracks:
        _groundShadow(canvas, o, 0.32, 0.22, 15);
        _box(canvas, o, 0.32, 0.22, 15, _stone);
        _door(canvas, o, 0.22, -0.06, 0.06, 0, 8);
        _door(canvas, o, 0.22, -0.24, -0.16, 8, 12);
        _door(canvas, o, 0.22, 0.16, 0.24, 8, 12);
        _fill(canvas, [o.p(-0.12, 0.222, 14), o.p(0.12, 0.222, 14), o.p(0.12, 0.222, 9), o.p(-0.12, 0.222, 9)], owner);
        _crenels(canvas, o, 0.32, 0.22, 15, _stoneDark);
        _flag(canvas, o.p(-0.25, -0.15, 15), owner, t);
        top = 30;
      case BuildingType.defensiveTower:
        _groundShadow(canvas, o, 0.15, 0.15, 36);
        _box(canvas, o, 0.15, 0.15, 34, _stone);
        _door(canvas, o, 0.15, -0.05, 0.05, 0, 7);
        _door(canvas, o, 0.15, -0.03, 0.03, 20, 25);
        _box(canvas, o, 0.19, 0.19, 4, _stoneDark, z0: 34);
        _crenels(canvas, o, 0.19, 0.19, 38, _stoneDark, n: 3);
        _flag(canvas, o.p(0, 0, 38), owner, t);
        top = 52;
      case BuildingType.flakTower:
        _groundShadow(canvas, o, 0.2, 0.2, 30);
        _box(canvas, o, 0.2, 0.2, 28, const Color(0xFFA8A8A0));
        _door(canvas, o, 0.2, -0.05, 0.05, 0, 7);
        for (final (x, y) in [(-0.1, -0.1), (0.1, -0.1), (-0.1, 0.1), (0.1, 0.1)]) {
          final base = o.p(x, y, 28);
          _stroke(canvas, base, base.translate(3, -7), _dark, 1.6);
          _fill(canvas, [base.translate(-2, 0), base.translate(2, 0), base.translate(2, -2), base.translate(-2, -2)],
              const Color(0xFF5E605C));
        }
        _fill(
            canvas, [o.p(-0.21, 0.201, 24), o.p(0.21, 0.201, 24), o.p(0.21, 0.201, 21), o.p(-0.21, 0.201, 21)], owner);
        top = 40;
      case BuildingType.library:
        _groundShadow(canvas, o, 0.26, 0.2, 16);
        _box(canvas, o, 0.26, 0.2, 15, _plaster);
        for (var i = 0; i < 4; i++) {
          final x = -0.2 + i * 0.133;
          _stroke(canvas, o.p(x, 0.205, 0), o.p(x, 0.205, 14), const Color(0xFFD4C5A3), 1.4);
        }
        _door(canvas, o, 0.2, -0.04, 0.04, 0, 8);
        _hip(canvas, o, 0.26, 0.2, 15, 9, _tint(const Color(0xFF3E6E8E), owner, 0.25));
        top = 28;
      case BuildingType.university:
        _groundShadow(canvas, o, 0.3, 0.22, 22);
        _box(canvas, o, 0.3, 0.22, 20, _plaster);
        for (var i = 0; i < 3; i++) {
          _door(canvas, o, 0.22, -0.22 + i * 0.18, -0.14 + i * 0.18, 11, 16, const Color(0xFF34495E));
        }
        _door(canvas, o, 0.22, -0.05, 0.05, 0, 9);
        _hip(canvas, o, 0.3, 0.22, 20, 6, _tint(_roofSlate, owner, 0.25));
        // dome
        final c = o.p(0, 0, 27);
        _p.color = const Color(0xFF6E9DB8);
        canvas.drawArc(Rect.fromCenter(center: c, width: 16 * o.s, height: 16 * o.s), math.pi, math.pi, true, _p);
        _p.color = const Color(0xFF9CC3D8);
        canvas.drawArc(Rect.fromCenter(center: c.translate(-2 * o.s, 0), width: 8 * o.s, height: 12 * o.s), math.pi,
            math.pi, true, _p);
        _flag(canvas, c.translate(0, -8 * o.s), owner, t, height: 8);
        top = 42;
      case BuildingType.sawmill:
        _groundShadow(canvas, o, 0.24, 0.18, 12);
        _box(canvas, o, 0.24, 0.18, 11, _wood);
        _doorRight(canvas, o, 0.24, -0.08, 0.08, 0, 8);
        _gable(canvas, o, 0.24, 0.18, 11, 8, roof, _wood);
        _saw(canvas, o.p(-0.05, 0.36, 6), 5 * o.s, t);
        _logs(canvas, o.p(0.3, 0.3), o.s);
        top = 22;
      case BuildingType.mill:
        _groundShadow(canvas, o, 0.14, 0.14, 26);
        _box(canvas, o, 0.14, 0.14, 24, _plaster);
        _door(canvas, o, 0.14, -0.04, 0.04, 0, 7);
        _cone(canvas, o, 0.17, 24, 10, roof);
        _sails(canvas, o.p(0.05, 0.2, 22), 17 * o.s, t);
        top = 40;
      case BuildingType.masonsLodge:
        _groundShadow(canvas, o, 0.24, 0.18, 12);
        _box(canvas, o, 0.24, 0.18, 11, _stoneDark);
        _door(canvas, o, 0.18, -0.05, 0.05, 0, 7);
        _gableY(canvas, o, 0.24, 0.18, 11, 8, _tint(_roofSlate, owner, 0.25), _stoneDark);
        for (final (x, y) in [(0.33, 0.05), (0.33, 0.22), (0.2, 0.34)]) {
          _box(canvas, _Iso(o.p(x, y), o.s), 0.05, 0.05, 4, _stone);
        }
        top = 22;
      case BuildingType.market:
        top = _market(canvas, o, owner);
      case BuildingType.fortress:
        top = _fortress(canvas, o, owner, roof, t);
      case BuildingType.harbour:
        // pier over the water, a crane and a store
        _fill(canvas, [o.p(-0.1, -0.45, 2), o.p(0.1, -0.45, 2), o.p(0.1, 0.45, 2), o.p(-0.1, 0.45, 2)], _wood);
        for (var i = 0; i < 5; i++) {
          final y = -0.4 + i * 0.2;
          _stroke(canvas, o.p(0.1, y, 2), o.p(0.1, y, -3), _shade(_wood, 0.6), 1.2);
        }
        _box(canvas, _Iso(o.p(-0.22, -0.2), o.s), 0.14, 0.14, 10, _plaster);
        _gable(canvas, _Iso(o.p(-0.22, -0.2), o.s), 0.14, 0.14, 10, 7, roof, _plaster);
        _stroke(canvas, o.p(0.05, 0.2, 2), o.p(0.05, 0.2, 22), _wood, 1.6);
        _stroke(canvas, o.p(0.05, 0.2, 22), o.p(0.3, 0.35, 18), _wood, 1.4);
        _stroke(canvas, o.p(0.3, 0.35, 18), o.p(0.3, 0.35, 8), _dark, 0.6);
        _flag(canvas, o.p(-0.22, -0.2, 17), owner, t, height: 8);
        top = 26;
      case BuildingType.dam:
        _groundShadow(canvas, o, 0.45, 0.13, 12);
        _box(canvas, o, 0.45, 0.13, 12, _stone);
        for (var i = 0; i < 3; i++) {
          final x = -0.3 + i * 0.3;
          _door(canvas, o, 0.13, x - 0.04, x + 0.04, 0, 6, const Color(0xFF6FB4D2));
          _fill(
              canvas,
              [o.p(x - 0.04, 0.14, 0), o.p(x + 0.04, 0.14, 0), o.p(x + 0.06, 0.32, 0), o.p(x - 0.06, 0.32, 0)],
              const Color(0xAAE8F6FB));
        }
        _fill(canvas, [o.p(-0.1, 0.131, 11), o.p(0.1, 0.131, 11), o.p(0.1, 0.131, 8), o.p(-0.1, 0.131, 8)], owner);
        top = 18;
      case BuildingType.wall when links.isNotEmpty:
        top = _joinedWall(canvas, ground, s, links, owner);
      case BuildingType.wall:
        _groundShadow(canvas, o, 0.36, 0.36, 10);
        _box(canvas, o, 0.36, 0.36, 10, _stone);
        _crenels(canvas, o, 0.36, 0.36, 10, _stoneDark, n: 4);
        _fill(canvas, [o.p(-0.08, 0.361, 9), o.p(0.08, 0.361, 9), o.p(0.08, 0.361, 6), o.p(-0.08, 0.361, 6)], owner);
        top = 16;
      case BuildingType.airfield:
        // runway along x and a hangar
        _fill(
            canvas, [o.p(-0.48, -0.12), o.p(0.48, -0.12), o.p(0.48, 0.12), o.p(-0.48, 0.12)], const Color(0xFF55585A));
        for (var i = 0; i < 4; i++) {
          final x = -0.4 + i * 0.22;
          _fill(canvas, [o.p(x, -0.015), o.p(x + 0.1, -0.015), o.p(x + 0.1, 0.015), o.p(x, 0.015)],
              const Color(0xFFEDEDED));
        }
        final h = _Iso(o.p(-0.2, -0.33), o.s);
        _box(canvas, h, 0.16, 0.12, 9, const Color(0xFF9DA4A8));
        _gable(canvas, h, 0.16, 0.12, 9, 5, _tint(const Color(0xFF8A9298), owner, 0.35), const Color(0xFF9DA4A8));
        _flag(canvas, o.p(0.35, -0.3), owner, t, height: 12);
        top = 20;
      case BuildingType.housing:
        // A few small houses, more with each level, back ones first.
        final homes = [(-0.2, -0.18), (0.18, -0.16), (-0.02, 0.16), if (level >= 2) (0.26, 0.2), if (level >= 3) (-0.28, 0.22)]
          ..sort((a, b) => (a.$1 + a.$2).compareTo(b.$1 + b.$2));
        for (final (x, y) in homes) {
          final h = _Iso(o.p(x, y), o.s);
          _groundShadow(canvas, h, 0.1, 0.09, 8);
          _box(canvas, h, 0.1, 0.09, 8, _plaster);
          _door(canvas, h, 0.09, -0.025, 0.025, 0, 5);
          _gable(canvas, h, 0.1, 0.09, 8, 5, roof, _plaster);
        }
        top = 18;
      case BuildingType.greatLibrary:
        // A temple of learning: steps, columns, a pediment.
        _groundShadow(canvas, o, 0.36, 0.28, 22);
        _box(canvas, o, 0.38, 0.3, 3, _stone);
        _box(canvas, o, 0.32, 0.24, 16, _plaster, z0: 3);
        for (var i = 0; i < 6; i++) {
          final x = -0.28 + i * 0.112;
          _stroke(canvas, o.p(x, 0.25, 3), o.p(x, 0.25, 18), const Color(0xFFF7F0DE), 2.2);
        }
        _door(canvas, o, 0.24, -0.05, 0.05, 3, 13);
        _gable(canvas, o, 0.32, 0.24, 19, 8, _tint(const Color(0xFF5E35B1), owner, 0.2), _plaster);
        _flag(canvas, o.p(0, 0, 27), owner, t, height: 10);
        top = 40;
      case BuildingType.arena:
        // An oval ring of stone with arches, open in the middle.
        _groundShadow(canvas, o, 0.42, 0.42, 14);
        final ring = <Offset>[], inner = <Offset>[], low = <Offset>[];
        for (var i = 0; i <= 24; i++) {
          final a = i / 24 * 2 * math.pi;
          ring.add(o.p(0.42 * math.cos(a), 0.42 * math.sin(a), 14));
          low.add(o.p(0.42 * math.cos(a), 0.42 * math.sin(a), 0));
          inner.add(o.p(0.28 * math.cos(a), 0.28 * math.sin(a), 14));
        }
        // The front half of the wall (y > 0 faces the viewer).
        for (var i = 0; i < 24; i++) {
          _fill(canvas, [low[i], low[i + 1], ring[i + 1], ring[i]], _shade(_stone, 0.75 + 0.25 * math.sin(i / 24 * 2 * math.pi)));
        }
        _fill(canvas, ring, _stone);
        _fill(canvas, inner, const Color(0xFFD9C48F));
        for (var i = 2; i < 12; i += 2) {
          final a = i / 24 * 2 * math.pi;
          _door(canvas, _Iso(o.p(0.42 * math.cos(a), 0.42 * math.sin(a)), o.s), 0, -0.025, 0.025, 2, 8);
        }
        _flag(canvas, o.p(0.3, -0.3, 14), owner, t, height: 10);
        top = 28;
      case BuildingType.granary:
        // Two round stores with cone roofs and a shed.
        _groundShadow(canvas, o, 0.3, 0.24, 20);
        for (final (x, y) in [(-0.14, -0.1), (0.14, 0.08)]) {
          final g = _Iso(o.p(x, y), o.s);
          _box(canvas, g, 0.12, 0.12, 18, _shade(_plaster, 0.92));
          _cone(canvas, g, 0.15, 18, 9, _roofThatch);
        }
        final shed = _Iso(o.p(-0.12, 0.22), o.s);
        _box(canvas, shed, 0.12, 0.08, 7, _wood);
        _gable(canvas, shed, 0.12, 0.08, 7, 4, _tint(_roofThatch, owner, 0.3), _wood);
        top = 34;
      case BuildingType.lighthouse:
        // A tall white tower with red bands and a light on top.
        _groundShadow(canvas, o, 0.14, 0.14, 46);
        _box(canvas, o, 0.16, 0.16, 6, _stone);
        _box(canvas, o, 0.11, 0.11, 42, const Color(0xFFF2EEE6), z0: 6);
        for (final z in [14.0, 28.0]) {
          _box(canvas, o, 0.115, 0.115, 5, _tint(const Color(0xFFC0392B), owner, 0.2), z0: z);
        }
        _box(canvas, o, 0.14, 0.14, 2, _dark, z0: 48);
        final light = o.p(0, 0, 53);
        _p.color = const Color(0xE6FFE68C);
        canvas.drawCircle(light, 5 * o.s, _p);
        _cone(canvas, o, 0.1, 56, 6, _roofSlate);
        top = 64;
      case BuildingType.laserDefence:
        _groundShadow(canvas, o, 0.26, 0.24, 21);
        _box(canvas, o, 0.26, 0.24, 7, _stone);
        _box(canvas, o, 0.14, 0.14, 14, _steel, z0: 7);
        _box(canvas, o, 0.22, 0.06, 5, _dark, z0: 19);
        _p.color = const Color(0xFF7FE3C8);
        canvas.drawCircle(o.p(0.22, 0, 22), 3 * o.s, _p);
        top = 24;
      case BuildingType.missileSilo:
        top = _missileSilo(canvas, o, owner, t);
      case BuildingType.manhattanProject:
        top = _manhattanProject(canvas, o, owner, t);
      case BuildingType.missileDefence:
        top = _missileDefence(canvas, o, owner, t);
      case BuildingType.spaceCentre:
        top = _spaceCentre(canvas, o, owner, t);
      case BuildingType.dataCentre:
        // A low windowless hall in steel grey with two rows of lit server slots, two cooling units on the roof and a mast.
        _groundShadow(canvas, o, 0.34, 0.22, 17);
        _box(canvas, o, 0.34, 0.22, 15, _steel, top: _shade(_steel, 0.85));
        for (var row = 0; row < 2; row++) {
          for (var i = 0; i < 5; i++) {
            _door(canvas, o, 0.22, -0.27 + i * 0.12, -0.2 + i * 0.12, 4 + row * 5, 7.5 + row * 5, i.isEven ? const Color(0xFF7FE3C8) : const Color(0xFF4FA8E8));
          }
        }
        _door(canvas, o, 0.22, -0.04, 0.04, 0, 4, _dark);
        for (final x in [-0.17, 0.12]) {
          _box(canvas, _Iso(o.p(x, -0.05), o.s), 0.08, 0.07, 5, _shade(_steel, 0.7), z0: 15);
        }
        _box(canvas, _Iso(o.p(0.26, 0.12), o.s), 0.02, 0.02, 14, _dark, z0: 15);
        _flag(canvas, o.p(0.26, 0.12, 29), owner, t, height: 8);
        top = 38;
    }
    _badges(canvas, b, ground.translate(0, -top * s - 6), owner);
  }

  /// A wall that runs on to its neighbours: a post in the middle and a
  /// stretch of wall towards every wall or tower it joins, so a line of
  /// walls reads as one wall. Lengths stay at map scale so stretches meet;
  /// only the height grows with the level.
  double _joinedWall(Canvas canvas, Offset ground, double s, List<WallLink> links, Color owner) {
    final o = _Iso(ground);
    final h = 14 * s;
    // Back stretches first, then the sides, the post, the front ones.
    final ordered = [...links]..sort((a, b) => (a.dx + a.dy).compareTo(b.dx + b.dy));
    var post = false;
    for (final l in ordered) {
      if (!post && l.dx + l.dy > 0) {
        _wallPost(canvas, o, h, owner);
        post = true;
      }
      _wallStretch(canvas, o, l, h, l.dx != 0 && l.dy != 0 ? 0.17 : 0.13);
    }
    if (!post) _wallPost(canvas, o, h, owner);
    return h + 8;
  }

  void _wallPost(Canvas canvas, _Iso o, double h, Color owner) {
    _box(canvas, o, 0.18, 0.18, h + 4, _stoneDark);
    _crenels(canvas, o, 0.18, 0.18, h + 4, _shade(_stoneDark, 0.9), n: 2);
    _fill(
        canvas, [o.p(-0.05, 0.151, h), o.p(0.05, 0.151, h), o.p(0.05, 0.151, h - 4), o.p(-0.05, 0.151, h - 4)], owner);
  }

  void _wallStretch(Canvas canvas, _Iso o, WallLink l, double h, double w) {
    final len = math.sqrt(l.dx * l.dx + l.dy * l.dy);
    final ux = l.dx / len, uy = l.dy / len; // along
    final px = -uy, py = ux; // across
    final reach = l.reach * len;
    final ex = ux * reach, ey = uy * reach;
    // Footprint: from the middle to the end, w to either side; the far end
    // follows the ground to the neighbour.
    Offset at(double x, double y, double z, bool far) => o.p(x, y, z + (far ? l.rise * (l.reach / 0.5) : 0));
    final a0 = (px * w, py * w), a1 = (-px * w, -py * w);
    final b0 = (ex + px * w, ey + py * w), b1 = (ex - px * w, ey - py * w);
    // A side is seen if it faces the viewer (towards +x and +y).
    void side(double sx, double sy, (double, double) a, (double, double) b) {
      final f = sx * sx * 0.72 + sy * sy; // facing +y is lit, +x is in shade
      _fill(
          canvas,
          [at(a.$1, a.$2, 0, false), at(b.$1, b.$2, 0, true), at(b.$1, b.$2, h, true), at(a.$1, a.$2, h, false)],
          _shade(_stone, f.clamp(0.6, 1.0)));
    }

    if (px + py > 0) {
      side(px, py, a0, b0);
    } else if (px + py < 0) {
      side(-px, -py, a1, b1);
    } else {
      side(px.abs(), py.abs(), px > 0 ? a0 : a1, px > 0 ? b0 : b1);
    }
    // The end facing the viewer (it meets the next stretch or a tower).
    if (ux + uy > 0) {
      _fill(
          canvas,
          [at(b0.$1, b0.$2, 0, true), at(b1.$1, b1.$2, 0, true), at(b1.$1, b1.$2, h, true), at(b0.$1, b0.$2, h, true)],
          _shade(_stone, 0.8));
    }
    // Top and merlons along it.
    _fill(
        canvas,
        [at(a0.$1, a0.$2, h, false), at(b0.$1, b0.$2, h, true), at(b1.$1, b1.$2, h, true), at(a1.$1, a1.$2, h, false)],
        _shade(_stone, 1.12));
    final n = (reach / 0.14).floor();
    for (var i = 1; i <= n; i++) {
      final f = (i - 0.3) / (n + 0.4);
      final z = h + l.rise * (l.reach / 0.5) * f;
      _box(canvas, _Iso(o.p(ex * f, ey * f, z), o.s), 0.045, 0.045, 3.5, _stoneDark);
    }
  }

  double _cityCenter(Canvas canvas, _Iso o, Color owner, Color roof, int level, double t) {
    // houses around the keep grow with the level
    final houses = <(double, double)>[(-0.3, -0.28), (0.28, -0.3), (-0.32, 0.18), (0.3, 0.22)];
    final shown = math.min(houses.length, 1 + level);
    // A paved square under the town, so the city stands out from the land
    // around it also when zoomed out.
    const e = 0.46;
    _fill(canvas, [o.p(-e, -e), o.p(e, -e), o.p(e, e), o.p(-e, e)], const Color(0xB3CDBB94));
    const f = 0.3;
    _fill(canvas, [o.p(-f, -f), o.p(f, -f), o.p(f, f), o.p(-f, f)], const Color(0x40FFFFFF));
    _groundShadow(canvas, o, 0.22, 0.22, 30);
    // houses behind the keep first
    for (var i = 0; i < shown; i++) {
      final (x, y) = houses[i];
      if (x + y > 0) continue;
      _house(canvas, _Iso(o.p(x, y), o.s), roof, i);
    }
    _box(canvas, o, 0.2, 0.2, 26 + level * 1.5, _stone);
    final h = 26 + level * 1.5;
    _door(canvas, o, 0.2, -0.05, 0.05, 0, 9);
    _door(canvas, o, 0.2, -0.03, 0.03, h - 10, h - 5);
    _fill(canvas, [o.p(0.201, -0.1, h - 3), o.p(0.201, 0.1, h - 3), o.p(0.201, 0.1, h - 14), o.p(0.201, -0.1, h - 14)],
        _shade(owner, 0.8));
    _box(canvas, o, 0.23, 0.23, 4, _stoneDark, z0: h);
    _crenels(canvas, o, 0.23, 0.23, h + 4, _stoneDark, n: 3);
    _flag(canvas, o.p(0, 0, h + 4), owner, t, height: 16);
    for (var i = 0; i < shown; i++) {
      final (x, y) = houses[i];
      if (x + y <= 0) continue;
      _house(canvas, _Iso(o.p(x, y), o.s), roof, i);
    }
    return h + 18;
  }

  void _house(Canvas canvas, _Iso o, Color roof, int i) {
    const ax = 0.1, ay = 0.08;
    _groundShadow(canvas, o, ax, ay, 8);
    _box(canvas, o, ax, ay, 8, i.isEven ? _plaster : const Color(0xFFE2D2B0));
    _door(canvas, o, ay, -0.02, 0.03, 0, 5);
    if (i.isEven) {
      _gable(canvas, o, ax, ay, 8, 6, roof, _plaster);
    } else {
      _gableY(canvas, o, ax, ay, 8, 6, roof, const Color(0xFFE2D2B0));
    }
  }

  double _farm(Canvas canvas, _Iso o, Color owner, double t) {
    // field rows along x
    const rows = 6;
    for (var i = 0; i < rows; i++) {
      final y0 = -0.42 + i * 0.84 / rows, y1 = y0 + 0.84 / rows;
      _fill(canvas, [o.p(-0.42, y0, 0.5), o.p(0.42, y0, 0.5), o.p(0.42, y1, 0.5), o.p(-0.42, y1, 0.5)],
          i.isEven ? const Color(0xFFD9B44A) : const Color(0xFFB8A03C));
    }
    for (var i = 0; i < rows; i++) {
      final y = -0.42 + (i + 0.5) * 0.84 / rows;
      for (var k = 0; k < 4; k++) {
        final x = -0.34 + k * 0.22;
        final p = o.p(x, y, 0.5);
        _stroke(canvas, p, p.translate(0, -3 * o.s), const Color(0xFF8C7A2C), 0.8);
      }
    }
    final barn = _Iso(o.p(-0.27, -0.27), o.s);
    _groundShadow(canvas, barn, 0.13, 0.11, 10);
    _box(canvas, barn, 0.13, 0.11, 9, const Color(0xFFA2412E));
    _door(canvas, barn, 0.11, -0.04, 0.04, 0, 6, const Color(0xFF5A2418));
    _gable(canvas, barn, 0.13, 0.11, 9, 6, _roofThatch, const Color(0xFFA2412E));
    _flag(canvas, barn.p(0.13, 0, 9), owner, t, height: 8);
    return 18;
  }

  double _mine(Canvas canvas, _Iso o, Color owner, double t) {
    // A tunnel mouth in a timber frame, a cart and a heap of ore.
    _fill(canvas, [o.p(-0.25, 0.05, 0), o.p(0.25, 0.05, 0), o.p(0.18, 0.05, 14), o.p(-0.18, 0.05, 14)],
        const Color(0xFF6E655B));
    _fill(canvas, [o.p(-0.1, 0.06, 0), o.p(0.1, 0.06, 0), o.p(0.1, 0.06, 9), o.p(-0.1, 0.06, 9)], _dark);
    _stroke(canvas, o.p(-0.12, 0.07, 0), o.p(-0.12, 0.07, 11), _wood, 2);
    _stroke(canvas, o.p(0.12, 0.07, 0), o.p(0.12, 0.07, 11), _wood, 2);
    _stroke(canvas, o.p(-0.15, 0.07, 11), o.p(0.15, 0.07, 11), _wood, 2.2);
    // rails
    _stroke(canvas, o.p(-0.04, 0.07), o.p(-0.04, 0.42), const Color(0xFF5B4D40), 0.8);
    _stroke(canvas, o.p(0.04, 0.07), o.p(0.04, 0.42), const Color(0xFF5B4D40), 0.8);
    final cart = _Iso(o.p(0, 0.3), o.s);
    _box(canvas, cart, 0.07, 0.05, 4, const Color(0xFF5E5148), z0: 1);
    _p.color = Ui3dTheme.iron;
    canvas.drawCircle(cart.p(0, 0, 6), 2.2 * o.s, _p);
    _p.color = Ui3dTheme.stone;
    canvas.drawCircle(o.p(0.3, 0.2, 2), 3.5 * o.s, _p);
    canvas.drawCircle(o.p(0.24, 0.28, 2), 2.8 * o.s, _p);
    _flag(canvas, o.p(0.2, 0.06, 11), owner, t, height: 9);
    return 22;
  }

  double _lumberCamp(Canvas canvas, _Iso o, Color owner, double t) {
    final hut = _Iso(o.p(-0.1, -0.12), o.s);
    _groundShadow(canvas, hut, 0.16, 0.12, 10);
    _box(canvas, hut, 0.16, 0.12, 9, const Color(0xFF7A5230));
    for (var i = 1; i < 4; i++) {
      _stroke(canvas, hut.p(-0.16, 0.121, i * 2.3), hut.p(0.16, 0.121, i * 2.3), const Color(0xFF5E3D22), 0.7);
    }
    _door(canvas, hut, 0.12, -0.03, 0.03, 0, 6);
    _gable(canvas, hut, 0.16, 0.12, 9, 7, const Color(0xFF5C4A3A), const Color(0xFF7A5230));
    _logs(canvas, o.p(0.22, 0.2), o.s);
    // stump with an axe
    final st = o.p(-0.25, 0.25);
    _box(canvas, _Iso(st, o.s), 0.04, 0.04, 3, const Color(0xFF8B6A44));
    _stroke(canvas, st.translate(0, -3 * o.s), st.translate(4 * o.s, -8 * o.s), const Color(0xFF6B4A2A), 1);
    _flag(canvas, hut.p(0.16, 0, 9), owner, t, height: 8);
    return 20;
  }

  void _logs(Canvas canvas, Offset at, double s) {
    for (var row = 0; row < 2; row++) {
      for (var i = 0; i < 3 - row; i++) {
        final c = at.translate((i * 4.2 + row * 2.1 - 4) * s, (-row * 3.6 - 2) * s);
        _p.color = const Color(0xFF8E6338);
        canvas.drawCircle(c, 2.2 * s, _p);
        _p.color = const Color(0xFFD9B27A);
        canvas.drawCircle(c, 1.3 * s, _p);
      }
    }
  }

  void _saw(Canvas canvas, Offset c, double r, double t) {
    if (_recording(canvas, t, (canvas, t) => _saw(canvas, c, r, t))) return;
    final path = Path();
    const teeth = 10;
    for (var i = 0; i < teeth * 2; i++) {
      final a = t * 3 + i * math.pi / teeth;
      final rr = i.isEven ? r : r * 0.8;
      final q = c + Offset(math.cos(a) * rr, math.sin(a) * rr * 0.9);
      i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
    }
    _p.color = const Color(0xFFC9CED2);
    canvas.drawPath(path..close(), _p);
    _p.color = _dark;
    canvas.drawCircle(c, r * 0.2, _p);
  }

  void _sails(Canvas canvas, Offset hub, double len, double t) {
    if (_recording(canvas, t, (c, t) => _sails(c, hub, len, t))) return;
    final a0 = t * 1.2;
    for (var i = 0; i < 4; i++) {
      final a = a0 + i * math.pi / 2;
      final dir = Offset(math.cos(a), math.sin(a));
      final side = Offset(-dir.dy, dir.dx);
      final tip = hub + dir * len;
      _stroke(canvas, hub, tip, const Color(0xFF5E4630), 1.2);
      _fill(canvas, [hub + dir * len * 0.25, tip, tip + side * 3.5, hub + dir * len * 0.25 + side * 3.5],
          const Color(0xEEF2EDE0));
    }
    _p.color = _dark;
    canvas.drawCircle(hub, 1.6, _p);
  }

  double _market(Canvas canvas, _Iso o, Color owner) {
    final stalls = [(-0.22, -0.18, const Color(0xFFD94A3A)), (0.2, -0.2, const Color(0xFF3A86D9)), (0.0, 0.18, owner)];
    for (final (x, y, c) in stalls) {
      final s = _Iso(o.p(x, y), o.s);
      _groundShadow(canvas, s, 0.12, 0.1, 8);
      _box(canvas, s, 0.11, 0.09, 4, _wood);
      // striped awning on four posts
      for (final (px, py) in [(-0.11, 0.09), (0.11, 0.09), (0.11, -0.09)]) {
        _stroke(canvas, s.p(px, py, 4), s.p(px, py, 9), _shade(_wood, 0.7), 0.8);
      }
      for (var k = 0; k < 4; k++) {
        final x0 = -0.13 + k * 0.065, x1 = x0 + 0.065;
        _fill(canvas, [s.p(x0, -0.11, 11), s.p(x1, -0.11, 11), s.p(x1, 0.12, 8), s.p(x0, 0.12, 8)],
            k.isEven ? c : const Color(0xFFF4F1E8));
      }
      _p.color = const Color(0xFFE8A23A);
      canvas.drawCircle(s.p(0, 0.09, 5), 1.2 * o.s, _p);
    }
    return 18;
  }

  double _fortress(Canvas canvas, _Iso o, Color owner, Color roof, double t) {
    const a = 0.4, wh = 11.0, w = 0.05;
    _groundShadow(canvas, o, a, a, 14);
    // back walls (along -y and -x)
    _box(canvas, _Iso(o.p(0, -a + w), o.s), a, w, wh, _stone);
    _box(canvas, _Iso(o.p(-a + w, 0), o.s), w, a, wh, _stone);
    for (final (x, y) in [(-a, -a), (a, -a), (-a, a)]) {
      _tower(canvas, _Iso(o.p(x * 0.92, y * 0.92), o.s), wh + 6);
    }
    // the keep
    _box(canvas, o, 0.16, 0.16, 22, _stoneDark);
    _door(canvas, o, 0.16, -0.03, 0.03, 12, 17);
    _hip(canvas, o, 0.16, 0.16, 22, 9, roof);
    _flag(canvas, o.p(0, 0, 31), owner, t);
    // front walls
    _box(canvas, _Iso(o.p(a - w, 0), o.s), w, a, wh, _stone);
    _box(canvas, _Iso(o.p(0, a - w), o.s), a, w, wh, _stone);
    _door(canvas, _Iso(o.p(0, a - w), o.s), w, -0.07, 0.07, 0, 8);
    _fill(
        canvas,
        [
          o.p(-0.25, a + 0.001, wh - 1),
          o.p(-0.12, a + 0.001, wh - 1),
          o.p(-0.12, a + 0.001, wh - 7),
          o.p(-0.25, a + 0.001, wh - 7)
        ],
        owner);
    _tower(canvas, _Iso(o.p(a * 0.92, a * 0.92), o.s), wh + 6);
    return 34;
  }

  void _tower(Canvas canvas, _Iso o, double h) {
    _box(canvas, o, 0.08, 0.08, h, _stone);
    _crenels(canvas, o, 0.08, 0.08, h, _stoneDark, n: 2);
  }

  /// Level and damage above a building.
  void _badges(Canvas canvas, Building b, Offset at, Color owner) {
    var y = at.dy;
    if (b.currentHealth < b.maxHealth && b.maxHealth > 0) {
      _bar(canvas, Offset(at.dx, y), 26, b.currentHealth / b.maxHealth, breachLine: CombatRules.fallsByDamage(b));
      y -= 5;
    }
    if (b.level > 1) {
      final l = _label('${b.level}', 7.5, const Color(0xFFFFFFFF));
      final r = Rect.fromCenter(center: Offset(at.dx, y - 4), width: l.width + 7, height: 9.5);
      _p.color = _shade(owner, 0.8);
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), _p);
      _line
        ..color = const Color(0xCCFFFFFF)
        ..strokeWidth = 0.8;
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), _line);
      l.paint(canvas, r.center - Offset(l.width / 2, l.height / 2));
    }
  }

  /// [breachLine]: a building that falls by damage: a gold line at a quarter
  /// (the breach) and the bar red inside it.
  void _bar(Canvas canvas, Offset center, double w, double f, {bool breachLine = false}) {
    final r = Rect.fromCenter(center: center, width: w, height: 3);
    _p.color = const Color(0xCC000000);
    canvas.drawRect(r.inflate(0.6), _p);
    final inBreach = breachLine && f < TowerBalance.breachShare;
    _p.color = inBreach ? const Color(0xFFE53935) : Color.lerp(const Color(0xFFE53935), const Color(0xFF43A047), f.clamp(0.0, 1.0))!;
    canvas.drawRect(Rect.fromLTWH(r.left, r.top, r.width * f.clamp(0.0, 1.0), r.height), _p);
    if (breachLine) {
      _p.color = const Color(0xFFE3C27E);
      final x = r.left + r.width * TowerBalance.breachShare;
      canvas.drawRect(Rect.fromLTWH(x - 0.5, r.top - 1.2, 1.1, r.height + 2.4), _p);
    }
  }

  // Units ------------------------------------------------------------------

  /// Draws [u] standing at [ground] ([lift] pixels above it when flying).
  /// [marks]: health bar and action dots (left out for icons).
  void unit(Canvas canvas, Unit u, Offset ground, double lift, Color owner, double t, {bool marks = true}) {
    final phase = (u.id.hashCode % 100) / 100 * math.pi * 2;
    double top;
    if (u.isAir) {
      final up = lift + 2 * math.sin(t * 2 + phase);
      top = _aircraft(canvas, u.type, ground, up, owner, t) ?? _plane(canvas, u.type, ground, up, owner, t);
    } else if (u.isNaval) {
      final at = ground.translate(0, 0.8 * math.sin(t * 1.6 + phase));
      top = _vessel(canvas, u.type, at, owner, t) ?? _ship(canvas, u.type, at, owner, t);
    } else {
      top = _landUnit(canvas, u.type, ground, owner, t);
    }
    if (!marks) return;
    var y = ground.dy - lift - top - 3;
    if (u.currentHealth < u.maxHealth && u.maxHealth > 0) {
      _bar(canvas, Offset(ground.dx, y), 16, u.currentHealth / u.maxHealth);
      y -= 4;
    }
    // remaining actions as small dots
    if (u.maxActions > 0 && u.maxActions <= 6) {
      final w = (u.maxActions - 1) * 3.2;
      for (var i = 0; i < u.maxActions; i++) {
        _p.color = i < u.actionsLeft ? const Color(0xFF7CFC9A) : const Color(0x88000000);
        canvas.drawCircle(Offset(ground.dx - w / 2 + i * 3.2, ground.dy + 5), 1.1, _p);
      }
    }
  }

  void _unitShadow(Canvas canvas, Offset g, double w) {
    _p.color = Ui3dTheme.shadow;
    canvas.drawOval(Rect.fromCenter(center: g.translate(w * 0.25, 0.5), width: w * 2, height: w * 0.8), _p);
  }

  double _landUnit(Canvas canvas, UnitType type, Offset g, Color owner, double t) {
    switch (type) {
      case UnitType.rider:
      case UnitType.dragoon:
      case UnitType.knight:
        _unitShadow(canvas, g, 9);
        return _mounted(canvas, type, g, owner, t);
      case UnitType.ram:
        _unitShadow(canvas, g, 10);
        final o = _Iso(g);
        _wheel(canvas, o.p(-0.08, 0.1), 2.2);
        _wheel(canvas, o.p(0.12, 0.1), 2.2);
        _box(canvas, o, 0.15, 0.08, 4, _wood, z0: 2);
        _gable(canvas, o, 0.15, 0.08, 6, 5, _tint(_wood, owner, 0.35), _wood, over: 0.02);
        _stroke(canvas, o.p(0.15, 0, 4), o.p(0.27, 0, 4), const Color(0xFF5B3A1E), 2.4);
        return 13;
      case UnitType.cannon:
        _unitShadow(canvas, g, 9);
        final o = _Iso(g);
        _stroke(canvas, o.p(-0.05, 0, 4), o.p(0.2, -0.04, 7), const Color(0xFF3A3A3A), 3);
        _wheel(canvas, o.p(-0.02, 0.07), 3);
        _p.color = owner;
        canvas.drawCircle(o.p(-0.12, 0, 3), 1.5, _p);
        return 10;
      case UnitType.heavyTank:
      case UnitType.mainBattleTank:
      case UnitType.samLauncher:
      case UnitType.lightTank:
      case UnitType.mechanizedInfantry:
      case UnitType.selfPropelledGun:
      case UnitType.tank:
      case UnitType.tankDestroyer:
      case UnitType.motorizedInfantry:
      case UnitType.armouredCar:
      case UnitType.rocketLauncher:
      case UnitType.mobileFlak:
      case UnitType.mobileRadar:
      case UnitType.howitzer:
      case UnitType.antiTankGun:
      case UnitType.gasArtillery:
      case UnitType.catapult:
      case UnitType.warElephant:
      case UnitType.machineGunTeam:
      case UnitType.pikeman:
      case UnitType.legionary:
      case UnitType.partisan:
      case UnitType.specialForces:
      case UnitType.marines:
      case UnitType.spy:
        return _ownLandUnit(canvas, type, g, owner, t);
      case UnitType.soldierTroop:
        _unitShadow(canvas, g, 11);
        for (final d in [const Offset(-5, -2), const Offset(5, -2), const Offset(0, 2)]) {
          _figure(canvas, g + d, owner, 0.8, weapon: _Weapon.spear, t: t);
        }
        return 18;
      default:
        _unitShadow(canvas, g, 6);
        _figure(canvas, g, owner, 1, weapon: _weaponOf(type), hat: _hatOf(type), t: t);
        if (type == UnitType.settler) {
          // a bundle on the back and a small cart of belongings
          _p.color = const Color(0xFF9B7B52);
          canvas.drawCircle(g.translate(-4.2, -12), 2.8, _p);
        }
        if (type == UnitType.paratrooper) {
          final c = g.translate(-5, -24);
          _p.color = const Color(0xFFE8E4D8);
          canvas.drawArc(Rect.fromCenter(center: c, width: 12, height: 8), math.pi, math.pi, true, _p);
          _stroke(canvas, c.translate(-6, 0), g.translate(-3, -14), const Color(0x88000000), 0.4);
          _stroke(canvas, c.translate(6, 0), g.translate(-1, -14), const Color(0x88000000), 0.4);
          return 26;
        }
        return 21;
    }
  }

  void _wheel(Canvas canvas, Offset c, double r) {
    _p.color = const Color(0xFF4A3520);
    canvas.drawCircle(c.translate(0, -r), r, _p);
    _p.color = const Color(0xFF8E6A44);
    canvas.drawCircle(c.translate(0, -r), r * 0.4, _p);
  }

  static _Weapon _weaponOf(UnitType t) => switch (t) {
        UnitType.farmer => _Weapon.pitchfork,
        UnitType.lumberjack => _Weapon.axe,
        UnitType.miner => _Weapon.pick,
        UnitType.commander => _Weapon.banner,
        UnitType.archer => _Weapon.bow,
        UnitType.mercenary => _Weapon.sword,
        UnitType.musketeer || UnitType.paratrooper => _Weapon.musket,
        UnitType.architect => _Weapon.plan,
        _ => _Weapon.none,
      };

  static _Hat _hatOf(UnitType t) => switch (t) {
        UnitType.farmer => _Hat.straw,
        UnitType.miner => _Hat.helmet,
        UnitType.commander => _Hat.plume,
        UnitType.musketeer => _Hat.tricorn,
        UnitType.paratrooper || UnitType.mercenary => _Hat.helmet,
        _ => _Hat.none,
      };

  /// A little person, [s] = scale, standing on [g].
  void _figure(Canvas canvas, Offset g, Color owner, double s,
      {_Weapon weapon = _Weapon.none, _Hat hat = _Hat.none, double t = 0}) {
    // legs
    _stroke(canvas, g.translate(-1.5 * s, 0), g.translate(-1.1 * s, -7 * s), _dark, 1.6 * s);
    _stroke(canvas, g.translate(1.5 * s, 0), g.translate(1.1 * s, -7 * s), _dark, 1.6 * s);
    // body: lit left half, shaded right half
    final body = RRect.fromRectAndRadius(
        Rect.fromLTRB(g.dx - 3.4 * s, g.dy - 15 * s, g.dx + 3.4 * s, g.dy - 6.5 * s), Radius.circular(2 * s));
    _p.color = _shade(owner, 0.75);
    canvas.drawRRect(body, _p);
    _p.color = owner;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTRB(g.dx - 3.4 * s, g.dy - 15 * s, g.dx, g.dy - 6.5 * s), Radius.circular(2 * s)),
        _p);
    // belt
    _stroke(canvas, g.translate(-3.2 * s, -8.5 * s), g.translate(3.2 * s, -8.5 * s), const Color(0xFF3B2A1A), 0.9 * s);
    // head
    final head = g.translate(0, -17.6 * s);
    _p.color = _skin;
    canvas.drawCircle(head, 2.6 * s, _p);
    switch (hat) {
      case _Hat.none:
        _p.color = const Color(0xFF5A3D25);
        canvas.drawArc(Rect.fromCircle(center: head, radius: 2.7 * s), math.pi, math.pi, true, _p);
      case _Hat.straw:
        _p.color = _roofThatch;
        canvas.drawOval(Rect.fromCenter(center: head.translate(0, -1.6 * s), width: 9 * s, height: 2.6 * s), _p);
        canvas.drawArc(Rect.fromCircle(center: head.translate(0, -1 * s), radius: 2.4 * s), math.pi, math.pi, true, _p);
      case _Hat.helmet:
        _p.color = _steel;
        canvas.drawArc(Rect.fromCircle(center: head.translate(0, -0.3 * s), radius: 3 * s), math.pi, math.pi, true, _p);
      case _Hat.plume:
        _p.color = _steel;
        canvas.drawArc(Rect.fromCircle(center: head.translate(0, -0.3 * s), radius: 3 * s), math.pi, math.pi, true, _p);
        _stroke(canvas, head.translate(0, -3 * s), head.translate(2.5 * s, -6.5 * s), const Color(0xFFD7263D), 1.6 * s);
      case _Hat.tricorn:
        _p.color = const Color(0xFF26221E);
        canvas.drawPath(
            Path()
              ..moveTo(head.dx - 4 * s, head.dy - 1.4 * s)
              ..lineTo(head.dx + 4 * s, head.dy - 1.4 * s)
              ..lineTo(head.dx, head.dy - 4.6 * s)
              ..close(),
            _p);
    }
    final hand = g.translate(3.8 * s, -10 * s);
    switch (weapon) {
      case _Weapon.none:
        break;
      case _Weapon.spear:
        _stroke(canvas, hand.translate(0, 6 * s), hand.translate(0.6 * s, -12 * s), _wood, 0.8 * s);
        _fill(
            canvas,
            [hand.translate(-0.6 * s, -12 * s), hand.translate(1.8 * s, -12 * s), hand.translate(0.6 * s, -15 * s)],
            _steel);
      case _Weapon.pitchfork:
        _stroke(canvas, hand.translate(0, 5 * s), hand.translate(0, -10 * s), _wood, 0.8 * s);
        for (final dx in [-1.2, 0.0, 1.2]) {
          _stroke(canvas, hand.translate(dx * s, -10 * s), hand.translate(dx * s, -13 * s), _steel, 0.5 * s);
        }
      case _Weapon.axe:
        _stroke(canvas, hand.translate(0, 3 * s), hand.translate(1 * s, -8 * s), _wood, 0.9 * s);
        _fill(
            canvas,
            [
              hand.translate(1 * s, -8 * s),
              hand.translate(4 * s, -9 * s),
              hand.translate(4 * s, -5 * s),
              hand.translate(1 * s, -6 * s)
            ],
            _steel);
      case _Weapon.pick:
        _stroke(canvas, hand.translate(0, 3 * s), hand.translate(0.5 * s, -8 * s), _wood, 0.9 * s);
        _stroke(canvas, hand.translate(-3 * s, -6.5 * s), hand.translate(4 * s, -8.5 * s), _steel, 1 * s);
      case _Weapon.banner:
        _stroke(canvas, hand.translate(0, 5 * s), hand.translate(0, -14 * s), _wood, 0.8 * s);
        _banner(canvas, hand, s, owner, t);
      case _Weapon.bow:
        _line
          ..color = const Color(0xFF6B4A2A)
          ..strokeWidth = 0.9 * s;
        canvas.drawArc(Rect.fromCenter(center: hand.translate(0.5 * s, -2 * s), width: 5 * s, height: 13 * s),
            -math.pi / 2, math.pi, false, _line);
        _stroke(
            canvas, hand.translate(0.5 * s, -8.5 * s), hand.translate(0.5 * s, 4.5 * s), const Color(0xAAFFFFFF), 0.3);
      case _Weapon.sword:
        _stroke(canvas, hand, hand.translate(2 * s, -9 * s), const Color(0xFFD9DEE2), 1 * s);
        _stroke(canvas, hand.translate(-1.4 * s, -1 * s), hand.translate(1.6 * s, 0.4 * s), const Color(0xFF8A6A2A),
            0.9 * s);
      case _Weapon.musket:
        _stroke(
            canvas, hand.translate(-1 * s, 3 * s), hand.translate(1.5 * s, -12 * s), const Color(0xFF4A3520), 1 * s);
        _stroke(canvas, hand.translate(0.8 * s, -8 * s), hand.translate(1.5 * s, -12 * s), _steel, 0.8 * s);
      case _Weapon.plan:
        _p.color = const Color(0xFFDCE8F2);
        canvas.drawRect(Rect.fromCenter(center: hand.translate(0, -1 * s), width: 2 * s, height: 6 * s), _p);
    }
  }

  double _mounted(Canvas canvas, UnitType type, Offset g, Color owner, double t) {
    final horse = type == UnitType.knight ? const Color(0xFFE6E2DA) : const Color(0xFF7A4E2D);
    // legs
    for (final dx in [-5.5, -3.0, 3.5, 6.0]) {
      _stroke(canvas, g.translate(dx, 0), g.translate(dx * 0.9, -6), _shade(horse, 0.7), 1.4);
    }
    // body and neck/head (facing right)
    _p.color = horse;
    canvas.drawOval(Rect.fromLTRB(g.dx - 8, g.dy - 11, g.dx + 7, g.dy - 5), _p);
    canvas.drawPath(
        Path()
          ..moveTo(g.dx + 4, g.dy - 9)
          ..lineTo(g.dx + 8, g.dy - 16)
          ..lineTo(g.dx + 11.5, g.dy - 14.5)
          ..lineTo(g.dx + 7.5, g.dy - 8)
          ..close(),
        _p);
    _stroke(canvas, g.translate(-8, -9), g.translate(-11, -5), _shade(horse, 0.6), 1.4); // tail
    if (type == UnitType.knight) {
      // a caparison in the owner's colour
      _p.color = owner.withValues(alpha: 0.9);
      canvas.drawRect(Rect.fromLTRB(g.dx - 6, g.dy - 9, g.dx + 4, g.dy - 5), _p);
    }
    _figure(canvas, g.translate(-1, -7.5), owner, 0.75,
        weapon: type == UnitType.dragoon ? _Weapon.musket : (type == UnitType.knight ? _Weapon.spear : _Weapon.sword),
        hat: type == UnitType.knight ? _Hat.plume : _Hat.helmet,
        t: t);
    return 24;
  }

  double _ship(Canvas canvas, UnitType type, Offset g, Color owner, double t) {
    final steam = switch (type) {
      UnitType.seaDrone || UnitType.destroyer || UnitType.cruiser || UnitType.flakCruiser || UnitType.minelayer || UnitType.minesweeper => true,
      _ => false,
    };
    final big = switch (type) {
      UnitType.galleon || UnitType.warship || UnitType.cruiser || UnitType.flakCruiser => true,
      _ => false,
    };
    final len = big ? 0.32 : 0.22, wid = big ? 0.1 : 0.075;
    final o = _Iso(g);
    // a wake on the water
    _p.color = const Color(0x55FFFFFF);
    canvas.drawOval(Rect.fromCenter(center: g.translate(-4, 2), width: len * 90, height: 7), _p);
    final hull = steam ? const Color(0xFF6C757C) : const Color(0xFF6B4528);
    // hull: pointed towards +x
    final bow = o.p(len + 0.08, 0, 3), sternL = o.p(-len, wid, 3), sternR = o.p(-len, -wid, 3);
    final midL = o.p(len * 0.6, wid, 3), midR = o.p(len * 0.6, -wid, 3);
    _fill(canvas, [o.p(-len, wid, -1), o.p(len * 0.6, wid, -1), o.p(len + 0.08, 0, 1), bow, midL, sternL],
        _shade(hull, 0.9));
    _fill(canvas, [o.p(len * 0.6, -wid, -1), o.p(len + 0.08, 0, 1), bow, midR], _shade(hull, 0.65));
    _fill(canvas, [sternL, midL, bow, midR, sternR], _shade(hull, 1.25));
    _stroke(canvas, sternL, midL, owner, 1.2);
    if (steam) {
      final deck = _Iso(o.p(-0.04, 0, 3));
      _box(canvas, deck, big ? 0.12 : 0.08, 0.05, 5, const Color(0xFFB7BEC3));
      _box(canvas, _Iso(o.p(-0.08, 0, 8)), 0.03, 0.03, big ? 7 : 5, _tint(const Color(0xFF3C3C3C), owner, 0.35));
      if (type != UnitType.minesweeper && type != UnitType.minelayer) {
        _stroke(canvas, o.p(0.12, 0, 6), o.p(0.28, 0, 7), const Color(0xFF3C3C3C), 1.6);
      }
      if (type == UnitType.flakCruiser) {
        _stroke(canvas, o.p(0.05, 0, 9), o.p(0.09, 0, 15), const Color(0xFF3C3C3C), 1);
        _stroke(canvas, o.p(0.0, 0, 9), o.p(0.04, 0, 15), const Color(0xFF3C3C3C), 1);
      }
      // smoke
      final smoke = o.p(-0.08, 0, big ? 16 : 14);
      for (var i = 0; i < 3; i++) {
        final k = ((t * 0.6 + i / 3) % 1);
        _p.color = Color.fromARGB((90 * (1 - k)).round(), 200, 200, 200);
        canvas.drawCircle(smoke.translate(-k * 8, -k * 8), 1.5 + k * 3, _p);
      }
      return big ? 22 : 18;
    }
    // sailing ships
    final masts = type == UnitType.galleon ? 3 : (type == UnitType.warship ? 2 : 1);
    var top = 0.0;
    for (var m = 0; m < masts; m++) {
      final x = masts == 1 ? 0.0 : -len * 0.55 + m * (len * 1.1 / (masts - 1));
      final h = (big ? 22.0 : 15.0) - (m == masts - 1 && masts > 1 ? 4 : 0);
      final foot = o.p(x, 0, 3), head = o.p(x, 0, 3 + h);
      _stroke(canvas, foot, head, const Color(0xFF4A3520), 1.1);
      final billow = 1.5 + 0.6 * math.sin(t * 1.3 + m);
      final sail = Path()
        ..moveTo(head.dx - 0.5, head.dy + 2)
        ..quadraticBezierTo(head.dx - 6 - billow, head.dy + h * 0.4, foot.dx - 0.5, foot.dy - 3)
        ..lineTo(foot.dx + 6, foot.dy - 3)
        ..quadraticBezierTo(foot.dx + 5 - billow, head.dy + h * 0.5, head.dx + 0.5, head.dy + 2)
        ..close();
      _p.color = type == UnitType.fishingBoat ? const Color(0xFFE8DCC0) : const Color(0xFFF4F0E6);
      canvas.drawPath(sail, _p);
      _fill(canvas, [head, head.translate(6, 1.5), head.translate(0, 3)], owner);
      top = math.max(top, h + 3);
    }
    if (type == UnitType.fishingBoat) {
      _stroke(canvas, o.p(len * 0.7, 0, 3), o.p(len + 0.2, 0.15, -1), const Color(0xAA3B3B3B), 0.6);
    }
    return top + 4;
  }

  double _plane(Canvas canvas, UnitType type, Offset g, double lift, Color owner, double t) {
    // shadow on the ground
    _p.color = const Color(0x33000000);
    final shadow = g.translate(lift * 0.5, 0);
    canvas.drawPath(_planePath(shadow, type, 0.9), _p);
    final at = g.translate(0, -lift);
    final body = switch (type) {
      UnitType.bomber || UnitType.patrolBomber => const Color(0xFF5E6B57),
      UnitType.transportPlane => const Color(0xFFB9C0C4),
      _ => const Color(0xFFA7B0B6),
    };
    _p.color = _shade(body, 0.8);
    canvas.drawPath(_planePath(at.translate(0.6, 0.8), type, 1), _p);
    _p.color = body;
    canvas.drawPath(_planePath(at, type, 1), _p);
    // roundel in the owner's colour
    _p.color = owner;
    canvas.drawCircle(at.translate(-2, 2), 1.8, _p);
    canvas.drawCircle(at.translate(-1, -3.5), 1.8, _p);
    // propeller blur
    final nose = at.translate(_planeLength(type) * 0.5, _planeLength(type) * 0.25);
    _p.color = Color.fromARGB((60 + 40 * math.sin(t * 20)).round().clamp(0, 255), 255, 255, 255);
    canvas.drawCircle(nose, 3, _p);
    return lift + 6;
  }

  static double _planeLength(UnitType type) => switch (type) {
        UnitType.bomber || UnitType.stealthBomber || UnitType.awacs || UnitType.transportPlane || UnitType.patrolBomber => 24,
        UnitType.fighter || UnitType.stealthFighter => 16,
        UnitType.reconDrone || UnitType.combatDrone || UnitType.droneSwarm => 10,
        _ => 14,
      };

  /// A plane seen from above, flying towards +x (down right).
  Path _planePath(Offset c, UnitType type, double s) {
    final l = _planeLength(type) * s;
    final span = l * (type == UnitType.fighter || type == UnitType.stealthFighter ? 1.0 : 1.2);
    final dir = const Offset(1, 0.5) / 1.118; // +x on screen
    final side = const Offset(-1, 2) / 2.236; // +y on screen (normalised)
    Offset at(double a, double b) => c + dir * a + side * b;
    return Path()
      ..moveTo(at(l / 2, 0).dx, at(l / 2, 0).dy)
      ..lineTo(at(l * 0.1, span * 0.08).dx, at(l * 0.1, span * 0.08).dy)
      ..lineTo(at(-l * 0.05, span / 2).dx, at(-l * 0.05, span / 2).dy)
      ..lineTo(at(-l * 0.18, span / 2).dx, at(-l * 0.18, span / 2).dy)
      ..lineTo(at(-l * 0.15, span * 0.06).dx, at(-l * 0.15, span * 0.06).dy)
      ..lineTo(at(-l * 0.4, span * 0.05).dx, at(-l * 0.4, span * 0.05).dy)
      ..lineTo(at(-l * 0.45, span * 0.2).dx, at(-l * 0.45, span * 0.2).dy)
      ..lineTo(at(-l * 0.52, span * 0.2).dx, at(-l * 0.52, span * 0.2).dy)
      ..lineTo(at(-l * 0.5, 0).dx, at(-l * 0.5, 0).dy)
      ..lineTo(at(-l * 0.52, -span * 0.2).dx, at(-l * 0.52, -span * 0.2).dy)
      ..lineTo(at(-l * 0.45, -span * 0.2).dx, at(-l * 0.45, -span * 0.2).dy)
      ..lineTo(at(-l * 0.4, -span * 0.05).dx, at(-l * 0.4, -span * 0.05).dy)
      ..lineTo(at(-l * 0.15, -span * 0.06).dx, at(-l * 0.15, -span * 0.06).dy)
      ..lineTo(at(-l * 0.18, -span / 2).dx, at(-l * 0.18, -span / 2).dy)
      ..lineTo(at(-l * 0.05, -span / 2).dx, at(-l * 0.05, -span / 2).dy)
      ..lineTo(at(l * 0.1, -span * 0.08).dx, at(l * 0.1, -span * 0.08).dy)
      ..close();
  }

  // Mines ----------------------------------------------------------------------

  void seaMine(Canvas canvas, Offset ground, double t) {
    final p = ground.translate(0, -3 - 1.2 * math.sin(t * 2));
    _p.color = const Color(0x44FFFFFF);
    canvas.drawOval(Rect.fromCenter(center: ground, width: 12, height: 4), _p);
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      _stroke(canvas, p, p + Offset(math.cos(a) * 5.5, math.sin(a) * 5.5 * 0.8), const Color(0xFF2A2A28), 1);
    }
    _p.color = const Color(0xFF3A3A36);
    canvas.drawCircle(p, 4, _p);
    _p.color = const Color(0xFF6A6A64);
    canvas.drawCircle(p.translate(-1.3, -1.3), 1.4, _p);
    _p.color = Color.fromARGB((120 + 120 * math.sin(t * 3)).round().clamp(0, 255), 255, 60, 40);
    canvas.drawCircle(p.translate(0, -4), 0.9, _p);
  }

  /// The cloth of a commander's banner, waving.
  void _banner(Canvas canvas, Offset hand, double s, Color owner, double t) {
    if (_recording(canvas, t, (c, t) => _banner(c, hand, s, owner, t))) return;
    final wave = math.sin(t * 4) * 1;
    _fill(canvas, [hand.translate(0, -14 * s), hand.translate(7 * s, (-12 + wave) * s), hand.translate(0, -9 * s)],
        Color.lerp(owner, const Color(0xFFFFFFFF), 0.2)!);
  }

  // Recorded models ------------------------------------------------------------

  /// Models drawn before, by what they look like and where they stand.
  final Map<Object, CachedModel> _cache = {};
  int _frame = 0;

  /// Models not drawn for this many frames are dropped.
  static const int _keepFrames = 90;

  /// While a model is recorded: a moving part ([part]) is drawn on the
  /// scratch canvas (for the paint settings it leaves) and noted to be drawn
  /// anew in every frame. True if so; then the caller draws nothing.
  bool _recording(Canvas canvas, double t, ModelPart part, {double phasePerX = 0}) {
    if (canvas is! ModelRecorder) return false;
    part(canvas.scratch, t);
    canvas.cut(part, phasePerX: phasePerX);
    return true;
  }

  /// A new frame of the map: drops the models not drawn for a while. With
  /// [sprites] (where the scene lies on the screen), standing models are
  /// drawn from images once the zoom has settled.
  void beginFrame({SpriteGrid? sprites}) {
    _frame++;
    _grid = null;
    _warmed = 0;
    var moved = false;
    if (sprites != null) {
      moved = (sprites.tx - _lastTx).abs() > 1e-6 || (sprites.ty - _lastTy).abs() > 1e-6;
      _lastTx = sprites.tx;
      _lastTy = sprites.ty;
    }
    if (sprites != null && _spritesWork) {
      final scale = sprites.pixelScale;
      final now = _watch.elapsedMilliseconds;
      if ((scale - _seenScale).abs() > _seenScale * 0.003) {
        _seenScale = scale;
        _seenAtMs = now;
      }
      if (scale <= spriteBelow && now - _seenAtMs >= spriteSettleMs) {
        // Sprites made for a scale only a hair away (a thousandth: half a
        // pixel across the biggest) still look like the shapes; further away
        // they would be resampled and soft.
        if ((scale - _spriteScale).abs() > _spriteScale * 0.001) {
          _spriteScale = scale;
          _noSprite.clear();
        }
        // While the camera moves the terrain moves by fractions of pixels,
        // and the sprites with it; still, they stand on whole pixels.
        _grid = sprites.withSnap(!moved);
        _frameStartUs = _watch.elapsedMicroseconds;
        _baked = 0;
        _bakedPixels = 0;
      }
    }
    if (_frame % 30 != 0) return;
    if (_cache.isNotEmpty) {
      _cache.removeWhere((_, m) {
        if (_frame - m.used <= _keepFrames) return false;
        m.dispose();
        return true;
      });
    }
    // Sprites made for a zoom left long ago go sooner than the others.
    _dropSprites((s) => _frame - s.used > (s.scale == _spriteScale ? _keepFrames : 30));
  }

  // Sprites ----------------------------------------------------------------------

  /// Up to this many device pixels per base pixel (most of the zoom range:
  /// 4 at a 2x screen, 2.7 at 3x) a standing model is drawn as an image of
  /// itself: one image where it had a dozen shapes, which is what a map of
  /// hundreds of models needs, close up as well as far out. Images of exactly
  /// the size they are drawn in look like the shapes did. Models that would
  /// make a very large image ([SpriteModel.maxSide]) stay shapes.
  static const double spriteBelow = 8.0;

  /// How long the zoom must stay as it is before sprites are made for it:
  /// while it changes they would only be made to be thrown away.
  final int spriteSettleMs;

  final int spriteBudgetUs;
  final int spriteMaxPerFrame;
  final int spriteMaxPixelsPerFrame;

  /// While an object is drawn from a sprite its model of shapes is kept (and
  /// made, this many a frame), so that the zoom starting to change finds
  /// them: recording a few hundred at once would stall the frame it starts in.
  static const int _warmPerFrame = 6;
  int _warmed = 0;

  /// Above this many bytes no sprites are made, and the ones not drawn lately
  /// are dropped.
  static const int _maxSpriteBytes = 64 * 1024 * 1024;


  final Stopwatch _watch = Stopwatch()..start();
  final Map<Object, SpriteModel> _sprites = {};

  /// What cannot be a sprite (for the current scale), not tried again.
  final Set<Object> _noSprite = {};
  int _spriteBytes = 0;
  bool _spritesWork = true;
  double _seenScale = 0, _spriteScale = 0, _lastTx = 0, _lastTy = 0;
  int _seenAtMs = 0, _frameStartUs = 0, _baked = 0, _bakedPixels = 0, _overLimitScan = -1;

  /// Where the scene lies, while sprites are drawn this frame.
  SpriteGrid? _grid;
  final Paint _spritePaint = Paint()..filterQuality = FilterQuality.low;

  /// Sprites in use (for tests).
  int get spriteCount => _sprites.length;

  /// Models of shapes kept (for tests).
  int get shapeCount => _cache.length;

  void _dropSprites(bool Function(SpriteModel s) drop) {
    _sprites.removeWhere((_, s) {
      if (!drop(s)) return false;
      _spriteBytes -= s.bytes;
      s.dispose();
      return true;
    });
  }

  /// The sprite of [o] at the current scale: the one made before for
  /// whatever looks like it, or a new one (null: it cannot be one, or the
  /// frame has spent its time on others).
  SpriteModel? _spriteOf(SceneObject o, Color owner, double t) {
    final Object look;
    if (o.kind == SceneKind.building) {
      look = ('building', _buildingLook(o.building!, owner, o.links));
    } else if (o.unit case final u? when !u.isAir && !u.isNaval) {
      look = ('unit', _unitLook(u, o.lift, owner));
    } else {
      return null;
    }
    final key = (look, _spriteScale);
    final known = _sprites[key];
    if (known != null) {
      known.used = _frame;
      return known;
    }
    if (_noSprite.contains(key)) return null;
    if (_baked >= spriteMaxPerFrame || _bakedPixels >= spriteMaxPixelsPerFrame) return null;
    if (_baked > 0 && _watch.elapsedMicroseconds - _frameStartUs > spriteBudgetUs) return null;
    if (_spriteBytes >= _maxSpriteBytes) {
      // Over the limit: what has not been drawn in the last frame goes (once a
      // frame), and what is left is what is on the screen: no more is made
      // until some of it leaves.
      if (_overLimitScan != _frame) {
        _overLimitScan = _frame;
        _dropSprites((s) => _frame - s.used > 1);
      }
      if (_spriteBytes >= _maxSpriteBytes) return null;
    }
    _baked++;
    // Drawn at the origin, so that it serves wherever such a model stands.
    final recorder = ModelRecorder(trackBounds: true);
    if (o.building case final b?) {
      building(recorder, b, Offset.zero, owner, t, links: o.links);
    } else {
      unit(recorder, o.unit!, Offset.zero, o.lift, owner, t);
    }
    final parts = recorder.finish();
    final SpriteModel? sprite;
    try {
      sprite = SpriteModel.bake(parts, recorder.partBounds, recorder.partPhase, _spriteScale, _frame);
    } catch (_) {
      // No images made on the spot here.
      _spritesWork = false;
      _dropSprites((_) => true);
      return null;
    }
    if (sprite == null) {
      if (_noSprite.length > 2000) _noSprite.clear();
      _noSprite.add(key);
      return null;
    }
    _sprites[key] = sprite;
    _spriteBytes += sprite.bytes;
    _bakedPixels += sprite.bytes ~/ 4;
    return sprite;
  }

  void _play(Canvas canvas, Object key, double t, void Function(Canvas canvas) draw) =>
      _model(key, t, draw).play(canvas, t);

  CachedModel _model(Object key, double t, void Function(Canvas canvas) draw) {
    var model = _cache[key];
    if (model == null) {
      final recorder = ModelRecorder();
      draw(recorder);
      model = _cache[key] = CachedModel(recorder.finish(), _frame);
    }
    model.used = _frame;
    return model;
  }

  static String _linksKey(List<WallLink> links) =>
      links.isEmpty ? '' : links.map((l) => '${l.dx},${l.dy},${l.reach},${l.rise}').join(';');

  static Object _buildingKey(Building b, Offset ground, Color owner, List<WallLink> links) => (
        b.type,
        b.level,
        b.currentHealth,
        b.maxHealth,
        owner.toARGB32(),
        ground.dx,
        ground.dy,
        _linksKey(links),
      );

  /// What a building looks like, wherever it stands.
  static Object _buildingLook(Building b, Color owner, List<WallLink> links) =>
      (b.type, b.level, b.currentHealth, b.maxHealth, owner.toARGB32(), _linksKey(links));

  /// What a land unit looks like, wherever it stands.
  static Object _unitLook(Unit u, double lift, Color owner) =>
      (u.type, u.currentHealth, u.maxHealth, u.actionsLeft, u.maxActions, owner.toARGB32(), lift);

  static Object _unitKey(Unit u, Offset ground, double lift, Color owner) =>
      (u.type, u.currentHealth, u.maxHealth, u.actionsLeft, u.maxActions, owner.toARGB32(), ground.dx, ground.dy, lift);

  /// [building], drawn from pictures of it made before where it looks and
  /// stands the same (the same picture as drawing it anew).
  void cachedBuilding(Canvas canvas, Building b, Offset ground, Color owner, double t,
      {List<WallLink> links = const []}) {
    _play(canvas, _buildingKey(b, ground, owner, links), t, (c) => building(c, b, ground, owner, t, links: links));
  }

  /// What [draw] draws (nothing that moves), played back from a picture of
  /// it made before under the same [key].
  void cachedStill(Canvas canvas, Object key, void Function(Canvas canvas) draw) =>
      _play(canvas, key, 0, draw);

  /// The model of [o] (a building or unit standing still) in [owner]'s
  /// colour, from pictures made before: what [cachedBuilding] and
  /// [cachedUnit] draw, remembered on the object for the next frames. Once
  /// the zoom has settled ([beginFrame]'s sprites) from an image made before,
  /// unless [sprites] is false (the scene is drawn scaled or shifted around
  /// it).
  void cachedObject(Canvas canvas, SceneObject o, Color owner, double t, {bool sprites = true}) {
    final slot = o.drawn;
    final colour = owner.toARGB32();
    final grid = sprites ? _grid : null;
    if (grid != null) {
      if (slot is _Drawn && slot.colour == colour && slot.sprite != null && slot.spriteScale == _spriteScale) {
        final sprite = slot.sprite!;
        if (!sprite.disposed) {
          sprite.used = _frame;
          _keepShapes(slot, o, owner, t);
          sprite.play(canvas, o.ground, t, grid, _spritePaint);
          return;
        }
      }
      final sprite = _spriteOf(o, owner, t);
      if (sprite != null) {
        final drawn = _Drawn(colour, slot is _Drawn && slot.colour == colour ? slot.model : null)
          ..sprite = sprite
          ..spriteScale = _spriteScale;
        o.drawn = drawn;
        _keepShapes(drawn, o, owner, t);
        sprite.play(canvas, o.ground, t, grid, _spritePaint);
        return;
      }
    }
    if (slot is _Drawn && slot.colour == colour) {
      final model = slot.model;
      if (model != null && !model.disposed) {
        model.used = _frame;
        model.play(canvas, t);
        return;
      }
    }
    final model = _shapes(o, owner, t);
    if (model == null) {
      unit(canvas, o.unit!, o.ground, o.lift, owner, t);
      return;
    }
    o.drawn = _Drawn(colour, model);
    model.play(canvas, t);
  }

  /// What the pictures of the model of [o] drawn as shapes are kept under;
  /// null for what is drawn anew every frame (aircraft, ships).
  Object? _shapesKey(SceneObject o, Color owner) {
    if (o.kind == SceneKind.building) return _buildingKey(o.building!, o.ground, owner, o.links);
    if (o.unit case final u? when !u.isAir && !u.isNaval) return _unitKey(u, o.ground, o.lift, owner);
    return null;
  }

  /// The pictures of the model of [o] drawn as shapes (made if there are none
  /// yet); null for what is drawn anew every frame (aircraft, ships).
  CachedModel? _shapes(SceneObject o, Color owner, double t) {
    final key = _shapesKey(o, owner);
    if (key == null) return null;
    if (o.building case final b?) {
      return _model(key, t, (c) => building(c, b, o.ground, owner, t, links: o.links));
    }
    final u = o.unit!;
    return _model(key, t, (c) => unit(c, u, o.ground, o.lift, owner, t));
  }

  /// [o] is drawn from a sprite: its shapes are kept from being dropped (and
  /// found again for an object made anew, as the scene is when something
  /// about it changes), and made if there are none: a few a frame, within the
  /// time of the frame for sprites ([_warmPerFrame]).
  void _keepShapes(_Drawn slot, SceneObject o, Color owner, double t) {
    final model = slot.model;
    if (model != null && !model.disposed) {
      model.used = _frame;
      return;
    }
    final key = _shapesKey(o, owner);
    if (key == null) return;
    final known = _cache[key];
    if (known != null) {
      known.used = _frame;
      slot.model = known;
      return;
    }
    if (_warmed >= _warmPerFrame || _watch.elapsedMicroseconds - _frameStartUs > spriteBudgetUs) return;
    _warmed++;
    slot.model = _shapes(o, owner, t);
  }

  /// Whether [o] has its model of shapes at hand (for tests).
  bool hasShapes(SceneObject o) => switch (o.drawn) {
        final _Drawn d => d.model != null && !d.model!.disposed,
        _ => false,
      };

  /// [unit] the same way; aircraft and ships, which move all the time, are
  /// drawn anew.
  void cachedUnit(Canvas canvas, Unit u, Offset ground, double lift, Color owner, double t) {
    if (u.isAir || u.isNaval) {
      unit(canvas, u, ground, lift, owner, t);
      return;
    }
    _play(canvas, _unitKey(u, ground, lift, owner), t, (c) => unit(c, u, ground, lift, owner, t));
  }

  void dispose() {
    for (final l in _labels.values) {
      l.dispose();
    }
    _labels.clear();
    for (final m in _cache.values) {
      m.dispose();
    }
    _cache.clear();
    _dropSprites((_) => true);
  }
}

enum _Weapon { none, spear, pitchfork, axe, pick, banner, bow, sword, musket, plan }

enum _Hat { none, straw, helmet, plume, tricorn }

/// What [ModelPainter.cachedObject] remembers on a scene object: the pictures
/// of its model, and the sprite it was last drawn from.
class _Drawn {
  final int colour;
  CachedModel? model;
  SpriteModel? sprite;
  double spriteScale = 0;

  _Drawn(this.colour, this.model);
}
