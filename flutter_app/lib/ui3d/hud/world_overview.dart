import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';

import '../../widgets/mini_map.dart' show ExploredArea;
import 'hud_style.dart';
import 'nation_view.dart';

/// A city on the world overview.
class OverviewCity {
  final String id;
  final String name;
  final Position position;
  final String ownerId;
  final String ownerName;
  final int level;
  final bool own;

  /// The round a rival city was last seen in (null: in sight now, or one's own).
  final int? lastSeen;

  const OverviewCity({
    required this.id,
    required this.name,
    required this.position,
    required this.ownerId,
    required this.ownerName,
    required this.level,
    required this.own,
    this.lastSeen,
  });

  /// How far the city's area reaches from its centre (core and countryside).
  int get reach => CityArea.radiusFor(level) + CityArea.countrysideReach;
}

/// The way from the nearest own city to a known rival city.
class OverviewLink {
  final OverviewCity from;
  final OverviewCity to;

  /// Tiles, as a unit walks them (|dx| + |dy|).
  final int distance;

  const OverviewLink(this.from, this.to, this.distance);

  /// About how many rounds a unit of [type] needs for the way, at the
  /// actions per round of the game's unit specs.
  int turnsFor(UnitType type) => marchTurns(distance, type);
}

/// Rounds for [distance] tiles with a unit of [type] (its actions a round).
int marchTurns(int distance, UnitType type) {
  final per = math.max(1, UnitSpecs.of(type).actions);
  return (distance + per - 1) ~/ per;
}

/// What the world overview shows, worked out once when it opens from the
/// game as the player knows it. Reading it changes nothing.
class WorldOverviewData {
  /// The units whose march time is shown.
  static const List<UnitType> marchers = [UnitType.soldierTroop, UnitType.rider];

  final GameState state;
  final ExploredArea explored;
  final List<OverviewCity> mine;
  final List<OverviewCity> rivals;

  /// One per known rival city, nearest first.
  final List<OverviewLink> links;

  /// The smallest distance between two cities (0: no rule).
  final int cityGap;

  /// The countries of the Europe scenario (colours, names, city counts); null in every other game.
  final NationView? nations;

  const WorldOverviewData({
    required this.state,
    required this.explored,
    required this.mine,
    required this.rivals,
    required this.links,
    required this.cityGap,
    this.nations,
  });

  /// [real] is the game, [known] the game as the current player knows it
  /// (the same without fog of war). With fog of war only rival cities that
  /// were seen are shown, with the round they were last seen; without it
  /// all of them (see [ExploredArea.showWorld]).
  static WorldOverviewData of(GameState real, GameState known, ExploredArea explored) {
    final me = real.currentPlayerId;
    final names = CityArea.of(real);
    String ownerName(String id) => real.playerManager.getPlayer(id)?.name ?? id;
    final mine = <OverviewCity>[];
    final rivals = <OverviewCity>[];
    for (final b in known.buildings) {
      if (b.type != BuildingType.cityCenter) continue;
      final own = b.ownerID == me;
      if (!own && !real.fogOfWar && !explored.shows(b.position)) continue;
      final city = OverviewCity(
        id: b.id,
        name: names.nameOf(b.id),
        position: b.position,
        ownerId: b.ownerID,
        ownerName: ownerName(b.ownerID),
        level: b.level,
        own: own,
        lastSeen: own || !real.fogOfWar ? null : Perception.lastSeen(real, me, b.id),
      );
      (own ? mine : rivals).add(city);
    }
    final links = <OverviewLink>[];
    if (mine.isNotEmpty) {
      for (final r in rivals) {
        OverviewCity? best;
        var bestD = 0;
        for (final m in mine) {
          final d = m.position.manhattanDistance(r.position);
          if (best == null || d < bestD) {
            best = m;
            bestD = d;
          }
        }
        links.add(OverviewLink(best!, r, bestD));
      }
      links.sort((a, b) => a.distance.compareTo(b.distance));
    }
    return WorldOverviewData(
        state: real,
        explored: explored,
        mine: mine,
        rivals: rivals,
        links: links,
        cityGap: real.cityGap,
        nations: NationView.of(real));
  }

  /// With very many rival cities (a game without fog of war shows all of them, and a
  /// big scenario has hundreds) the picture would be a thicket of names and lines: they
  /// are drawn for the nearest [crowded] rival cities only; every city keeps its dot and area.
  static const int crowded = 12;

  bool get isCrowded => rivals.length > crowded;

  /// The links that are drawn: all of them, or the nearest ones when it is crowded.
  List<OverviewLink> get drawnLinks => isCrowded ? links.take(crowded).toList() : links;

