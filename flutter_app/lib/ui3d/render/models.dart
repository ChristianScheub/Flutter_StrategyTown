import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import '../theme/ui3d_theme.dart';
import 'model_cache.dart';
import 'scene.dart' show SceneKind, SceneObject, WallLink;
import 'scene_detail.dart';
import 'sprite_cache.dart';

part 'land_unit_models.dart';
part 'special_models.dart';
part 'air_sea_models.dart';
part 'civil_unit_models.dart';
part 'building_details.dart';
part 'sailing_ships.dart';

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

  static const Color _stone = Color(0xFFADA597);
  static const Color _stoneDark = Color(0xFF8D857A);
  static const Color _wood = Color(0xFF80603F);
  static const Color _plaster = Color(0xFFD8CDB4);
  static const Color _roofRed = Color(0xFF8E5341);
  static const Color _roofSlate = Color(0xFF585E63);
  static const Color _roofThatch = Color(0xFFA98F58);
  static const Color _roofCopper = Color(0xFF5F7A70);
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


  void _fill(Canvas canvas, List<Offset> pts, Color c) {
    _p
      ..style = PaintingStyle.fill
      ..color = c;
    canvas.drawPath(Path()..addPolygon(pts, true), _p);
  }

  /// The camera is so far out that the fine details of the land units cannot be seen (set in [beginFrame]).
  bool _far = false;

  /// Whether the fine work of buildings and ships (courses, tiles, windows,
  /// planks) is drawn: not from further out than the soldiers' small parts.
  bool get _fine => !_far;

  /// While a land unit is drawn from far: hair lines are left out.
  bool _noHairLines = false;

  void _stroke(Canvas canvas, Offset a, Offset b, Color c, double w) {
    if (_noHairLines && w < 0.75) return;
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
    _tiles(canvas, o.p(x0, y1, h), o.p(x1, y1, h), r0, r1);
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
    _tiles(canvas, o.p(x1, y0, h), o.p(x1, y1, h), r0, r1);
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
    _tiles(canvas, o.p(x0, y1, h), o.p(x1, y1, h), apex, apex);
    _tiles(canvas, o.p(x1, y0, h), o.p(x1, y1, h), apex, apex);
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
    const roof = _roofRed;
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
        // A long plank store with a wide loading gate and a crane beam.
        _groundShadow(canvas, o, 0.34, 0.2, 14);
        _box(canvas, o, 0.34, 0.2, 13, _wood);
        _courses(canvas, o, 0.34, 0.2, 13, step: 2.6);
        _door(canvas, o, 0.2, -0.17, 0.09, 0, 10);
        _stroke(canvas, o.p(-0.04, 0.203, 0), o.p(-0.04, 0.203, 10), _wood, 0.9);
        _gable(canvas, o, 0.34, 0.2, 13, 8, _roofSlate, _wood);
        _stroke(canvas, o.p(0.34, 0, 18), o.p(0.5, 0, 18), _dark, 1.6);
        _stroke(canvas, o.p(0.34, 0, 13), o.p(0.45, 0, 18), _dark, 0.9);
        _stroke(canvas, o.p(0.48, 0, 18), o.p(0.48, 0, 8), _dark, 0.5);
        _box(canvas, _Iso(o.p(0.48, 0), o.s), 0.045, 0.045, 4, _roofThatch, z0: 5);
        _box(canvas, _Iso(o.p(0.18, 0.31), o.s), 0.06, 0.05, 4, _roofThatch);
        _flag(canvas, o.p(-0.34, 0, 17), owner, t, height: 10);
        top = 26;
      case BuildingType.barracks:
        // A long stone hall with its training yard: a post to strike at and
        // a rack of spears.
        final hall = _Iso(o.p(-0.03, -0.12), o.s);
        _groundShadow(canvas, hall, 0.4, 0.15, 12);
        _box(canvas, hall, 0.4, 0.15, 11, _stone);
        _courses(canvas, hall, 0.4, 0.15, 11);
        _windows(canvas, hall, 0.4, 0.15, 4, front: 5, side: 1);
        _door(canvas, hall, 0.15, -0.045, 0.045, 0, 8);
        _gable(canvas, hall, 0.4, 0.15, 11, 7, _roofRed, _stone);
        _flag(canvas, hall.p(-0.4, 0, 16), owner, t, height: 12);
        final post = o.p(0.24, 0.26);
        _stroke(canvas, post, post.translate(0, -8 * o.s), _wood, 1.8);
        _stroke(canvas, post.translate(-3 * o.s, -6 * o.s), post.translate(3 * o.s, -6 * o.s), _wood, 1.4);
        for (final y in const [0.18, 0.34]) {
          _stroke(canvas, o.p(-0.22, y), o.p(-0.22, y, 5), _wood, 1.2);
        }
        _stroke(canvas, o.p(-0.22, 0.16, 4), o.p(-0.22, 0.36, 4), _wood, 1.2);
        for (final y in const [0.21, 0.26, 0.31]) {
          _stroke(canvas, o.p(-0.19, y), o.p(-0.25, y, 9), _steel, 0.7);
        }
        top = 24;
      case BuildingType.defensiveTower:
        _groundShadow(canvas, o, 0.15, 0.15, 30);
        _box(canvas, o, 0.15, 0.15, 27, _stone);
        _courses(canvas, o, 0.15, 0.15, 27);
        _door(canvas, o, 0.15, -0.05, 0.05, 0, 7);
        _door(canvas, o, 0.15, -0.03, 0.03, 15, 20);
        _box(canvas, o, 0.19, 0.19, 4, _stoneDark, z0: 27);
        _crenels(canvas, o, 0.19, 0.19, 31, _stoneDark, n: 3);
        _flag(canvas, o.p(0, 0, 31), owner, t);
        top = 45;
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
        _hip(canvas, o, 0.26, 0.2, 15, 9, _roofCopper);
        top = 28;
      case BuildingType.university:
        _groundShadow(canvas, o, 0.3, 0.22, 22);
        _box(canvas, o, 0.3, 0.22, 20, _plaster);
        _windows(canvas, o, 0.3, 0.22, 4, front: 0, side: 3);
        _windows(canvas, o, 0.3, 0.22, 12, front: 0, side: 3);
        for (var i = 0; i < 3; i++) {
          _door(canvas, o, 0.22, -0.22 + i * 0.18, -0.14 + i * 0.18, 11, 16, const Color(0xFF34495E));
        }
        _door(canvas, o, 0.22, -0.05, 0.05, 0, 9);
        _hip(canvas, o, 0.3, 0.22, 20, 6, _roofSlate);
        // dome
        final c = o.p(0, 0, 27);
        _p.color = _roofCopper;
        canvas.drawArc(Rect.fromCenter(center: c, width: 16 * o.s, height: 16 * o.s), math.pi, math.pi, true, _p);
        _p.color = const Color(0xFF86A197);
        canvas.drawArc(Rect.fromCenter(center: c.translate(-2 * o.s, 0), width: 8 * o.s, height: 12 * o.s), math.pi,
            math.pi, true, _p);
        _flag(canvas, c.translate(0, -8 * o.s), owner, t, height: 8);
        top = 42;
      case BuildingType.sawmill:
        _groundShadow(canvas, o, 0.24, 0.18, 12);
        _box(canvas, o, 0.24, 0.18, 11, _wood);
        _courses(canvas, o, 0.24, 0.18, 11, step: 2.6);
        _doorRight(canvas, o, 0.24, -0.08, 0.08, 0, 8);
        _gable(canvas, o, 0.24, 0.18, 11, 8, roof, _wood);
        _saw(canvas, o.p(-0.05, 0.36, 6), 5 * o.s, t);
        _logs(canvas, o.p(0.3, 0.3), o.s);
        top = 22;
      case BuildingType.mill:
        _groundShadow(canvas, o, 0.14, 0.14, 26);
        _box(canvas, o, 0.14, 0.14, 24, _plaster);
        _windows(canvas, o, 0.14, 0.14, 9, front: 1, side: 1);
        _door(canvas, o, 0.14, -0.04, 0.04, 0, 7);
        _cone(canvas, o, 0.17, 24, 10, roof);
        _sails(canvas, o.p(0.05, 0.2, 22), 17 * o.s, t);
        top = 40;
      case BuildingType.masonsLodge:
        _groundShadow(canvas, o, 0.24, 0.18, 12);
        _box(canvas, o, 0.24, 0.18, 11, _stoneDark);
        _courses(canvas, o, 0.24, 0.18, 11, step: 2.8);
        _windows(canvas, o, 0.24, 0.18, 4, front: 0, side: 1);
        _door(canvas, o, 0.18, -0.05, 0.05, 0, 7);
        _gableY(canvas, o, 0.24, 0.18, 11, 8, _roofSlate, _stoneDark);
        for (final x in const [-0.24, 0.0]) {
          _stroke(canvas, o.p(x, 0.27), o.p(x, 0.27, 19), _wood, 1.2);
        }
        _stroke(canvas, o.p(-0.27, 0.27, 9), o.p(0.03, 0.27, 9), _roofThatch, 1.8);
        _stroke(canvas, o.p(-0.27, 0.27, 17), o.p(0.03, 0.27, 17), _roofThatch, 1.8);
        _stroke(canvas, o.p(-0.24, 0.27, 9), o.p(0.0, 0.27, 17), _wood, 0.7);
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
        _courses(canvas, o, 0.45, 0.13, 12, step: 3);
        // Piers between the gates and the walkway on the crest.
        for (final x in const [-0.45, -0.15, 0.15, 0.45]) {
          _box(canvas, _Iso(o.p(x, 0.13), o.s), 0.03, 0.035, 14, _stoneDark);
        }
        _box(canvas, o, 0.45, 0.06, 2, _stoneDark, z0: 12);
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
        // A single stretch of wall: a walk with merlons on both sides between
        // two pillars.
        _groundShadow(canvas, o, 0.42, 0.11, 12);
        _box(canvas, o, 0.36, 0.09, 11, _stone, top: _stoneDark);
        _courses(canvas, o, 0.36, 0.09, 11, step: 2.8);
        for (final y in const [-0.075, 0.075]) {
          for (var i = 0; i < 4; i++) {
            _box(canvas, _Iso(o.p(-0.24 + i * 0.16, y, 11), o.s), 0.042, 0.018, 3.5, _stone);
          }
        }
        for (final x in const [-0.4, 0.4]) {
          final pillar = _Iso(o.p(x, 0), o.s);
          _box(canvas, pillar, 0.075, 0.13, 16, _stone);
          _courses(canvas, pillar, 0.075, 0.13, 16, step: 2.8);
          _box(canvas, pillar, 0.09, 0.145, 2, _stoneDark, z0: 16);
        }
        _fill(canvas, [o.p(-0.06, 0.092, 9), o.p(0.06, 0.092, 9), o.p(0.06, 0.092, 5), o.p(-0.06, 0.092, 5)], _shade(owner, 0.8));
        top = 20;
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
        _gable(canvas, h, 0.16, 0.12, 9, 5, _roofSlate, const Color(0xFF9DA4A8));
        _doorRight(canvas, h, 0.16, -0.07, 0.07, 0, 7, const Color(0xFF3C4246));
        final mast = o.p(0.34, -0.3), tip = mast.translate(0, -15 * o.s);
        _stroke(canvas, mast, tip, _dark, 0.9);
        _fill(canvas, [tip, tip.translate(10, 2), tip.translate(9, 4), tip.translate(0, 4)], const Color(0xFFB5764C));
        _flag(canvas, h.p(-0.16, 0, 14), owner, t, height: 8);
        top = 24;
      case BuildingType.housing:
        // A few small houses, more with each level, back ones first.
        final homes = [(-0.2, -0.18), (0.18, -0.16), (-0.02, 0.16), if (level >= 2) (0.26, 0.2), if (level >= 3) (-0.28, 0.22)]
          ..sort((a, b) => (a.$1 + a.$2).compareTo(b.$1 + b.$2));
        for (final (x, y) in homes) {
          final h = _Iso(o.p(x, y), o.s);
          _groundShadow(canvas, h, 0.1, 0.09, 8);
          _box(canvas, h, 0.1, 0.09, 8, _plaster);
          _windows(canvas, h, 0.1, 0.09, 2.5, front: 0, side: 1, tall: 3);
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
        _gable(canvas, o, 0.32, 0.24, 19, 8, _roofCopper, _plaster);
        _flag(canvas, o.p(0, 0, 27), owner, t, height: 10);
        top = 40;
      case BuildingType.arena:
        // An oval of stone with two rows of arches outside and tiers of seats
        // round the sand.
        _groundShadow(canvas, o, 0.42, 0.42, 14);
        Offset at(double r, int i, double z) =>
            o.p(r * math.cos(i / 24 * 2 * math.pi), r * math.sin(i / 24 * 2 * math.pi), z);
        List<Offset> ring(double r, double z) => [for (var i = 0; i < 24; i++) at(r, i, z)];
        for (var i = 0; i < 24; i++) {
          _fill(canvas, [at(0.42, i, 0), at(0.42, i + 1, 0), at(0.42, i + 1, 15), at(0.42, i, 15)],
              _shade(_stone, 0.78 + 0.22 * math.sin(i / 24 * 2 * math.pi)));
        }
        _fill(canvas, ring(0.42, 15), _stone);
        _fill(canvas, ring(0.37, 13), _shade(_stone, 0.72));
        _fill(canvas, ring(0.31, 9), _shade(_stone, 0.9));
        _fill(canvas, ring(0.25, 6), _shade(_stone, 0.7));
        _fill(canvas, ring(0.19, 3), const Color(0xFFBCA676));
        // Arches on the half of the wall that is seen (angles -45° to 135°).
        final arches = Path();
        for (var i = -2; i <= 8; i++) {
          for (final z in const [1.0, 8.0]) {
            _segment(arches, at(0.421, i, z), at(0.421, i, z + 3.6));
          }
        }
        _lines(canvas, arches, const Color(0xFF332D28), 2.2 * o.s);
        final ledge = Path();
        for (var i = -3; i < 9; i++) {
          _segment(ledge, at(0.421, i, 7), at(0.421, i + 1, 7));
        }
        _lines(canvas, ledge, const Color(0xFFC6BEAE), 0.9);
        _flag(canvas, o.p(0.3, -0.3, 15), owner, t, height: 10);
        top = 28;
      case BuildingType.granary:
        // A broad thatched store raised on stone feet, sacks before it.
        _groundShadow(canvas, o, 0.34, 0.24, 18);
        for (final (x, y) in const [(-0.26, -0.16), (0.26, -0.16), (-0.26, 0.16), (0.0, 0.16), (0.26, 0.16)]) {
          _box(canvas, _Iso(o.p(x, y), o.s), 0.045, 0.045, 5, _stoneDark);
        }
        _box(canvas, o, 0.31, 0.21, 11, _wood, z0: 5);
        _courses(canvas, o, 0.31, 0.21, 11, z0: 5, step: 2.4);
        _door(canvas, o, 0.21, -0.07, 0.07, 5, 13);
        _gable(canvas, o, 0.31, 0.21, 16, 12, _roofThatch, _wood, over: 0.08);
        for (final (x, y) in const [(-0.2, 0.32), (-0.1, 0.35), (0.16, 0.33)]) {
          final sack = o.p(x, y);
          _p
            ..style = PaintingStyle.fill
            ..color = const Color(0xFFB3A27C);
          canvas.drawOval(Rect.fromCenter(center: sack.translate(0, -3 * o.s), width: 5.5 * o.s, height: 6.5 * o.s), _p);
          _stroke(canvas, sack.translate(-1.2 * o.s, -6 * o.s), sack.translate(1.2 * o.s, -6 * o.s), const Color(0xFF6B5B3D), 1);
        }
        _flag(canvas, o.p(-0.31, 0, 28), owner, t, height: 9);
        top = 36;
      case BuildingType.lighthouse:
        // A tall white tower with red bands and a light on top.
        _groundShadow(canvas, o, 0.14, 0.14, 30);
        _box(canvas, o, 0.16, 0.16, 6, _stone);
        _box(canvas, o, 0.11, 0.11, 24, const Color(0xFFDDD8CC), z0: 6);
        for (final z in [10.0, 20.0]) {
          _box(canvas, o, 0.115, 0.115, 5, const Color(0xFF94534A), z0: z);
        }
        _box(canvas, o, 0.14, 0.14, 2, _dark, z0: 30);
        final light = o.p(0, 0, 35);
        _p.color = const Color(0xE6E8D699);
        canvas.drawCircle(light, 5 * o.s, _p);
        _cone(canvas, o, 0.1, 38, 6, _roofSlate);
        top = 46;
      case BuildingType.laserDefence:
        // A long emitter on a turntable, its two insulators behind.
        _groundShadow(canvas, o, 0.3, 0.28, 16);
        _box(canvas, o, 0.3, 0.28, 5, _stone);
        _courses(canvas, o, 0.3, 0.28, 5, step: 2.4);
        for (final (x, y) in const [(-0.2, -0.16), (-0.2, 0.16)]) {
          final foot = o.p(x, y, 5);
          _stroke(canvas, foot, foot.translate(0, -13 * o.s), _steel, 2);
          final discs = Path();
          for (var i = 1; i <= 4; i++) {
            final c = foot.translate(0, -i * 2.8 * o.s);
            _segment(discs, c.translate(-2.6 * o.s, 0), c.translate(2.6 * o.s, 0));
          }
          _lines(canvas, discs, const Color(0xFF5A4038), 1.4);
        }
        _box(canvas, o, 0.14, 0.14, 4, _dark, z0: 5);
        _box(canvas, o, 0.09, 0.09, 8, _steel, z0: 9);
        final back = o.p(-0.14, 0, 17), tip = o.p(0.28, 0, 26);
        _stroke(canvas, back, tip, const Color(0xFF4A5157), 7 * o.s);
        _stroke(canvas, back.translate(0, -1.6 * o.s), tip.translate(0, -1.6 * o.s), const Color(0xFF7D868D), 2 * o.s);
        for (final f in const [0.3, 0.55, 0.8]) {
          final c = Offset.lerp(back, tip, f)!;
          _stroke(canvas, c.translate(1.5 * o.s, -4 * o.s), c.translate(-1.5 * o.s, 4 * o.s), _dark, 1.6);
        }
        _p
          ..style = PaintingStyle.fill
          ..color = _dark;
        canvas.drawCircle(tip, 4 * o.s, _p);
        _p.color = const Color(0xFF9BB8B0);
        canvas.drawCircle(tip, 2.2 * o.s, _p);
        _flag(canvas, o.p(0.26, -0.24, 5), owner, t, height: 10);
        top = 34;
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
            _door(canvas, o, 0.22, -0.27 + i * 0.12, -0.2 + i * 0.12, 4 + row * 5, 7.5 + row * 5, i.isEven ? const Color(0xFFA9C4BC) : const Color(0xFF7F9BB0));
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
    _courses(canvas, o, 0.2, 0.2, h);
    _windows(canvas, o, 0.2, 0.2, 12, front: 0, side: 2);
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
    _box(canvas, o, ax, ay, 8, i.isEven ? _plaster : const Color(0xFFCDBD9C));
    _windows(canvas, o, ax, ay, 2.5, front: 0, side: 1, tall: 3);
    _door(canvas, o, ay, -0.02, 0.03, 0, 5);
    if (i.isEven) {
      _gable(canvas, o, ax, ay, 8, 6, roof, _plaster);
    } else {
      _gableY(canvas, o, ax, ay, 8, 6, roof, const Color(0xFFCDBD9C));
    }
  }

  double _farm(Canvas canvas, _Iso o, Color owner, double t) {
    // field rows along x
    const rows = 6;
    for (var i = 0; i < rows; i++) {
      final y0 = -0.42 + i * 0.84 / rows, y1 = y0 + 0.84 / rows;
      _fill(canvas, [o.p(-0.42, y0, 0.5), o.p(0.42, y0, 0.5), o.p(0.42, y1, 0.5), o.p(-0.42, y1, 0.5)],
          i.isEven ? const Color(0xFFBDA562) : const Color(0xFFA2904F));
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
    _box(canvas, barn, 0.13, 0.11, 9, const Color(0xFF854A3A));
    _courses(canvas, barn, 0.13, 0.11, 9, step: 2.2);
    _door(canvas, barn, 0.11, -0.04, 0.04, 0, 6, const Color(0xFF5A2418));
    _gable(canvas, barn, 0.13, 0.11, 9, 6, _roofThatch, const Color(0xFF854A3A));
    _flag(canvas, barn.p(0.13, 0, 9), owner, t, height: 8);
    return 18;
  }

  double _mine(Canvas canvas, _Iso o, Color owner, double t) {
    // A tunnel mouth in a timber frame in a mound of rock, a cart and ore.
    _groundShadow(canvas, o, 0.34, 0.1, 14);
    _fill(canvas, [o.p(-0.42, 0.04), o.p(-0.3, -0.12, 15), o.p(-0.1, -0.1, 24), o.p(0.14, -0.14, 20), o.p(0.4, -0.05, 6),
      o.p(0.42, 0.04)], const Color(0xFF857E72));
    _fill(canvas, [o.p(-0.1, -0.1, 24), o.p(0.14, -0.14, 20), o.p(0.4, -0.05, 6), o.p(0.42, 0.04), o.p(0.1, 0.04, 14)],
        const Color(0xFF6C665C));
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
    final stalls = [(-0.22, -0.18, const Color(0xFF95564A)), (0.2, -0.2, const Color(0xFF5E7283)), (0.0, 0.18, _shade(owner, 0.75))];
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
            k.isEven ? c : const Color(0xFFD6CDB8));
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
    _courses(canvas, o, 0.16, 0.16, 22);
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
    _courses(canvas, o, 0.08, 0.08, h);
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

  /// Set while a sailing ship is drawn for its sprite: the sprite is moved on
  /// the water as a whole.
  bool _noBob = false;

  /// The sailing ships have much fine work, so a still one is drawn from a
  /// sprite like the buildings.
  static bool _isSailing(UnitType type) => switch (type) {
        UnitType.scoutBoat || UnitType.fishingBoat || UnitType.warship || UnitType.galleon => true,
        _ => false,
      };

  /// How far a ship has risen or sunk on the waves at [t].
  static double _bob(Unit u, double t) => 0.8 * math.sin(t * 1.6 + (u.id.hashCode % 100) / 100 * math.pi * 2);

  /// Draws [u] standing at [ground] ([lift] pixels above it when flying).
  /// [marks]: health bar and action dots (left out for icons).
  void unit(Canvas canvas, Unit u, Offset ground, double lift, Color owner, double t, {bool marks = true}) {
    final phase = (u.id.hashCode % 100) / 100 * math.pi * 2;
    double top;
    if (u.isAir) {
      final up = lift + 2 * math.sin(t * 2 + phase);
      top = _aircraft(canvas, u.type, ground, up, owner, t) ?? _plane(canvas, u.type, ground, up, owner, t);
    } else if (u.isNaval) {
      final at = ground.translate(0, _noBob ? 0 : _bob(u, t));
      top = _vessel(canvas, u.type, at, owner, t) ?? _ship(canvas, u.type, at, owner, t);
    } else {
      _noHairLines = _far;
      top = _landUnit(canvas, u.type, ground, owner, t);
      _noHairLines = false;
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
        return _mounted(canvas, type, g, owner);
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
      default:
        return _civilUnit(canvas, type, g, owner, t);
    }
  }

  double _ship(Canvas canvas, UnitType type, Offset g, Color owner, double t) =>
      // what has no drawing of its own is a sailing ship
      _ownShip(canvas, type, g, owner, t) ?? _sailingShip(canvas, type, g, owner, t);

  // Mines ----------------------------------------------------------------------

  void seaMine(Canvas canvas, Offset ground, double t) {
    // A dull steel ball with its horns, low in the water.
    final p = ground.translate(0, -2.5 - 0.8 * math.sin(t * 2));
    _p.color = const Color(0x44FFFFFF);
    canvas.drawOval(Rect.fromCenter(center: ground, width: 13, height: 4.5), _p);
    for (var i = 0; i < 5; i++) {
      final a = math.pi + i * math.pi / 4;
      final horn = p + Offset(math.cos(a) * 5.6, math.sin(a) * 5.2);
      _stroke(canvas, p, horn, const Color(0xFF33363A), 1.3);
      _p.color = const Color(0xFF8A8F93);
      canvas.drawCircle(horn, 0.8, _p);
    }
    _p.color = const Color(0xFF3B4044);
    canvas.drawCircle(p, 4, _p);
    _p.color = const Color(0xFF6B7175);
    canvas.drawCircle(p.translate(-1.2, -1.3), 1.5, _p);
    _stroke(canvas, p.translate(-4, 0.6), p.translate(4, 0.6), const Color(0xFF25282B), 0.8);
    // The water it sits in covers its foot.
    _p.color = const Color(0x886FA8C4);
    canvas.drawOval(Rect.fromCenter(center: ground.translate(0, 0.8), width: 9, height: 2.6), _p);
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
  /// [zoom] sets the level of detail where no sprites are drawn.
  void beginFrame({SpriteGrid? sprites, double? zoom}) {
    _frame++;
    _grid = null;
    _warmed = 0;
    final at = sprites?.zoom ?? zoom;
    if (at != null) _far = at < SceneDetail.unitDetailsFrom;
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
      look = ('building', _fine, _buildingLook(o.building!, owner, o.links));
    } else if (o.unit case final u? when !u.isAir && !u.isNaval) {
      look = ('unit', _unitLook(u, o.lift, owner));
    } else if (o.unit case final u? when _isSailing(u.type)) {
      look = ('ship', _fine, _unitLook(u, o.lift, owner));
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
      _noBob = _isSailing(o.unit!.type);
      unit(recorder, o.unit!, Offset.zero, o.lift, owner, t);
      _noBob = false;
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

  static Object _buildingKey(Building b, Offset ground, Color owner, List<WallLink> links, bool fine) => (
        b.type,
        b.level,
        b.currentHealth,
        b.maxHealth,
        owner.toARGB32(),
        ground.dx,
        ground.dy,
        _linksKey(links),
        fine,
      );

  /// What a building looks like, wherever it stands.
  static Object _buildingLook(Building b, Color owner, List<WallLink> links) =>
      (b.type, b.level, b.currentHealth, b.maxHealth, owner.toARGB32(), _linksKey(links));

  /// What a land unit looks like, wherever it stands.
  Object _unitLook(Unit u, double lift, Color owner) =>
      (u.type, u.currentHealth, u.maxHealth, u.actionsLeft, u.maxActions, owner.toARGB32(), lift, _far);

  Object _unitKey(Unit u, Offset ground, double lift, Color owner) =>
      (u.type, u.currentHealth, u.maxHealth, u.actionsLeft, u.maxActions, owner.toARGB32(), ground.dx, ground.dy, lift, _far);

  /// [building], drawn from pictures of it made before where it looks and
  /// stands the same (the same picture as drawing it anew).
  void cachedBuilding(Canvas canvas, Building b, Offset ground, Color owner, double t,
      {List<WallLink> links = const []}) {
    _play(canvas, _buildingKey(b, ground, owner, links, _fine), t, (c) => building(c, b, ground, owner, t, links: links));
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
    // The owner's colour and the levels of detail the pictures were made for.
    final colour = owner.toARGB32() * 2 + (_far ? 1 : 0);
    final grid = sprites ? _grid : null;
    if (grid != null) {
      if (slot is _Drawn && slot.colour == colour && slot.sprite != null && slot.spriteScale == _spriteScale) {
        final sprite = slot.sprite!;
        if (!sprite.disposed) {
          sprite.used = _frame;
          _keepShapes(slot, o, owner, t);
          sprite.play(canvas, _spriteGround(o, t), t, grid, _spritePaint);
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
        sprite.play(canvas, _spriteGround(o, t), t, grid, _spritePaint);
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

  /// Where the sprite of [o] stands at [t] (a ship moves on the waves).
  static Offset _spriteGround(SceneObject o, double t) => switch (o.unit) {
        final u? when _isSailing(u.type) => o.ground.translate(0, _bob(u, t)),
        _ => o.ground,
      };

  /// What the pictures of the model of [o] drawn as shapes are kept under;
  /// null for what is drawn anew every frame (aircraft, ships).
  Object? _shapesKey(SceneObject o, Color owner) {
    if (o.kind == SceneKind.building) return _buildingKey(o.building!, o.ground, owner, o.links, _fine);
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

/// What [ModelPainter.cachedObject] remembers on a scene object: the pictures
/// of its model, and the sprite it was last drawn from.
class _Drawn {
  final int colour;
  CachedModel? model;
  SpriteModel? sprite;
  double spriteScale = 0;

  _Drawn(this.colour, this.model);
}
