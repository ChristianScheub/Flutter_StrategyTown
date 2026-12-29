// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import '../hud/waiting_units.dart';

const Color _grey = Color(0xFFC9CCD1);

/// The grey figure of a unit that is not yet the player's, standing at [at] (the ground of its tile), [size] high: a
/// ship, a cart or a man, with no colour of any side.
void paintWaitingFigure(Canvas canvas, Offset at, UnitType type, double size) {
  // (read from the table: making a unit would draw an id of the game)
  final ship = UnitSpecs.of(type).domain == UnitDomain.water;
  // A cart of any age: the icons only know the lorry.
  if (!ship && (type == UnitType.farmer || type == UnitType.settler)) return _cart(canvas, at, size);
  final icon = ship ? Icons.directions_boat_filled : Icons.person;
  final glyph = TextPainter(
    text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: size,
            color: _grey,
            shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 3)])),
    textDirection: TextDirection.ltr,
  )..layout();
  glyph.paint(canvas, at - Offset(glyph.width / 2, glyph.height * .85));
  glyph.dispose();
}

/// A covered wagon on two wheels with its shaft, standing on [at].
void _cart(Canvas canvas, Offset at, double size) {
  final u = size / 30;
  final fill = Paint()..color = _grey;
  final dark = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8 * u
    ..color = const Color(0xFF2B2F36);
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4 * u
    ..strokeCap = StrokeCap.round
    ..color = _grey;
  // the cover, then the box under it
  final cover = Path()
    ..moveTo(-12 * u, -13 * u)
    ..cubicTo(-12 * u, -27 * u, 8 * u, -27 * u, 8 * u, -13 * u)
    ..close();
  final box = Path()..addRect(Rect.fromLTRB(-13 * u, -13 * u, 9 * u, -8 * u));
  for (final path in [cover, box]) {
    canvas.drawPath(path.shift(at), fill);
    canvas.drawPath(path.shift(at), dark);
  }
  for (final x in [-6.0, -2.0, 2.0]) {
    canvas.drawLine(at + Offset(x * u, -23 * u), at + Offset(x * u, -13 * u), dark);
  }
  canvas.drawLine(at + Offset(9 * u, -10 * u), at + Offset(17 * u, -5 * u), line);
  for (final x in [-8.0, 4.0]) {
    final hub = at + Offset(x * u, -5 * u);
    canvas.drawCircle(hub, 5 * u, Paint()..color = const Color(0xFF2B2F36));
    canvas.drawCircle(hub, 5 * u, line);
    canvas.drawCircle(hub, 1.4 * u, fill);
  }
}

/// How high a name sign is drawn: its line of text and the room round it.
const double waitingSignHeight = 19.2;

/// How wide the name sign for [name] is, as the map writes it.
double waitingSignWidth(String name) {
  final text = TextPainter(
    text: TextSpan(text: name, style: const TextStyle(fontFamily: 'Roboto', fontSize: 12, fontWeight: FontWeight.w700, height: 1.1)),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = text.width + 14;
  text.dispose();
  return width;
}

/// Where the name signs stand, one for each of [groups]: under the middle of its figures, in screen pixels. [ground]
/// is where a tile's ground lies on the screen at [zoom], [width] how wide a sign is. A sign of several moves further
/// down while it would cover a figure of another group, one of [others] (tiles something else stands on) or another
/// sign.
List<(List<WaitingUnit>, Rect)> waitingSigns(
    List<List<WaitingUnit>> groups, Offset Function(Position) ground, double Function(String name) width, double zoom,
    {Iterable<Position> others = const []}) {
  final signs = <(List<WaitingUnit>, Rect)>[];
  // (a figure grows with the map, a sign does not)
  Rect figure(Offset at) => Rect.fromLTRB(at.dx - 16 * zoom, at.dy - 27 * zoom, at.dx + 16 * zoom, at.dy + 4 * zoom);
  // Single ones first: theirs stands where it always did.
  final ordered = [...groups]..sort((a, b) => a.length.compareTo(b.length));
  for (final group in ordered) {
    if (group.first.name.isEmpty) continue;
    final grounds = [for (final u in group) ground(u.place)];
    final middle = grounds.map((g) => g.dx).reduce((a, b) => a + b) / grounds.length;
    final low = grounds.map((g) => g.dy).reduce((a, b) => a > b ? a : b);
    var rect = Rect.fromCenter(center: Offset(middle, low + 30), width: width(group.first.name), height: waitingSignHeight);
    if (others.isNotEmpty) {
      // Among figures that stand close: by one of its own where there is room, under it, over it or beside it. No room,
      // no sign (the unit's card names it).
      final blocked = [
        for (final p in others) if (!group.any((u) => u.place == p)) figure(ground(p)),
      ];
      bool free(Rect r) => !signs.any((s) => s.$2.overlaps(r)) && !blocked.any((f) => f.overlaps(r));
      final centre = Offset(middle, grounds.map((g) => g.dy).reduce((a, b) => a + b) / grounds.length);
      final own = [...grounds]..sort((a, b) => (a - centre).distanceSquared.compareTo((b - centre).distanceSquared));
      final beside = rect.width / 2 + 16 * zoom;
      final places = [
        for (final g in own) g.translate(0, 30),
        for (final g in own) g.translate(0, -27 * zoom - 12),
        for (final g in own) g.translate(beside, -8 * zoom),
        for (final g in own) g.translate(-beside, -8 * zoom),
      ];
      final room = places.map((c) => Rect.fromCenter(center: c, width: rect.width, height: rect.height)).where(free).firstOrNull;
      if (room == null) continue;
      rect = room;
    } else if (group.length > 1) {
      final figures = [for (final g in groups) if (g != group) for (final u in g) figure(ground(u.place))];
      bool covers(Rect r) => signs.any((s) => s.$2.overlaps(r)) || figures.any((f) => f.overlaps(r));
      for (var step = 0; step < 12 && covers(rect); step++) {
        rect = rect.translate(0, 22);
      }
    }
    signs.add((group, rect));
  }
  return signs;
}

/// The broken line round the tile of [corners].
void paintWaitingFrame(Canvas canvas, List<Offset> corners, double width) {
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = _grey;
  for (var i = 0; i < corners.length; i++) {
    final a = corners[i], b = corners[(i + 1) % corners.length];
    for (var t = .04; t < 1; t += .25) {
      canvas.drawLine(Offset.lerp(a, b, t)!, Offset.lerp(a, b, (t + .17).clamp(0.0, 1.0))!, line);
    }
  }
}
