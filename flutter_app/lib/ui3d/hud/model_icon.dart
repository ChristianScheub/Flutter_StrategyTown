// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../render/building_eras.dart';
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

  /// Whose building it is, for its era (empty: the player who looks).
  final String ownerId;

  const ModelIcon.unit(UnitType type, {super.key, this.owner = Ui3dTheme.ownColor, this.size = 40})
      : unitType = type,
        buildingType = null,
        ownerId = '';

  const ModelIcon.building(BuildingType type,
      {super.key, this.owner = Ui3dTheme.ownColor, this.size = 40, this.ownerId = ''})
      : buildingType = type,
        unitType = null;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        // Its own layer, marked complex and still: the engine keeps it as a
        // raster instead of drawing the model's paths again every frame.
        child: RepaintBoundary(
          child: CustomPaint(
              isComplex: true,
              painter: _ModelIconPainter(unitType, buildingType, owner,
                  buildingType == null ? 0 : BuildingEras.current.styleFor(buildingType!, ownerId))),
        ),
      );
}

/// Paints the model of [unit] or [building] as [ModelIcon] does, for a portrait
/// that frames it its own way. Throws for a model that cannot be made out of
/// context.
void paintModelIcon(Canvas canvas, Size size,
        {UnitType? unit, BuildingType? building, Color owner = Ui3dTheme.ownColor}) =>
    _ModelIconPainter.draw(canvas, size, unit, building, owner);

@visibleForTesting
void debugDrawModelIcon(Canvas canvas, Size size, {UnitType? unit, BuildingType? building, int? era}) =>
    _ModelIconPainter.draw(canvas, size, unit, building, const Color(0xFF3B82F6), era);

class _ModelIconPainter extends CustomPainter {
  final UnitType? unitType;
  final BuildingType? buildingType;
  final Color owner;

  /// The era of the building drawn (0 for a unit).
  final int era;

  _ModelIconPainter(this.unitType, this.buildingType, this.owner, this.era);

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
      draw(canvas, size, unitType, buildingType, owner, era);
    } catch (_) {
      // A model that cannot be made out of context (such as the virtual
      // tower units): the icon stays empty and is not tried again.
      _broken.add(key);
    }
  }

  /// Draws the icon, throwing if the model cannot be made (the widget
  /// swallows that; tests call this directly to see every type draws).
  static void draw(Canvas canvas, Size size, UnitType? u, BuildingType? b, Color owner, [int? era]) {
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
        _models.building(canvas, building, Offset.zero, owner, 0, era: era);
      }
    } finally {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ModelIconPainter old) =>
      old.unitType != unitType || old.buildingType != buildingType || old.owner != owner || old.era != era;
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
        // One ear of wheat on a green stalk with a leaf: slim and upright, so
        // at 18 px it does not read as the trophy that stands for points.
        line
          ..strokeWidth = 1.8
          ..color = const Color(0xFF8FD48A);
        canvas.drawLine(const Offset(12, 23), const Offset(12, 5), line);
        line.strokeWidth = 1.4;
        canvas.drawPath(
            Path()
              ..moveTo(12, 19)
              ..quadraticBezierTo(7, 17, 6, 13),
            line);
        final grain = Paint()
          ..isAntiAlias = true
          ..color = const Color(0xFFD9B45A);
        final rim = Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6
          ..color = const Color(0xFF9C7A2E);
        void kernel(Offset c, double turn) {
          canvas.save();
          canvas.translate(c.dx, c.dy);
          canvas.rotate(turn);
          final r = Rect.fromCenter(center: Offset.zero, width: 4.2, height: 6.2);
          canvas.drawOval(r, grain);
          canvas.drawOval(r, rim);
          canvas.restore();
        }
        for (final y in const [6.5, 10.5, 14.5]) {
          kernel(Offset(9.6, y), -0.49);
          kernel(Offset(14.4, y), 0.49);
        }
        kernel(const Offset(12, 3.6), 0);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ResourcePainter old) => old.type != type;
}
