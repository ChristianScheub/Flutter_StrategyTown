import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:game_core/game_core.dart';

/// A name on the map: of a city, or of a place a mission speaks of, on the tile where its sign stands.
final class PlaceSign {
  const PlaceSign(this.at, this.name, {this.rank, this.capital = false});
  final Position at;
  final String name;

  /// Set for a city: the lower, the sooner it gets its spot. A city may be left out where no room is left (far out);
  /// a sign without a rank (a place of the mission) is always drawn.
  final int? rank;

  /// The player's own capital: it carries a star.
  final bool capital;

  @override
  bool operator ==(Object other) =>
      other is PlaceSign && other.at == at && other.name == name && other.rank == rank && other.capital == capital;

  @override
  int get hashCode => Object.hash(at, name, rank, capital);
}

/// The names on the map, drawn the same way on every map. They are only drawn: they take no tap.
abstract final class PlaceSigns {
  /// The places of the stage of the mission of [state]; [nameOf] writes the name. With fog of war a hidden place waits
  /// until [explored] says its tile has been seen.
  static List<PlaceSign> of(GameState state, String Function(String mission, String place) nameOf,
      {bool Function(Position)? explored}) {
    final scenario = state.scenario;
    final progress = scenario?.objectives;
    if (progress == null || progress.verdict != null) return const [];
    return [
      for (final p in ObjectiveLibrary.of(scenario!.id).places)
        if ((p.stages.isEmpty || p.stages.contains(progress.stage)) &&
            (!p.hidden || !state.fogOfWar || (explored?.call(Position(x: p.x, y: p.y)) ?? false)))
          PlaceSign(Position(x: p.x, y: p.y), nameOf(scenario.id, p.id)),
    ];
  }

  /// The names of [known], the cities the player knows of, as [state] calls them; a city with a sign of [places] on its
  /// tile has that one only. [me]'s cities come first, its capital before all but those a mission names; a larger city
  /// comes before a smaller one.
  static List<PlaceSign> cities(GameState state, Iterable<Building> known, String me, {List<PlaceSign> places = const []}) {
    final area = CityArea.of(state);
    // (a city the player remembers may be gone by now: it keeps a name)
    late final remembered = CityArea.of(state.copyWith(buildings: known.toList()));
    final capital = CityArea.capitalOf(state, me)?.id;
    final scenario = state.scenario;
    final named = scenario?.objectives == null ? const <CityName>[] : ObjectiveLibrary.of(scenario!.id).cityNames;
    final taken = {for (final p in places) p.at};
    final standing = {for (final b in state.buildings) if (b is CityCenter) b.id};
    return [
      for (final b in known)
        if (b is CityCenter && !taken.contains(b.position))
          PlaceSign(
            b.position,
            standing.contains(b.id) ? area.nameOf(b.id) : remembered.nameOf(b.id),
            rank: (named.any((n) => n.x == b.position.x && n.y == b.position.y)
                        ? 0
                        : b.id == capital
                            ? 1
                            : b.ownerID == me
                                ? 2
                                : 3) *
                    1000 -
                b.level,
            capital: b.id == capital,
          ),
    ];
  }

  /// Cities ranked below this are never left out (see [cities]).
  static const _always = 1000;

  static const _fontSize = 12.0, _gap = 3.0, _lift = 14.0, _below = 8.0, _star = 14.0;

  /// Where the signs of [signs], of [sizes] and with their places at [feet] on the screen, go; null: left out. They keep
  /// clear of [taken], of the [marks] (action dots, health bars) and of each other. A place of a mission stands just
  /// above its spot or else at the nearest free one around; a city name stands below its city or else above it. A city
  /// a mission names and the own capital are never left out: they cover [marks] if they must, else stand at home.
  static List<Rect?> layout(List<PlaceSign> signs, List<Size> sizes, List<Offset> feet, List<Rect> taken,
      {List<Rect> marks = const []}) {
    final room = [...taken];
    final out = List<Rect?>.filled(signs.length, null);
    final order = [for (var i = 0; i < signs.length; i++) i]
      ..sort((a, b) {
        final ra = signs[a].rank ?? -1000000, rb = signs[b].rank ?? -1000000;
        return ra != rb ? ra.compareTo(rb) : a.compareTo(b);
      });
    for (final i in order) {
      final size = sizes[i];
      final spots = signs[i].rank == null ? _around(size, feet[i]) : _cityspots(size, feet[i]);
      var free = spots.where((at) => !room.any(at.overlaps) && !marks.any(at.overlaps)).firstOrNull;
      // A place, a city a mission names and the own capital are never left out.
      if (free == null && (signs[i].rank ?? 0) < _always) {
        free = spots.where((at) => !room.any(at.overlaps)).firstOrNull ?? spots.first;
      }
      if (free != null) room.add(free);
      out[i] = free;
    }
    return out;
  }

