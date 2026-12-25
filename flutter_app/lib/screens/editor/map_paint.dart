import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../ui3d/hud/hud_style.dart';

/// The colours of the players' start places, the first one is the human player's.
const startColors = [
  Color(0xFF5B9BE6), Color(0xFFE08A6F), Color(0xFF8FD48A), Color(0xFFC9A0E8), Color(0xFFF0D36A),
  Color(0xFF7FD1D6), Color(0xFFF2A6C8), Color(0xFFB0C4DE), Color(0xFFD9B38C),
];

const _ground = <GroundKind, Color>{
  GroundKind.grass: Color(0xFF6FA34C),
  GroundKind.water: Color(0xFF2F6F9E),
  GroundKind.mountain: Color(0xFF8B8580),
  GroundKind.iron: Color(0xFF7A6560),
  GroundKind.forest: Color(0xFF2F6B3A),
  GroundKind.stone: Color(0xFFA8A08C),
  GroundKind.food: Color(0xFFD9B44A),
  GroundKind.fish: Color(0xFF3B86B5),
};

/// One tile: a colour and, when it is large enough, a shape of its own, so that the kinds differ without colour too.
void _paintTile(Canvas canvas, Rect r, GroundKind kind) {
  canvas.drawRect(r, Paint()..color = _ground[kind]!);
  final s = r.width;
  if (s < 3) return;
  final p = Paint();
  Path tri(double cx, double cy, double w, double h) => Path()
    ..moveTo(cx, cy - h / 2)
    ..lineTo(cx - w / 2, cy + h / 2)
    ..lineTo(cx + w / 2, cy + h / 2)
    ..close();
  switch (kind) {
    case GroundKind.grass:
      break;
    case GroundKind.water:
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, s * .07)
        ..color = const Color(0x66FFFFFF);
      canvas.drawArc(Rect.fromLTWH(r.left + s * .15, r.top + s * .4, s * .35, s * .25), math.pi, math.pi, false, p);
    case GroundKind.mountain:
      for (final (dx, h, w) in const [(-.18, .6, .55), (.16, .8, .62)]) {
        final cx = r.center.dx + s * dx, top = r.bottom - s * .1 - s * h;
        canvas.drawPath(tri(cx, top + s * h / 2, s * w, s * h), p..color = const Color(0xFF4E4A46));
        canvas.drawPath(tri(cx, top + s * h * .17, s * w * .34, s * h * .34), p..color = Colors.white);
      }
    case GroundKind.iron:
      canvas.drawRect(Rect.fromLTWH(r.left + s * .12, r.top + s * .55, s * .76, s * .3), p..color = const Color(0xFFE8762F));
      canvas.drawRect(Rect.fromLTWH(r.left + s * .28, r.top + s * .2, s * .44, s * .3), p);
    case GroundKind.forest:
      canvas.drawPath(tri(r.center.dx, r.center.dy, s * .65, s * .8), p..color = const Color(0xFF86C276));
    case GroundKind.stone:
      canvas.drawCircle(r.center + Offset(-s * .18, s * .12), s * .22, p..color = const Color(0xFF55504A));
      canvas.drawCircle(r.center + Offset(s * .2, s * .14), s * .18, p);
      canvas.drawCircle(r.center + Offset(s * .03, -s * .18), s * .17, p);
    case GroundKind.food:
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, s * .1)
        ..color = const Color(0xFF6B5216);
      for (final dx in const [-.2, .02, .24]) {
        canvas.drawLine(r.center + Offset(s * dx, s * .25), r.center + Offset(s * (dx + .06), -s * .25), p);
      }
    case GroundKind.fish:
      canvas.drawOval(Rect.fromCenter(center: r.center, width: s * .5, height: s * .3), p..color = const Color(0xFFF3E6B3));
      canvas.drawPath(
          Path()
            ..moveTo(r.center.dx + s * .2, r.center.dy)
            ..lineTo(r.center.dx + s * .42, r.center.dy - s * .18)
            ..lineTo(r.center.dx + s * .42, r.center.dy + s * .18)
            ..close(),
          p);
  }
}

/// How a map fits into a box: square tiles, centred.
({double cell, Offset origin}) mapFit(DrawnMap map, Size size) {
  final cell = math.min(size.width / map.width, size.height / map.height);
  return (cell: cell, origin: Offset((size.width - cell * map.width) / 2, (size.height - cell * map.height) / 2));
}

/// How large the marker of a start is drawn, for tiles of [cell] in a picture of [size].
double markerRadius(double cell, Size size) => math.max(cell * .9, math.min(11.0, size.shortestSide / 9));

/// The whole map with its start places.
class MapPainter extends CustomPainter {
  MapPainter(this.map, {this.selected, this.bad = const {}, this.you});

  final DrawnMap map;

  /// The start chosen to be moved, and the starts something is wrong with.
  final int? selected;
  final Set<int> bad;

  /// The word under the first start (null: none, as in a small preview).
  final String? you;

