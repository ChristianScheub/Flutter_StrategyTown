import 'dart:math' as math;
import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../widgets/explored_area.dart' show ExploredArea;
import '../render/scene_painter.dart' show OwnerColors;
import '../render/territory_view.dart';
import '../render/world_picture.dart';
import '../widgets/mini_map_3d.dart' show MiniMapView, nearestMark;
import 'hud_style.dart';
import 'faction_view.dart';
import '../../l10n/engine_texts.dart';
import '../../l10n/player_names.dart';
import 'allies.dart';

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
  int get reach => CityArea.claimRadiusFor(level);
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

  /// Where the player's units stand (marked in an endless world).
  final List<Position> units;

  /// One per known rival city, nearest first.
  final List<OverviewLink> links;

  /// The smallest distance between two cities (0: no rule).
  final int cityGap;

  /// The factions of the scenario (names, city counts, and the colours of their land); null in a game without one.
  final FactionView? factions;

  /// The land of the game as the player knows it, laid over the picture of the world (null: no land is known).
  final WorldLand? land;

  const WorldOverviewData({
    required this.state,
    required this.explored,
    required this.mine,
    required this.rivals,
    required this.links,
    required this.cityGap,
    this.factions,
    this.land,
    this.units = const [],
  });

  /// [real] is the game, [known] the game as the current player knows it
  /// (the same without fog of war). With fog of war only rival cities that
  /// were seen are shown, with the round they were last seen; without it
  /// all of them (see [ExploredArea.showWorld]). [factions] is the view of the scenario's factions (null: none).
  static WorldOverviewData of(GameState real, GameState known, ExploredArea explored, {FactionView? factions}) {
    final me = real.currentPlayerId;
    final names = CityArea.of(real);
    String ownerName(String id) => playerNameIn(real, id);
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
    // The land: the same the map shows close up (its borders layer, made once per territory), in the colours of the map.
    final territory = TerritoryView.of(known, me, seen: explored.mask, seenStamp: explored.maskStamp);
    final enemies = {for (final b in known.buildings) b.ownerID, for (final u in known.units) u.ownerID}..remove(me);
    final land = territory == null ? null : WorldLand.of(territory, factions: factions, colors: OwnerColors.of(enemies));
    return WorldOverviewData(
        state: real,
        explored: explored,
        mine: mine,
        rivals: rivals,
        links: links,
        cityGap: real.cityGap,
        factions: factions,
        land: land,
        units: [for (final u in known.units) if (u.ownerID == me) u.position]);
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
    if (explored.limit != null) {
      for (final p in units) {
        add(p.x.toDouble(), p.y.toDouble(), p.x + 1.0, p.y + 1.0);
      }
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

  /// A tap near one of the player's own marks goes there (null: the overview only shows).
  final void Function(Position at)? onJump;

  const WorldOverview({super.key, required this.data, this.onJump});

  /// Opens the overview over the map. [factions] is the view of the scenario's factions (null: a game without one).
  static Future<void> show(BuildContext context, GameState real, GameState known, ExploredArea explored,
      {FactionView? factions, void Function(Position at)? onJump}) {
    final theme = HudStyle.theme(Theme.of(context));
    final data = WorldOverviewData.of(real, known, explored, factions: factions);
    return Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: const Color(0xCC000000),
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (_, _, _) => Theme(data: theme, child: WorldOverview(data: data, onJump: onJump)),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  static const Color _sea = Color(0xFF0F1A2A);
  static const Color _mineColor = Color(0xFF5B9BE6);
  static const Color _rivalColor = Color(0xFFE57373);
  static const Color _line = Color(0xFFE3C27E);

  /// A screen narrower than this (a phone) gets the cards at the edges, where the map has the
  /// least on it, and a smaller title.
  static const double narrow = 600;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < narrow;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop()},
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: _sea,
          body: SafeArea(
            child: Stack(children: [
              Positioned.fill(
                  child: _MapView(
                      data: data,
                      onJump: onJump == null
                          ? null
                          : (p) {
                              Navigator.of(context).pop();
                              onJump!(p);
                            })),
              if (compact) ...[
                Positioned(
                  top: 8,
                  left: 8,
                  right: 8,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: _title(context, compact: true)),
                    const SizedBox(width: 8),
                    _close(context, compact: true),
                  ]),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _march(context, compact: true),
                    if (data.cityGap > 0) ...[const SizedBox(height: 6), _gapCard(context, compact: true)],
                  ]),
                ),
              ] else ...[
                Positioned(top: 8, left: 8, child: _title(context)),
                Positioned(top: 8, right: 8, child: _close(context)),
                Positioned(top: 64, right: 8, child: _march(context)),
                if (data.cityGap > 0) Positioned(left: 8, bottom: 8, child: _gapCard(context)),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  Widget _title(BuildContext context, {bool compact = false}) => Container(
        padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: compact ? 6 : 8),
        decoration: HudStyle.box(color: HudStyle.panelSolid),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(context.t('worldOverview:title'),
              style: TextStyle(color: HudStyle.text, fontSize: compact ? 15 : 18, fontWeight: FontWeight.w700)),
          Text(
              context.t('worldOverview:summary', args: {
                'mine': context.t('worldOverview:cityCount', count: data.mine.length),
                'rivals': context.t('worldOverview:rivalCities', count: data.rivals.length),
              }),
              style: TextStyle(color: HudStyle.muted, fontSize: compact ? 11 : 12)),
        ]),
      );

  Widget _close(BuildContext context, {bool compact = false}) => Container(
        decoration: HudStyle.box(color: HudStyle.panelSolid),
        child: compact
            ? IconButton(
                key: const ValueKey('world-overview-close'),
                tooltip: context.t('common:close'),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, size: 20),
              )
            : TextButton.icon(
                key: const ValueKey('world-overview-close'),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close, size: 18),
                label: Text(HudStyle.withKey(context, context.t('common:close'), 'Esc')),
              ),
      );

  Widget _card(String title, List<Widget> body, {Key? key, bool compact = false}) => Container(
        key: key,
        width: compact ? null : 260,
        padding: EdgeInsets.all(compact ? 8 : 12),
        decoration: HudStyle.box(color: HudStyle.panelSolid),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(title.toUpperCase(),
              style: TextStyle(
                  color: HudStyle.gold, fontSize: compact ? 11 : 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
          SizedBox(height: compact ? 3 : 6),
          ...body,
        ]),
      );

  static const _body = TextStyle(color: HudStyle.text, fontSize: 13, height: 1.35);
  static const _bodySmall = TextStyle(color: HudStyle.text, fontSize: 12, height: 1.25);

  Widget _march(BuildContext context, {bool compact = false}) {
    final nearest = data.links.isEmpty ? null : data.links.first;
    final style = compact ? _bodySmall : _body;
    return _card(context.t('worldOverview:march'), key: const ValueKey('world-march'), compact: compact, [
      if (nearest == null)
        Text(context.t('worldOverview:noRival'), style: style)
      else ...[
        Text(
            context.t('worldOverview:nearest', args: {
              'name': nearest.to.name,
              'owner': nearest.to.ownerName,
              'tiles': _tiles(context, nearest.distance),
            }),
            style: style),
        SizedBox(height: compact ? 2 : 4),
        for (final t in WorldOverviewData.marchers)
          Text(
              context.t('worldOverview:aboutRounds',
                  args: {'unit': t.nameIn(context), 'rounds': _rounds(context, nearest.turnsFor(t))}),
              style: style),
      ],
    ]);
  }

  Widget _gapCard(BuildContext context, {bool compact = false}) =>
      _card(context.t('worldOverview:spacing'), key: const ValueKey('world-gap'), compact: compact, [
        Text(context.t('worldOverview:spacingBody', args: {'n': data.cityGap}), style: compact ? _bodySmall : _body),
      ]);

  static String _tiles(BuildContext context, int n) => context.t('worldOverview:tiles', count: n);
  static String _rounds(BuildContext context, int n) => context.t('worldOverview:rounds', count: n);
}