  /// The rival cities whose names are written.
  Set<String> get namedRivals =>
      isCrowded ? {for (final l in links.take(crowded)) l.to.id} : {for (final r in rivals) r.id};

  /// The tiles the overview has to show: what is explored and every city
  /// with its area.
  Rect get bounds {
    double? x0, y0, x1, y1;
    void add(double ax, double ay, double bx, double by) {
      x0 = x0 == null ? ax : math.min(x0!, ax);
      y0 = y0 == null ? ay : math.min(y0!, ay);
      x1 = x1 == null ? bx : math.max(x1!, bx);
      y1 = y1 == null ? by : math.max(y1!, by);
    }

    if (explored.count > 0) {
      add(explored.frameMinX.toDouble(), explored.frameMinY.toDouble(), explored.frameMaxX + 1.0, explored.frameMaxY + 1.0);
    }
    for (final c in [...mine, ...rivals]) {
      add(c.position.x - c.reach.toDouble(), c.position.y - c.reach.toDouble(), c.position.x + c.reach + 1.0,
          c.position.y + c.reach + 1.0);
    }
    if (x0 == null) return const Rect.fromLTRB(-15, -15, 16, 16);
    return Rect.fromLTRB(x0!, y0!, x1!, y1!);
  }
}

/// The world overview: the explored land zoomed far out, own cities with
/// their areas, the rival cities that are known (with fog of war: those
/// seen, and when), the way from the nearest own city to each, and how many
/// rounds soldiers and riders walk it. A read-only view: it never changes
/// the game. Closed with Esc or the button.
class WorldOverview extends StatelessWidget {
  final WorldOverviewData data;

  const WorldOverview({super.key, required this.data});

  /// Opens the overview over the map.
  static Future<void> show(BuildContext context, GameState real, GameState known, ExploredArea explored) {
    final theme = HudStyle.theme(Theme.of(context));
    final data = WorldOverviewData.of(real, known, explored);
    return Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0xCC000000),
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, __, ___) => Theme(data: theme, child: WorldOverview(data: data)),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  static const Color _sea = Color(0xFF0F1A2A);
  static const Color _mineColor = Color(0xFF5B9BE6);
  static const Color _rivalColor = Color(0xFFE57373);
  static const Color _line = Color(0xFFE3C27E);

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop()},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: _sea,
          body: SafeArea(
            child: Stack(children: [
              Positioned.fill(child: _MapView(data: data)),
              Positioned(top: 8, left: 8, child: _title()),
              Positioned(top: 8, right: 8, child: _close(context)),
              Positioned(top: 64, right: 8, child: _march(context)),
              if (data.cityGap > 0) Positioned(left: 8, bottom: 8, child: _gapCard()),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _title() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: HudStyle.box(color: HudStyle.panelSolid),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          const Text('World overview',
              style: TextStyle(color: HudStyle.text, fontSize: 18, fontWeight: FontWeight.w700)),
          Text(
              '${data.mine.length} ${data.mine.length == 1 ? 'city' : 'cities'} of yours · '
              '${data.rivals.length} rival ${data.rivals.length == 1 ? 'city' : 'cities'} known',
              style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
        ]),
      );

  Widget _close(BuildContext context) => Container(
        decoration: HudStyle.box(color: HudStyle.panelSolid),
        child: TextButton.icon(
          key: const ValueKey('world-overview-close'),
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close, size: 18),
          label: Text(HudStyle.withKey(context, 'Close', 'Esc')),
        ),
      );

  Widget _card(String title, List<Widget> body, {Key? key}) => Container(
        key: key,
        width: 260,
        padding: const EdgeInsets.all(12),
        decoration: HudStyle.box(color: HudStyle.panelSolid),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(title.toUpperCase(),
              style: const TextStyle(
                  color: HudStyle.gold, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
          const SizedBox(height: 6),
          ...body,
        ]),
      );

  static const _body = TextStyle(color: HudStyle.text, fontSize: 13, height: 1.35);

  Widget _march(BuildContext context) {
    final nearest = data.links.isEmpty ? null : data.links.first;
    return _card('March', key: const ValueKey('world-march'), [
      if (nearest == null)
        const Text('No rival city known yet. Send out scouts.', style: _body)
      else ...[
        Text('Nearest: ${nearest.to.name} (${nearest.to.ownerName}), ${_tiles(nearest.distance)}', style: _body),
        const SizedBox(height: 4),
        for (final t in WorldOverviewData.marchers)
          Text('${UnitSpecs.of(t).name}: about ${_rounds(nearest.turnsFor(t))}', style: _body),
      ],
    ]);
  }

  Widget _gapCard() => _card('City spacing', key: const ValueKey('world-gap'), [
        Text('Cities need at least ${data.cityGap} tiles between them', style: _body),
      ]);

  static String _tiles(int n) => '$n ${n == 1 ? 'tile' : 'tiles'}';
  static String _rounds(int n) => '$n ${n == 1 ? 'round' : 'rounds'}';
}

