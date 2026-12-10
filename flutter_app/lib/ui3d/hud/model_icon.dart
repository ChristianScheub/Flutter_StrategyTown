// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../render/models.dart';
import '../theme/ui3d_theme.dart';

/// A unit or building drawn with the same models as the map, for portraits
/// and buttons of the HUD (instead of emoji, which look different on every
/// platform and not like the map).
class ModelIcon extends StatelessWidget {
  final UnitType? unitType;
  final BuildingType? buildingType;
  final Color owner;
  final double size;

  const ModelIcon.unit(UnitType type, {super.key, this.owner = Ui3dTheme.ownColor, this.size = 40})
      : unitType = type,
        buildingType = null;

  const ModelIcon.building(BuildingType type, {super.key, this.owner = Ui3dTheme.ownColor, this.size = 40})
      : buildingType = type,
        unitType = null;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        // Its own layer, marked complex and still: the engine keeps it as a
        // raster instead of drawing the model's paths again every frame.
        child: RepaintBoundary(
          child: CustomPaint(isComplex: true, painter: _ModelIconPainter(unitType, buildingType, owner)),
        ),
      );
}

@visibleForTesting
void debugDrawModelIcon(Canvas canvas, Size size, {UnitType? unit, BuildingType? building}) =>
    _ModelIconPainter.draw(canvas, size, unit, building, const Color(0xFF3B82F6));

class _ModelIconPainter extends CustomPainter {
  final UnitType? unitType;
  final BuildingType? buildingType;
  final Color owner;

  _ModelIconPainter(this.unitType, this.buildingType, this.owner);

  // Render-only caches: one model painter and one default model per type,
  // never tied to a game (bounded by the enums).
  static final _models = ModelPainter();
  static final _units = <UnitType, Unit>{};
  static final _buildings = <BuildingType, Building>{};
  static final _broken = <Object?>{};
  static const _at = Position(x: 0, y: 0);

  @override
  void paint(Canvas canvas, Size size) {
    final key = unitType ?? buildingType;
    if (_broken.contains(key)) return;
    try {
      draw(canvas, size, unitType, buildingType, owner);
    } catch (_) {
      // A model that cannot be made out of context (such as the virtual
      // tower units): the icon stays empty and is not tried again.
      _broken.add(key);
    }
  }

  /// Draws the icon, throwing if the model cannot be made (the widget
  /// swallows that; tests call this directly to see every type draws).
  static void draw(Canvas canvas, Size size, UnitType? u, BuildingType? b, Color owner) {
    // Model sizes in base pixels (see SceneLayout): units stand about 30
    // high, buildings about 60 wide and high.
    final unit = u == null ? null : _units[u] ??= UnitFactory.createUnit(u, _at, ownerID: '');
    final naval = (unit?.isNaval ?? false) || (unit?.isAir ?? false);
    final box = u == null ? 62.0 : (naval ? 42.0 : 28.0);
    final k = size.shortestSide / box;
    canvas.save();
    canvas.translate(size.width / 2, size.height * (u == null ? 0.8 : (naval ? 0.76 : 0.96)));
    canvas.scale(k);
    try {
      if (unit != null) {
        _models.unit(canvas, unit, Offset.zero, 0, owner, 0, marks: false);
      } else if (b != null) {
        final building = _buildings[b] ??= Building.create(b, _at, ownerID: '');
        _models.building(canvas, building, Offset.zero, owner, 0);
      }
    } finally {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ModelIconPainter old) =>
      old.unitType != unitType || old.buildingType != buildingType || old.owner != owner;
}

/// Wood, stone, iron and food as small drawings in the look of the map.
class ResourceIcon extends StatelessWidget {
  final ResourceType type;
  final double size;

  const ResourceIcon(this.type, {super.key, this.size = 16});

  @override
  Widget build(BuildContext context) => SizedBox.square(
      dimension: size, child: RepaintBoundary(child: CustomPaint(isComplex: true, painter: _ResourcePainter(type))));
}

class _ResourcePainter extends CustomPainter {
  final ResourceType type;