/// The zoomed-out land with the cities and the lines between them, in a viewer to pan and zoom.
///
/// The land is the [WorldPicture], one picture. What is written and the marks are as large on the
/// screen at every zoom of the viewer (the viewer scales its child, so they are drawn the other
/// way round), and what is written is chosen by the zoom: the more is zoomed in, the more room
/// there is, so more names fit. A name that would lie over another is left out.
class _MapView extends StatefulWidget {
  final WorldOverviewData data;
  final void Function(Position at)? onJump;
  const _MapView({required this.data, this.onJump});

  /// How many of the links carry a label (the nearest ones); with very many rival cities fewer.
  static const int labelled = 8, labelledCrowded = 3;

  /// From this zoom of the viewer a country is named with the number of its cities too.
  static const double countsFrom = 1.6;

  @override
  State<_MapView> createState() => _MapViewState();
}

class _MapViewState extends State<_MapView> {
  final TransformationController _viewer = TransformationController();

  /// The zoom of the viewer, in steps (a quarter of an octave): the marks and names are made
  /// again when it moves from one step to the next.
  final ValueNotifier<double> _zoom = ValueNotifier(1);
  final WorldPicture _world = WorldPicture();

  @override
  void initState() {
    super.initState();
    _viewer.addListener(_onViewer);
    // The land is made in the background; it shows when it is there.
    _world.addListener(_onWorld);
  }