/// The zoomed-out land with the cities and the lines between them, in a
/// viewer to pan and zoom.
class _MapView extends StatelessWidget {
  final WorldOverviewData data;
  const _MapView({required this.data});

  /// How many of the links carry a label (the nearest ones).
  static const int labelled = 8;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final size = box.biggest;
      final world = data.bounds;
      const margin = 48.0;
      final scale = math.max(
          0.01,
          math.min((size.width - 2 * margin) / world.width, (size.height - 2 * margin) / world.height));
      final dx = (size.width - world.width * scale) / 2, dy = (size.height - world.height * scale) / 2;
      Offset at(num x, num y) => Offset(dx + (x - world.left) * scale, dy + (y - world.top) * scale);
      // The middle of a tile.
      Offset mid(Position p) => at(p.x + 0.5, p.y + 0.5);

      final labels = <Widget>[];
      final nv = data.nations;
      if (nv != null) {
        // The names of the countries, under everything else: only where the display shows the land.
        for (var i = 0; i < europeNations.length; i++) {
          final centre = NationView.centerOf(i);
          // The own country is always named; the others where the display shows their land.
          if (i != nv.own && !data.explored.shows(centre)) continue;
          final p = mid(centre);
          final mine = i == nv.own;
          labels.add(Positioned(
            left: p.dx - 70,
            width: 140,
            top: p.dy - 14,
            child: IgnorePointer(
              child: Text(nv.labelFor(i),
                  key: ValueKey('world-nation-${europeNations[i].id}'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: mine ? NationView.ownBorder : const Color(0xE6FFFFFF),
                      fontSize: mine ? 12 : 10,
                      fontWeight: mine ? FontWeight.w700 : FontWeight.w500,
                      height: 1.15,
                      shadows: const [Shadow(color: Colors.black, blurRadius: 3), Shadow(color: Colors.black, blurRadius: 6)])),
            ),
          ));
        }
      }
      final named = data.namedRivals;
      for (final c in [...data.mine, ...data.rivals.where((r) => named.contains(r.id))]) {
        final p = mid(c.position);
        final recent = c.lastSeen == null ? '' : '\nlast seen round ${c.lastSeen}';
        labels.add(Positioned(
          left: p.dx - 80,
          width: 160,
          top: p.dy + 8,
          child: IgnorePointer(
            child: Text(c.own ? c.name : '${c.name}$recent',
                key: ValueKey('world-city-${c.id}'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: c.own ? const Color(0xFFBFD9FA) : const Color(0xFFFFB4AB),
                    fontSize: 11,
                    height: 1.2,
                    shadows: const [Shadow(color: Colors.black, blurRadius: 3)])),
          ),
        ));
      }
      for (final l in data.links.take(labelled)) {
        final p = Offset.lerp(mid(l.from.position), mid(l.to.position), 0.5)!;
        labels.add(Positioned(
          left: p.dx - 90,
          width: 180,
          top: p.dy - 28,
          child: IgnorePointer(
            child: Text(
                '${l.to.ownerName}: ${_MapView._tiles(l.distance)}\n'
                '${[for (final t in WorldOverviewData.marchers) '${UnitSpecs.of(t).name} ${l.turnsFor(t)} r'].join(' · ')}',
                key: ValueKey('world-link-${l.to.id}'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: WorldOverview._line,
                    fontSize: 11,
                    height: 1.2,
                    shadows: [Shadow(color: Colors.black, blurRadius: 3)])),
          ),
        ));
      }

      return InteractiveViewer(
        key: const ValueKey('world-viewer'),
        minScale: 0.5,
        maxScale: 12,
        boundaryMargin: const EdgeInsets.all(400),
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: Stack(children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  key: const ValueKey('world-canvas'),
                  painter: _OverviewPainter(data, at, scale),
                ),
              ),
            ),
            ...labels,
          ]),
        ),
      );
    });
  }

  static String _tiles(int n) => '$n ${n == 1 ? 'tile' : 'tiles'}';
}

class _OverviewPainter extends CustomPainter {
  final WorldOverviewData data;
  final Offset Function(num x, num y) at;
  final double scale;

  _OverviewPainter(this.data, this.at, this.scale);

  static const _terrain = {
    TileType.grass: Color(0xFF3E6B3F),
    TileType.forest: Color(0xFF244F2A),
    TileType.water: Color(0xFF1D3F63),
    TileType.mountain: Color(0xFF5E5E5E),
  };