  @override
  void paint(Canvas canvas, Size size) {
    final (:cell, :origin) = mapFit(map, size);
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        _paintTile(canvas, Rect.fromLTWH(origin.dx + x * cell, origin.dy + y * cell, cell + .5, cell + .5), DrawnMap.legend[map.rows[y][x]]!);
      }
    }
    final radius = markerRadius(cell, size);
    final frame = map.frame;
    for (var i = 0; i < map.starts.length; i++) {
      final (sx, sy) = map.starts[i];
      final c = origin + Offset((sx - frame.originX + .5) * cell, (sy - frame.originY + .5) * cell);
      canvas.drawCircle(c, radius + 2, Paint()..color = bad.contains(i) ? HudStyle.bad : Colors.black87);
      canvas.drawCircle(c, radius - (bad.contains(i) ? 2 : 0), Paint()..color = startColors[i % startColors.length]);
      _text(canvas, '${i + 1}', c, TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: radius * 1.1));
      if (i == 0 && you != null) {
        _text(canvas, ' $you ', c + Offset(0, radius + 10), const TextStyle(color: Colors.white, backgroundColor: Colors.black87, fontWeight: FontWeight.w700, fontSize: 12));
      }
      if (selected == i) {
        canvas.drawCircle(
            c,
            radius + 7,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = Colors.white);
      }
    }
  }

  void _text(Canvas canvas, String text, Offset centre, TextStyle style) {
    // The font of the app: a painter has no theme to take it from.
    final t = TextPainter(text: TextSpan(text: text, style: style.copyWith(fontFamily: 'Roboto')), textDirection: TextDirection.ltr)..layout();
    t.paint(canvas, centre - Offset(t.width / 2, t.height / 2));
    t.dispose();
  }

  @override
  bool shouldRepaint(MapPainter old) =>
      !identical(old.map, map) || old.selected != selected || old.you != you || old.bad.length != bad.length || !old.bad.containsAll(bad);
}

/// A small picture of a map, [side] wide and high.
class MapThumb extends StatelessWidget {
  const MapThumb(this.map, {super.key, this.side = 64});

  final DrawnMap map;
  final double side;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: RepaintBoundary(child: SizedBox(width: side, height: side, child: CustomPaint(painter: MapPainter(map)))),
      );
}

/// The map as large as there is room, with [onTile] for a tap on one of its tiles.
class MapPicture extends StatelessWidget {
  const MapPicture(this.map, {super.key, this.selected, this.bad = const {}, this.onTile, this.onStart, this.startLabel});

  final DrawnMap map;
  final int? selected;
  final Set<int> bad;

  /// A tap on the tile of the frame's coordinates; [reach] is how many tiles a finger covers, [marker] how many the drawn
  /// marker of a start does.
  final void Function(int x, int y, {required int reach, required int marker})? onTile;

  /// For a screen reader: what each start is called, and choosing it.
  final String Function(int start)? startLabel;
  final void Function(int start)? onStart;

  /// Half the size of a target a finger hits.
  static const double _finger = 24;

  @override
  Widget build(BuildContext context) => Semantics(
        label: context.t('editor:mapPicture'),
        container: true,
        explicitChildNodes: true,
        child: LayoutBuilder(builder: (context, c) {
          final size = c.biggest;
          final (:cell, :origin) = mapFit(map, size);
          final frame = map.frame;
          return Stack(children: [
            GestureDetector(
              key: const ValueKey('map-picture'),
              behavior: HitTestBehavior.opaque,
              // A screen reader chooses the starts below, not a place on the picture.
              excludeFromSemantics: true,
              onTapUp: onTile == null
                  ? null
                  : (tap) {
                      final p = tap.localPosition - origin;
                      final x = (p.dx / cell).floor(), y = (p.dy / cell).floor();
                      if (x < 0 || y < 0 || x >= map.width || y >= map.height) return;
                      onTile!(x + frame.originX, y + frame.originY,
                          reach: math.max(2, (_finger / cell).ceil()), marker: math.max(1, (markerRadius(cell, size) / cell).ceil()));
                    },
              child: RepaintBoundary(child: CustomPaint(size: size, painter: MapPainter(map, selected: selected, bad: bad, you: context.t('editor:you')))),
            ),
            // Nothing is drawn here: each start as a thing a screen reader finds and chooses.
            if (startLabel != null)
              for (var i = 0; i < map.starts.length; i++)
                Positioned(
                  left: origin.dx + (map.starts[i].$1 - frame.originX + .5) * cell - _finger,
                  top: origin.dy + (map.starts[i].$2 - frame.originY + .5) * cell - _finger,
                  width: _finger * 2,
                  height: _finger * 2,
                  // Without a child it takes no touches: those go to the picture underneath.
                  child: Semantics(
                      key: ValueKey('start-$i'), button: true, selected: i == selected, label: startLabel!(i), onTap: onStart == null ? null : () => onStart!(i)),
                ),
          ]);
        }),
      );
}