  void _onWorld() {
    if (mounted) setState(() {});
  }

  void _onViewer() {
    final z = _viewer.value.getMaxScaleOnAxis();
    if (z <= 0) return;
    final step = math.pow(2, (math.log(z) / math.ln2 * 4).round() / 4).toDouble();
    if (step != _zoom.value) _zoom.value = step;
  }

  @override
  void dispose() {
    _viewer.removeListener(_onViewer);
    _world.removeListener(_onWorld);
    _viewer.dispose();
    _zoom.dispose();
    _world.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    _world.ensure(data.state.map, data.explored, land: data.land, background: true);
    return LayoutBuilder(builder: (context, box) {
      final size = box.biggest;
      final world = data.bounds;
      // Little room at the sides on a phone; the top and the bottom keep room for the cards.
      final marginX = size.width < WorldOverview.narrow ? 12.0 : 48.0, marginY = 72.0;
      final scale = math.max(
          0.01,
          math.min((size.width - 2 * marginX) / world.width, (size.height - 2 * marginY) / world.height));
      final dx = (size.width - world.width * scale) / 2, dy = (size.height - world.height * scale) / 2;
      Offset at(num x, num y) => Offset(dx + (x - world.left) * scale, dy + (y - world.top) * scale);

      final viewer = InteractiveViewer(
        key: const ValueKey('world-viewer'),
        transformationController: _viewer,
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
                  painter: _OverviewPainter(data, _world.image, _world.tiles, at, scale, _zoom),
                ),
              ),
            ),
            Positioned.fill(
              child: ValueListenableBuilder<double>(
                valueListenable: _zoom,
                builder: (context, z, _) => Stack(children: _labels(data, at, z)),
              ),
            ),
          ]),
        ),
      );
      final jump = widget.onJump;
      if (jump == null || data.explored.limit == null) return viewer;
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapUp: (d) {
          // Where the mark is on the screen: in the picture, then as the viewer shows it.
          final own = nearestMark([for (final c in data.mine) c.position, ...data.units], d.localPosition,
              (p) => MatrixUtils.transformPoint(_viewer.value, at(p.x + 0.5, p.y + 0.5)), 24);
          if (own != null) jump(own);
        },
        child: viewer,
      );
    });
  }

  /// Rough size of [text] in [fontSize], in screen pixels: to see whether two names meet.
  static Size _measure(String text, double fontSize) {
    final lines = text.split('\n');
    final longest = lines.fold<int>(0, (m, l) => math.max(m, l.length));
    return Size(longest * fontSize * 0.56, lines.length * fontSize * 1.2);
  }

  /// The names and labels for the viewer at zoom [z], most important first; each is kept only
  /// where no other has been put already.
  List<Widget> _labels(WorldOverviewData data, Offset Function(num x, num y) at, double z) {
    Offset mid(Position p) => at(p.x + 0.5, p.y + 0.5);
    final taken = <Rect>[];
    final out = <Widget>[];

    /// Puts [text] centred on [anchor] (child pixels), [dy] screen pixels lower (the middle of its
    /// box, or its top when [fromTop], or its bottom a little above [anchor] when [above]), when there is room.
    void put(Key key, String text, Offset anchor, double fontSize, Color color,
        {double dy = 0, bool fromTop = false, bool above = false, FontWeight? weight, double width = 160}) {
      final m = _measure(text, fontSize);
      final centre = anchor * z + Offset(0, dy + (fromTop ? m.height / 2 : 0) - (above ? m.height / 2 + 4 : 0));
      final rect = Rect.fromCenter(center: centre, width: m.width, height: m.height);
      for (final t in taken) {
        if (t.overlaps(rect.inflate(2))) return;
      }
      taken.add(rect);
      out.add(Positioned(
        left: anchor.dx - width / 2 / z,
        width: width / z,
        top: (centre.dy - m.height / 2) / z,
        child: IgnorePointer(
          child: Text(text,
              key: key,
              textAlign: TextAlign.center,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: TextStyle(
                  color: color,
                  fontSize: fontSize / z,
                  fontWeight: weight,
                  height: 1.2,
                  shadows: [Shadow(color: Colors.black, blurRadius: 3 / z)])),
        ),
      ));
    }

    void country(int i, FactionView nv) {
      final centre = nv.centerOf(i);
      // The own faction is always named; the others where the display shows their land.
      if (i != nv.own && !data.explored.shows(centre)) return;
      final mine = i == nv.own;
      final full = nv.labelFor(i);
      final text = mine || z >= _MapView.countsFrom ? full : full.split('\n').first;
      put(ValueKey('world-faction-${nv.idOf(i)}'), text, mid(centre), mine ? 12 : 10,
          mine ? FactionView.ownBorder : const Color(0xE6FFFFFF),
          weight: mine ? FontWeight.w700 : FontWeight.w500, width: 140);
    }

    // The own country first, then the own cities (what the player looks for), then the other
    // countries from the largest, then the way to the nearest rival cities and their names.
    final nv = data.factions;
    if (nv?.own != null) country(nv!.own!, nv);
    for (final c in data.mine) {
      put(ValueKey('world-city-${c.id}'), c.name, mid(c.position), 11, const Color(0xFFBFD9FA), dy: 8, fromTop: true);
    }
    if (nv != null) {
      final order = [for (var i = 0; i < nv.length; i++) if (i != nv.own) i]
        ..sort((a, b) => nv.tilesOf(b).compareTo(nv.tilesOf(a)));
      for (final i in order) {
        country(i, nv);
      }
    }
    final linkLimit = data.isCrowded ? _MapView.labelledCrowded : _MapView.labelled;
    for (final l in data.links.take(linkLimit)) {
      final p = Offset.lerp(mid(l.from.position), mid(l.to.position), 0.5)!;
      put(
          ValueKey('world-link-${l.to.id}'),
          '${context.t('worldOverview:linkLabel', args: {'owner': l.to.ownerName, 'tiles': WorldOverview._tiles(context, l.distance)})}\n'
          '${[for (final t in WorldOverviewData.marchers) context.t('worldOverview:marchShort', args: {'unit': t.nameIn(context), 'n': l.turnsFor(t)})].join(' · ')}',
          p,
          11,
          WorldOverview._line,
          above: true,
          width: 180);
    }
    final named = data.namedRivals;
    for (final l in data.links) {
      final c = l.to;
      if (!named.contains(c.id)) continue;
      final recent = c.lastSeen == null ? '' : '\n${context.t('worldOverview:lastSeen', args: {'round': c.lastSeen!})}';
      put(ValueKey('world-city-${c.id}'), '${c.name}$recent', mid(c.position), 11, const Color(0xFFFFB4AB),
          dy: 8, fromTop: true);
    }
    // A rival city without a link (no own city left) is named when it is not crowded.
    if (data.links.isEmpty && !data.isCrowded) {
      for (final c in data.rivals) {
        final recent = c.lastSeen == null ? '' : '\n${context.t('worldOverview:lastSeen', args: {'round': c.lastSeen!})}';
        put(ValueKey('world-city-${c.id}'), '${c.name}$recent', mid(c.position), 11, const Color(0xFFFFB4AB),
            dy: 8, fromTop: true);
      }
    }
    return out;
  }

}

