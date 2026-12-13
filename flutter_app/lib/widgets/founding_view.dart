// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

/// A city centre the founding view keeps clear around.
class FoundingCity {
  final Position position;
  final String name;
  const FoundingCity(this.position, this.name);
}

/// What the map shows while a settler is selected and the game keeps cities
/// apart ([GameState.cityGap] > 0): around each known city the tiles that
/// are too close to found on (|dx| + |dy| < gap), and the tiles the settler
/// could found a city on right now.
class FoundingView {
  /// The smallest distance between two city centres.
  final int gap;

  /// The city centres the player knows of (with fog of war: only those).
  final List<FoundingCity> cities;

  /// Free tiles in the settler's reach where a city may be founded.
  final Set<Position> sites;

  const FoundingView({required this.gap, required this.cities, required this.sites});

  /// The view for [unit], or null when there is nothing to show: no gap in
  /// this game, the unit is not an own settler that can found a city, or it
  /// is on board a ship. [known] is the game as the player knows it (the
  /// game itself without fog of war); [reach] are the tiles the unit can
  /// walk to now.
  static FoundingView? of(GameState real, GameState known, Unit? unit, {Iterable<Position> reach = const []}) {
    if (unit == null || real.cityGap <= 0) return null;
    final me = real.currentPlayerId;
    if (unit.ownerID != me || !real.isHumanPlayer(me) || real.isEmbarked(unit.id)) return null;
    if (unit is! SettlerCapable || !(unit as SettlerCapable).canFoundCity()) return null;
    final names = CityArea.of(real);
    final area = CityArea.of(known);
    final cities = [
      for (final b in known.buildings)
        if (b.type == BuildingType.cityCenter) FoundingCity(b.position, names.nameOf(b.id)),
    ];
    final sites = <Position>{};
    for (final p in {unit.position, ...reach}) {
      if (!known.map.getTile(p).canBuildOn || area.ownerAt(p) != null) continue;
      if (BuildRules.cityGapKept(known, p)) sites.add(p);
    }
    return FoundingView(gap: real.cityGap, cities: cities, sites: sites);
  }

  /// The nearest known city that stands closer to [p] than the gap, and the
  /// distance to it (null: [p] is far enough from all of them).
  (FoundingCity, int)? tooClose(Position p) {
    (FoundingCity, int)? best;
    for (final c in cities) {
      final d = c.position.manhattanDistance(p);
      if (d < gap && (best == null || d < best.$2)) best = (c, d);
    }
    return best;
  }

  /// "Too close to Dover: distance 7, needed 12", or null where a city may
  /// be founded as far as the view knows.
  String? messageAt(Position p) {
    final t = tooClose(p);
    return t == null ? null : tooCloseText(t.$1.name, t.$2, gap);
  }

  /// The reason a settler on [p] cannot found a city because of the gap, in
  /// words with the numbers; null if no known city is that close. [known] is
  /// the game as the player knows it.
  static String? blockedText(GameState real, GameState known, Position p) {
    if (real.cityGap <= 0) return null;
    Building? best;
    var bestD = 0;
    for (final b in known.buildings) {
      if (b.type != BuildingType.cityCenter) continue;
      final d = b.position.manhattanDistance(p);
      if (d < real.cityGap && (best == null || d < bestD)) {
        best = b;
        bestD = d;
      }
    }
    return best == null ? null : tooCloseText(CityArea.of(real).nameOf(best.id), bestD, real.cityGap);
  }

  static String tooCloseText(String city, int distance, int needed) =>
      'Too close to $city: distance $distance, needed $needed';

  /// The tiles of the forbidden zone of one city as an outline in tile
  /// units: the corners of the diamond round [c]'s centre.
  static List<Offset> diamond(Position c, int gap) {
    final r = gap - 0.5;
    return [
      Offset(c.x + r, c.y.toDouble()),
      Offset(c.x.toDouble(), c.y + r),
      Offset(c.x - r, c.y.toDouble()),
      Offset(c.x.toDouble(), c.y - r),
    ];
  }