  Path _diamond(Position c, int reach) {
    final r = reach + 0.5;
    return Path()
      ..addPolygon([
        at(c.x + 0.5 + r, c.y + 0.5),
        at(c.x + 0.5, c.y + 0.5 + r),
        at(c.x + 0.5 - r, c.y + 0.5),
        at(c.x + 0.5, c.y + 0.5 - r),
      ], true);
  }

  static void _dashes(Canvas canvas, Path path, Paint paint, double on, double off) {
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += on + off) {
        canvas.drawPath(m.extractPath(d, math.min(d + on, m.length)), paint);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = math.max(1.0, scale);
    final tile = Paint();
    final map = data.state.map;
    final nations = data.nations;
    final own = nations?.own;

    /// The key of a tile's colour: its country (+1; 0 for none), its terrain and whether it is on a border.
    int keyOf(Position p) {
      final type = map.getTile(p).type;
      if (nations == null) return type.index << 1;
      final i = map.nationIndexAt(p.x, p.y);
      var border = false;
      if (i >= 0) {
        for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final j = map.nationIndexAt(p.x + dx, p.y + dy);
          if (j >= 0 && j != i) {
            border = true;
            break;
          }
        }
      }
      return ((i + 1) << 3) | (type.index << 1) | (border ? 1 : 0);
    }

    final colours = <int, Color>{};
    Color colourOf(int key) => colours[key] ??= () {
          final base = _terrain[TileType.values[(key >> 1) & 3]] ?? Colors.black;
          final i = (key >> 3) - 1;
          if (nations == null || i < 0) return base;
          final mine = i == own;
          final tinted = NationView.tint(base, i, own: mine);
          return key & 1 == 1 ? NationView.border(tinted, own: mine) : tinted;
        }();

    if (data.explored.showAll && data.explored.box != null) {
      // The whole world (a game without fog of war) can be hundreds of thousands of tiles: one
      // call for all tiles of a colour instead of one a tile.
      final byKey = <int, List<double>>{};
      for (final p in data.explored.shownTiles) {
        final o = at(p.x, p.y);
        (byKey[keyOf(p)] ??= [])
          ..add(o.dx + cell / 2)
          ..add(o.dy + cell / 2);
      }
      final points = Paint()
        ..strokeWidth = cell
        ..strokeCap = StrokeCap.square;
      for (final e in byKey.entries) {
        points.color = colourOf(e.key);
        canvas.drawRawPoints(ui.PointMode.points, Float32List.fromList(e.value), points);
      }
    } else {
      for (final p in data.explored.tiles) {
        tile.color = colourOf(keyOf(p));
        final o = at(p.x, p.y);
        canvas.drawRect(Rect.fromLTWH(o.dx, o.dy, cell, cell), tile);
      }
    }

    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final c in data.mine) {
      final ring = _diamond(c.position, c.reach);
      fill.color = const Color(0xFF81C784).withValues(alpha: 0.18);
      canvas.drawPath(ring, fill);
      stroke.color = const Color(0xFF81C784);
      canvas.drawPath(ring, stroke);
    }
    for (final c in data.rivals) {
      final ring = _diamond(c.position, c.reach);
      fill.color = WorldOverview._rivalColor.withValues(alpha: 0.14);
      canvas.drawPath(ring, fill);
      stroke.color = WorldOverview._rivalColor;
      _dashes(canvas, ring, stroke, 6, 4);
    }

    final shadow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = const Color(0x80000000);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = WorldOverview._line;
    for (final l in data.drawnLinks) {
      final a = at(l.from.position.x + 0.5, l.from.position.y + 0.5);
      final b = at(l.to.position.x + 0.5, l.to.position.y + 0.5);
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
      _dashes(canvas, path, shadow, 8, 6);
      _dashes(canvas, path, line, 8, 6);
    }

    void marker(OverviewCity c, Color color) {
      final o = at(c.position.x + 0.5, c.position.y + 0.5);
      final r = math.max(4.0, scale * 0.9);
      final rect = Rect.fromCenter(center: o, width: r * 2, height: r * 2);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)), Paint()..color = color);
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(2)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = Colors.white);
    }

    for (final c in data.rivals) {
      marker(c, WorldOverview._rivalColor);
    }
    for (final c in data.mine) {
      marker(c, WorldOverview._mineColor);
    }
  }

  @override
  bool shouldRepaint(_OverviewPainter old) => old.data != data || old.scale != scale;
}

/// The button next to the mini map that opens the overview.
class WorldOverviewButton extends StatelessWidget {
  final VoidCallback onPressed;
  const WorldOverviewButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.65),
      shape: const CircleBorder(),
      child: IconButton(
        key: const ValueKey('world-overview-open'),
        tooltip: 'World overview',
        icon: const Icon(Icons.public, color: Colors.white),
        onPressed: onPressed,
      ),
    );
  }
}