class _OverviewPainter extends CustomPainter {
  final WorldOverviewData data;

  /// The picture of the land, and the tiles it covers (null: no picture).
  final ui.Image? image;
  final Rect imageTiles;
  final Offset Function(num x, num y) at;
  final double scale;

  /// The zoom of the viewer (see the state of the view); the marks are drawn as large on the
  /// screen at every zoom.
  final ValueListenable<double> zoom;

  _OverviewPainter(this.data, this.image, this.imageTiles, this.at, this.scale, this.zoom) : super(repaint: zoom);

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

  /// A rival city's area is drawn once it is this many screen pixels wide: at less it is a smudge.
  static const double ringFrom = 26;

  @override
  void paint(Canvas canvas, Size size) {
    final z = zoom.value;
    final px = 1 / z; // one screen pixel, in the pixels of this canvas
    final tileOnScreen = scale * z;

    final img = image;
    if (img != null) {
      final sheet = Rect.fromPoints(at(imageTiles.left, imageTiles.top), at(imageTiles.right, imageTiles.bottom));
      canvas.drawImageRect(
          img,
          Offset.zero & Size(img.width.toDouble(), img.height.toDouble()),
          sheet,
          Paint()..filterQuality = tileOnScreen >= 3 ? FilterQuality.none : FilterQuality.medium);
      canvas.drawRect(
          sheet,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = px
            ..color = const Color(0x40FFFFFF));
    }

    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * px;
    for (final c in data.mine) {
      final ring = _diamond(c.position, c.reach);
      fill.color = const Color(0xFF81C784).withValues(alpha: 0.18);
      canvas.drawPath(ring, fill);
      stroke.color = const Color(0xFF81C784);
      canvas.drawPath(ring, stroke);
    }
    for (final c in data.rivals) {
      if ((2 * c.reach + 1) * tileOnScreen < ringFrom) continue;
      final ring = _diamond(c.position, c.reach);
      final colour = Allies.mark(c.ownerId, WorldOverview._rivalColor);
      fill.color = colour.withValues(alpha: 0.14);
      canvas.drawPath(ring, fill);
      stroke.color = colour;
      _dashes(canvas, ring, stroke, 6 * px, 4 * px);
    }

    final shadow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * px
      ..color = const Color(0x80000000);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * px
      ..color = WorldOverview._line;
    for (final l in data.drawnLinks) {
      final a = at(l.from.position.x + 0.5, l.from.position.y + 0.5);
      final b = at(l.to.position.x + 0.5, l.to.position.y + 0.5);
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
      _dashes(canvas, path, shadow, 8 * px, 6 * px);
      _dashes(canvas, path, line, 8 * px, 6 * px);
    }

    // Marks of a fixed size on the screen: with very many rival cities small ones, so that the
    // land under them can still be seen.
    void marker(OverviewCity c, Color color, double half, {required bool outline}) {
      final o = at(c.position.x + 0.5, c.position.y + 0.5);
      final rect = Rect.fromCenter(center: o, width: 2 * half * px, height: 2 * half * px);
      final shape = RRect.fromRectAndRadius(rect, Radius.circular(1.5 * px));
      canvas.drawRRect(shape, Paint()..color = color);
      canvas.drawRRect(
          shape,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (outline ? 1.4 : 0.8) * px
            ..color = outline ? Colors.white : const Color(0xCC000000));
    }

    // In an endless world the player's troops are marked too, and what the map showed last.
    if (data.explored.limit != null) {
      for (final p in data.units) {
        final o = at(p.x + 0.5, p.y + 0.5);
        canvas.drawCircle(o, 3.5 * px, Paint()..color = const Color(0xCC000000));
        canvas.drawCircle(o, 2.5 * px, Paint()..color = const Color(0xFFF4F1E8));
      }
      // Cut to the shown world: far out the view reaches round all of it.
      final view = [
        for (final c in MiniMapView.cut([for (final (x, y) in data.explored.view) Offset(x, y)], data.bounds)) (c.dx, c.dy)
      ];
      if (view.isNotEmpty) {
        final shape = Path()..addPolygon([for (final (x, y) in view) at(x, y)], true);
        final box = shape.getBounds();
        final gold = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * px
          ..color = WorldOverview._line;
        box.longestSide < 6 * px ? canvas.drawRect(Rect.fromCenter(center: box.center, width: 6 * px, height: 6 * px), gold) : canvas.drawPath(shape, gold);
      }
    }
    final crowded = data.isCrowded;
    for (final c in data.rivals) {
      marker(c, Allies.mark(c.ownerId, WorldOverview._rivalColor), crowded ? 2.2 : 4.5, outline: !crowded);
    }
    for (final c in data.mine) {
      marker(c, WorldOverview._mineColor, 5, outline: true);
    }
  }

  @override
  bool shouldRepaint(_OverviewPainter old) =>
      old.data != data || old.scale != scale || old.image != image || old.imageTiles != imageTiles;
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
        tooltip: context.t('worldOverview:title'),
        icon: const Icon(Icons.public, color: Colors.white),
        onPressed: onPressed,
      ),
    );
  }
}