  /// The free site nearest to [from] (by tile distance) among the tiles
  /// within [range] that [accept] takes, or null.
  static Position? nearestSite(GameState known, Position from, {required bool Function(Position p) accept, int? range}) {
    final area = CityArea.of(known);
    final limit = range ?? known.cityGap * 2 + 4;
    for (var d = 0; d <= limit; d++) {
      final ring = <Position>[];
      for (var dx = -d; dx <= d; dx++) {
        final rest = d - dx.abs();
        for (final dy in rest == 0 ? [0] : [-rest, rest]) {
          ring.add(Position(x: from.x + dx, y: from.y + dy));
        }
      }
      ring.sort((a, b) => a.x != b.x ? a.x.compareTo(b.x) : a.y.compareTo(b.y));
      for (final p in ring) {
        if (!known.map.getTile(p).canBuildOn || area.ownerAt(p) != null) continue;
        if (BuildRules.cityGapKept(known, p) && accept(p)) return p;
      }
    }
    return null;
  }
}

/// The founding view on the 2D map: a red, dashed diamond round each city
/// and a faint green on the tiles where the settler may found one. Takes no
/// taps. [center] is the screen point of the middle of tile [view]; [size]
/// is a tile's size.
class FoundingLayer {
  FoundingLayer._();

  static const Color blockColor = Color(0xFFE57373);
  static const Color freeColor = Color(0xFF81C784);

  static Widget build(FoundingView v, Position view, Offset center, double size, Size screen) {
    return Positioned.fill(
      key: const ValueKey('founding-ring'),
      child: IgnorePointer(child: CustomPaint(painter: _FoundingPainter(v, view, center, size, screen))),
    );
  }
}

class _FoundingPainter extends CustomPainter {
  final FoundingView v;
  final Position view;
  final Offset center;
  final double tile;
  final Size screen;
  _FoundingPainter(this.v, this.view, this.center, this.tile, this.screen);

  Offset at(num x, num y) => Offset(center.dx + (x - view.x) * tile, center.dy + (y - view.y) * tile);

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & screen;
    final free = Paint()..color = FoundingLayer.freeColor.withValues(alpha: 0.22);
    for (final p in v.sites) {
      final c = at(p.x, p.y);
      if (!area.inflate(tile).contains(c)) continue;
      canvas.drawRect(Rect.fromCenter(center: c, width: tile * 0.84, height: tile * 0.84), free);
    }
    final fill = Paint()..color = FoundingLayer.blockColor.withValues(alpha: 0.18);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (tile * 0.07).clamp(1.5, 3.0)
      ..color = FoundingLayer.blockColor.withValues(alpha: 0.9);
    for (final city in v.cities) {
      final path = Path();
      final corners = [for (final o in FoundingView.diamond(city.position, v.gap)) at(o.dx, o.dy)];
      path.addPolygon(corners, true);
      if (!path.getBounds().overlaps(area)) continue;
      canvas.drawPath(path, fill);
      final dash = (tile * 0.5).clamp(5.0, 14.0);
      for (final m in path.computeMetrics()) {
        var d = 0.0;
        while (d < m.length) {
          canvas.drawPath(m.extractPath(d, (d + dash).clamp(0, m.length)), line);
          d += dash * 1.9;
        }
      }
    }
  }

  @override
  bool shouldRepaint(_FoundingPainter old) =>
      old.v != v || old.view != view || old.center != center || old.tile != tile || old.screen != screen;
}

/// The line that says why a tapped tile is not a place for a city.
class FoundingNote extends StatelessWidget {
  final String text;
  const FoundingNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 12,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Center(
          child: Container(
            key: const ValueKey('founding-note'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: FoundingLayer.blockColor),
            ),
            child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 14)),
          ),
        ),
      ),
    );
  }
}
