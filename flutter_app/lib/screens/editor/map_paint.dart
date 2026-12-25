import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../ui3d/hud/hud_style.dart';
import 'map_zoom.dart';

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
  MapPainter(this.map, {this.selected, this.bad = const {}, this.you, this.view});

  final DrawnMap map;

  /// The start chosen to be moved, and the starts something is wrong with.
  final int? selected;
  final Set<int> bad;

  /// The word under the first start (null: none, as in a small preview).
  final String? you;

  /// Where the map is drawn when it can be zoomed (null: all of it, as large as it fits). The markers then keep their size
  /// on the screen, the chosen one stands in a frame round its tile, and large tiles have lines between them.
  final ({double cell, Offset origin})? view;

  /// The largest radius of a marker on a map that is zoomed.
  static const double zoomedRadius = 11;

  @override
  void paint(Canvas canvas, Size size) {
    final (:cell, :origin) = view ?? mapFit(map, size);
    if (!(cell > 0) || size.isEmpty) return;
    final zooming = view != null;
    if (zooming) canvas.clipRect(Offset.zero & size);
    // Only the tiles that are seen.
    int first(double from) => math.max(0, (-from / cell).floor());
    int end(double from, double room, int tiles) => math.min(tiles, ((room - from) / cell).ceil());
    for (var y = first(origin.dy); y < end(origin.dy, size.height, map.height); y++) {
      for (var x = first(origin.dx); x < end(origin.dx, size.width, map.width); x++) {
        _paintTile(canvas, Rect.fromLTWH(origin.dx + x * cell, origin.dy + y * cell, cell + .5, cell + .5), DrawnMap.legend[map.rows[y][x]]!);
      }
    }
    if (zooming && cell >= 16) {
      final line = Paint()..color = const Color(0x40000000);
      for (var x = first(origin.dx); x <= end(origin.dx, size.width, map.width); x++) {
        canvas.drawLine(origin + Offset(x * cell, 0), origin + Offset(x * cell, map.height * cell), line);
      }
      for (var y = first(origin.dy); y <= end(origin.dy, size.height, map.height); y++) {
        canvas.drawLine(origin + Offset(0, y * cell), origin + Offset(map.width * cell, y * cell), line);
      }
    }
    final radius = zooming ? math.min(zoomedRadius, markerRadius(cell, size)) : markerRadius(cell, size);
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
      if (selected == i && zooming) {
        // The tile itself once it is larger than the marker, else a square just outside the marker.
        final frame = Rect.fromCircle(center: c, radius: math.max(cell / 2, radius + 5));
        canvas.drawRect(frame, Paint()..style = PaintingStyle.stroke..strokeWidth = 5..color = Colors.black87);
        canvas.drawRect(frame, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = Colors.white);
      } else if (selected == i) {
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
      !identical(old.map, map) || old.view != view || old.selected != selected || old.you != you || old.bad.length != bad.length || !old.bad.containsAll(bad);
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

/// The map as large as there is room, with [onTile] for a tap on one of its tiles. With a [zoom] it can be looked at
/// nearer: two fingers or the wheel, a finger to move it, and three buttons beside it.
class MapPicture extends StatelessWidget {
  const MapPicture(this.map, {super.key, this.selected, this.bad = const {}, this.onTile, this.onStart, this.startLabel, this.zoom});

  final DrawnMap map;
  final int? selected;
  final Set<int> bad;
  final MapZoom? zoom;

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
          final zoom = this.zoom;
          if (zoom == null) return _map(context, c.biggest);
          final (map: size, :buttons, :beside) = zoomLayout(map, c.biggest);
          return ListenableBuilder(
            listenable: zoom,
            builder: (context, _) {
              final fit = mapFit(map, size).cell;
              final chosen = selected == null ? null : map.starts[selected!];
              return Flex(
                direction: beside ? Axis.horizontal : Axis.vertical,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox.fromSize(size: size, child: _gestures(context, size, zoom)),
                  const SizedBox.square(dimension: 4),
                  SizedBox.fromSize(
                    size: buttons,
                    child: ZoomButtons(zoom: zoom, most: MapZoom.maxFor(fit), beside: beside, onPress: (f) => zoom.press(map, size, f, chosen)),
                  ),
                ],
              );
            },
          );
        }),
      );

  Widget _gestures(BuildContext context, Size size, MapZoom zoom) {
    return Listener(
      // The wheel zooms where the pointer is, and the page behind does not scroll with it.
      onPointerSignal: (signal) {
        if (signal is! PointerScrollEvent && signal is! PointerScaleEvent) return;
        GestureBinding.instance.pointerSignalResolver.register(signal, (event) {
          // By the distance, as on the game's maps: a touchpad sends many small steps.
          final factor = event is PointerScaleEvent ? event.scale : math.exp(-(event as PointerScrollEvent).scrollDelta.dy / 400);
          zoom.zoomAt(map, size, zoom.zoom * factor, at: event.localPosition);
        });
      },
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: {
          MapPanRecognizer: GestureRecognizerFactoryWithHandlers<MapPanRecognizer>(
              () => MapPanRecognizer(zoomed: () => zoom.zoomed, debugOwner: this), (recognizer) {
            recognizer
              ..zoomed = (() => zoom.zoomed)
              ..onStart = (d) {
                recognizer.applied = 1;
                recognizer.last = d.localFocalPoint;
              }
              ..onUpdate = (d) {
                final drag = d.localFocalPoint - recognizer.last;
                recognizer.last = d.localFocalPoint;
                if (d.pointerCount < 2 && !zoom.zoomed) return;
                zoom.zoomAt(map, size, zoom.zoom * d.scale / recognizer.applied, at: d.localFocalPoint, drag: drag);
                recognizer.applied = d.scale;
              };
          }),
        },
        child: _map(context, size),
      ),
    );
  }

  Widget _map(BuildContext context, Size size) {
    final zoom = this.zoom;
    final view = zoom?.view(map, size);
    final (:cell, :origin) = view ?? mapFit(map, size);
    final frame = map.frame;
    final radius = view == null ? markerRadius(cell, size) : math.min(MapPainter.zoomedRadius, markerRadius(cell, size));
    // A start off the part shown is still found by a screen reader: its place is held at the edge.
    double held(double v, double room) => view == null ? v : v.clamp(0.0, math.max(0.0, room - _finger * 2));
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
                final zoomed = zoom?.zoomed ?? false;
                onTile!(x + frame.originX, y + frame.originY,
                    reach: math.max(zoomed ? 1 : 2, (_finger / cell).ceil()),
                    // Zoomed far enough, the next tile is not the marker any more: a start moves by one tile.
                    marker: zoomed ? math.max(0, (radius / cell - .5).ceil()) : math.max(1, (radius / cell).ceil()));
              },
        child: RepaintBoundary(child: CustomPaint(size: size, painter: MapPainter(map, selected: selected, bad: bad, you: context.t('editor:you'), view: view))),
      ),
      // Nothing is drawn here: each start as a thing a screen reader finds and chooses.
      if (startLabel != null)
        for (var i = 0; i < map.starts.length; i++)
          Positioned(
            left: held(origin.dx + (map.starts[i].$1 - frame.originX + .5) * cell - _finger, size.width),
            top: held(origin.dy + (map.starts[i].$2 - frame.originY + .5) * cell - _finger, size.height),
            width: _finger * 2,
            height: _finger * 2,
            // Without a child it takes no touches: those go to the picture underneath.
            child: Semantics(
                key: ValueKey('start-$i'), button: true, selected: i == selected, label: startLabel!(i), onTap: onStart == null ? null : () => onStart!(i)),
          ),
    ]);
  }
}