  static Iterable<Rect> _around(Size size, Offset foot) sync* {
    final home = Rect.fromLTWH(foot.dx - size.width / 2, foot.dy - _lift - size.height, size.width, size.height);
    final up = size.height + _gap, side = size.width / 2 + 24;
    for (var ring = 0; ring < 8; ring++) {
      for (final move in [
        Offset(0, -ring * up),
        Offset(0, ring * up + _lift),
        Offset(-ring * side, -ring * up / 2),
        Offset(ring * side, -ring * up / 2),
      ]) {
        yield home.shift(move);
      }
    }
  }

  static Iterable<Rect> _cityspots(Size size, Offset foot) sync* {
    final under = Rect.fromLTWH(foot.dx - size.width / 2, foot.dy + _below, size.width, size.height);
    final over = Rect.fromLTWH(foot.dx - size.width / 2, foot.dy - _lift - size.height, size.width, size.height);
    final aside = size.width / 2;
    for (final spot in [under, over]) {
      yield spot;
      yield spot.translate(-aside, 0);
      yield spot.translate(aside, 0);
    }
    yield under.translate(0, size.height + _gap);
    yield over.translate(0, -size.height - _gap);
  }

  /// The texts laid out so far: a big map writes hundreds of names in every frame.
  static final Map<(String, double), TextPainter> _texts = {};

  static TextPainter _textOf(String name, double size) {
    return _texts[(name, size)] ??= TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
          text: name,
          style: TextStyle(
              fontFamily: 'Roboto', fontSize: size, fontWeight: FontWeight.w700, color: const Color(0xFFFFE3A6), height: 1.1)),
    )..layout();
  }

  /// Draws [signs] at [feet] (screen points) in the size the phone's text setting asks for.
  static void paint(Canvas canvas, List<PlaceSign> signs, List<Offset> feet,
      {required TextScaler scaler, List<Rect> keepClear = const [], List<Rect> marks = const []}) {
    if (signs.isEmpty) return;
    final size = scaler.scale(_fontSize);
    // (emptied only here: no text of a picture is thrown away while it is drawn)
    if (_texts.length > 600) {
      for (final t in _texts.values) {
        t.dispose();
      }
      _texts.clear();
    }
    final texts = [for (final s in signs) _textOf(s.name, size)];
    final rects = layout(signs, [
      for (var i = 0; i < signs.length; i++) Size(texts[i].width + 16 + (signs[i].capital ? _star : 0), texts[i].height + 8),
    ], feet, keepClear, marks: marks);
    // The most important on top.
    for (var i = signs.length - 1; i >= 0; i--) {
      final rect = rects[i];
      if (rect == null) continue;
      final box = RRect.fromRectAndRadius(rect, const Radius.circular(8));
      canvas.drawRRect(box, Paint()..color = const Color(0xE6101722));
      canvas.drawRRect(
          box,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = signs[i].capital ? 2 : 1
            ..color = const Color(0xB3E3C27E));
      if (signs[i].capital) _drawStar(canvas, rect.topLeft + Offset(13, rect.height / 2));
      texts[i].paint(canvas, rect.topLeft + Offset(8 + (signs[i].capital ? _star : 0), 4));
    }
  }

  static void _drawStar(Canvas canvas, Offset c) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? 6.0 : 2.6, a = -pi / 2 + i * pi / 5;
      final p = c + Offset(cos(a), sin(a)) * r;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path..close(), Paint()..color = const Color(0xFFFFD45A));
  }
}
