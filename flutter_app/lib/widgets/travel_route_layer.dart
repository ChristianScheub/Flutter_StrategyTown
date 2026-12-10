// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../services/auto_harvest/auto_travel_service.dart';

/// The planned way of a travelling unit on the 2D map: a dotted line from
/// the unit along its route to the flag, and a numbered marker where it
/// should stand at the end of each turn (1 = end of the next turn it walks).
/// Only the part on the screen is built; it takes no taps.
class TravelRouteLayer {
  TravelRouteLayer._();

  static const Color lineColor = Color(0xFFFFD54F);

  /// The widgets for [route] of a unit standing at [from]. [center] is the
  /// screen point of the middle of tile [view]; [size] is a tile's size.
  static List<Widget> build(
      TravelRoute route, Position from, Position view, Offset center, double size, Size screen) {
    Offset at(Position p) => Offset(center.dx + (p.x - view.x) * size, center.dy + (p.y - view.y) * size);
    final visible = Offset.zero & screen;
    final area = visible.inflate(size);
    final points = [at(from), for (final p in route.tiles) at(p)];
    final marker = (size * 0.42).clamp(14.0, 30.0);
    final every = markerEvery(route, size, marker);
    return [
      Positioned.fill(
        key: ValueKey('travel-route-${route.unitId}'),
        child: IgnorePointer(
          child: CustomPaint(painter: _RoutePainter(points, size, area)),
        ),
      ),
      for (var i = 0; i < route.turnEnds.length; i++)
        if ((i + 1) % every == 0 || i == route.turnEnds.length - 1)
          if (area.contains(at(route.tiles[route.turnEnds[i]])))
          _marker(i + 1, at(route.tiles[route.turnEnds[i]]), marker, last: i == route.turnEnds.length - 1, size: size),
    ];
  }

  /// Zoomed far out the stops of successive turns lie closer than a marker
  /// is wide: then only every n-th turn is numbered (and the last).
  static int markerEvery(TravelRoute route, double tile, double marker) {
    final ends = route.turnEnds;
    final per = ends.length > 1 ? ends[1] - ends[0] : ends.isEmpty ? 1 : ends[0] + 1;
    final gap = per * tile;
    if (gap >= marker * 1.3) return 1;
    for (final n in const [2, 5, 10, 20, 50, 100]) {
      if (gap * n >= marker * 1.3) return n;
    }
    return 200;
  }

  static Widget _marker(int turn, Offset c, double d, {required bool last, required double size}) {
    // The flag stands in the middle of the goal: its number goes to the corner.
    final o = last ? c + Offset(size * 0.3, -size * 0.3) : c;
    return Positioned(
      key: ValueKey('travel-turn-$turn'),
      left: o.dx - d / 2,
      top: o.dy - d / 2,
      width: d,
      height: d,
      child: IgnorePointer(
        child: Tooltip(
          message: 'End of turn $turn',
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.75),
              shape: BoxShape.circle,
              border: Border.all(color: lineColor, width: 1.5),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Text('$turn',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  final List<Offset> points;
  final double tile;
  final Rect area;
  _RoutePainter(this.points, this.tile, this.area);

  @override
  void paint(Canvas canvas, Size size) {
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..strokeWidth = (tile * 0.12).clamp(2.0, 7.0)
      ..strokeCap = StrokeCap.round;
    final line = Paint()
      ..color = TravelRouteLayer.lineColor
      ..strokeWidth = (tile * 0.06).clamp(1.5, 4.0)
      ..strokeCap = StrokeCap.round;
    final dot = Paint()..color = TravelRouteLayer.lineColor;
    final r = (tile * 0.07).clamp(1.5, 4.5);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      if (!area.contains(a) && !area.contains(b)) continue;
      // Dashes: the middle part of each step, so the way reads as a trail.
      final from = Offset.lerp(a, b, 0.2)!, to = Offset.lerp(a, b, 0.8)!;
      canvas.drawLine(from, to, shadow);
      canvas.drawLine(from, to, line);
      if (i < points.length - 1) canvas.drawCircle(b, r, dot);
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) => old.points != points || old.tile != tile || old.area != area;
}