  _ResourcePainter(this.type);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.shortestSide / 24);
    final p = Paint()..isAntiAlias = true;
    final line = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    switch (type) {
      case ResourceType.wood:
        // Two logs, cut ends to the front.
        for (final (dx, dy) in const [(0.0, 6.0), (5.0, -1.0)]) {
          final r = RRect.fromRectAndRadius(Rect.fromLTWH(3 + dx * 0.2, 8 + dy, 15, 7), const Radius.circular(3.5));
          p.color = const Color(0xFF8B5A2B);
          canvas.drawRRect(r, p);
          p.color = const Color(0xFF6B4423);
          canvas.drawRect(Rect.fromLTWH(r.left + 3, r.top + 4.6, r.width - 6, 1.2), p);
          final end = Offset(r.right - 2.5, r.center.dy);
          p.color = const Color(0xFFE2B87A);
          canvas.drawOval(Rect.fromCenter(center: end, width: 6, height: 7), p);
          line
            ..strokeWidth = 0.9
            ..color = const Color(0xFFA87A45);
          canvas.drawOval(Rect.fromCenter(center: end, width: 3, height: 3.6), line);
        }
      case ResourceType.stone:
        final top = Path()
          ..moveTo(4, 11)
          ..lineTo(10, 6)
          ..lineTo(18, 7)
          ..lineTo(21, 12)
          ..lineTo(13, 14)
          ..close();
        final left = Path()
          ..moveTo(4, 11)
          ..lineTo(13, 14)
          ..lineTo(13, 21)
          ..lineTo(5, 18)
          ..close();
        final right = Path()
          ..moveTo(13, 14)
          ..lineTo(21, 12)
          ..lineTo(20, 18)
          ..lineTo(13, 21)
          ..close();
        canvas.drawPath(top, p..color = const Color(0xFFD9D2C6));
        canvas.drawPath(left, p..color = const Color(0xFFADA394));
        canvas.drawPath(right, p..color = const Color(0xFF857B6E));
      case ResourceType.iron:
        // An ingot with a bright top.
        final top = Path()
          ..moveTo(6, 10)
          ..lineTo(17, 8)
          ..lineTo(21, 11)
          ..lineTo(10, 13.5)
          ..close();
        final front = Path()
          ..moveTo(10, 13.5)
          ..lineTo(21, 11)
          ..lineTo(20, 17)
          ..lineTo(8, 19.5)
          ..close();
        final side = Path()
          ..moveTo(6, 10)
          ..lineTo(10, 13.5)
          ..lineTo(8, 19.5)
          ..lineTo(3, 15.5)
          ..close();
        canvas.drawPath(top, p..color = const Color(0xFFC9D3DC));
        canvas.drawPath(front, p..color = const Color(0xFF7C8A96));
        canvas.drawPath(side, p..color = const Color(0xFF5C6873));
        canvas.drawLine(
            const Offset(9, 10.6),
            const Offset(16, 9.4),
            line
              ..strokeWidth = 1
              ..color = const Color(0xFFFFFFFF));
      case ResourceType.food:
        // A sheaf of wheat.
        line
          ..strokeWidth = 1.4
          ..color = const Color(0xFFB8862B);
        for (final dx in const [-4.0, 0.0, 4.0]) {
          canvas.drawLine(const Offset(12, 22), Offset(12 + dx, 9), line);
        }
        p.color = const Color(0xFFE8B84A);
        for (final dx in const [-4.0, 0.0, 4.0]) {
          for (var k = 0; k < 3; k++) {
            final c = Offset(12 + dx * (1 - k * 0.08), 9 - k * 2.6);
            canvas.drawOval(Rect.fromCenter(center: c.translate(-1.1, 0), width: 2.4, height: 3.6), p);
            canvas.drawOval(Rect.fromCenter(center: c.translate(1.1, 0), width: 2.4, height: 3.6), p);
          }
        }
        p.color = const Color(0xFFC8962E);
        canvas.drawRect(const Rect.fromLTWH(8.5, 15, 7, 2), p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ResourcePainter old) => old.type != type;
}
