import 'place_signs.dart';
import '../hud/waiting_units.dart';
import '../widgets/waiting_mark.dart';
import '../hud/arrival_news.dart';
import '../widgets/arrival_mark.dart';
import '../hud/hud_style.dart';
import '../../widgets/map_description.dart' show RallyFlag, SettlerSite;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show Listenable, ValueListenable, ValueNotifier, visibleForTesting;
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show IconData, Icons;
import 'package:flutter/rendering.dart';
import 'package:game_core/game_core.dart';

import '../camera/iso_camera.dart';
import '../plan/wall_plan.dart';
import '../plan/wall_plan_draft.dart';
import '../theme/ui3d_theme.dart';
import 'ambient_clock.dart';
import 'building_eras.dart';
import 'by_identity.dart';
import '../../l10n/app_texts.dart';
import '../../widgets/founding_view.dart';
import 'city_zones.dart';
import 'claim_preview.dart';
import 'land_signs.dart';
import 'live_layer.dart';
import 'status_look.dart';
import 'territory_view.dart';
import 'defense_view.dart';
import 'reach_paint.dart';
import 'event_marks.dart';
import 'motion.dart';
import 'profile.dart';
import 'air_bases_view.dart';
import 'general_badge.dart';
import 'models.dart';
import 'sprite_cache.dart';
import 'scene.dart';
import 'gather_marks.dart';
import 'troop_badge.dart';
import 'terrain_field.dart';
import 'water_fx.dart';

/// Colours of the owners: the current player is always blue, opponents get the colour of their country where the game gives one
/// (see [assigned]), else the other colours in the order of their sorted ids (stable over a game).
class OwnerColors {
  /// The colours of the players of the game that is running where it fixes them: in a scenario every country has its own, so that
  /// neighbours can be told apart (set by the game screen from the factions of the scenario; empty in a free game).
  static Map<String, Color> assigned = const {};

  final Map<String, Color> _enemy;

  OwnerColors._(this._enemy);

  factory OwnerColors.of(Iterable<String> enemyIds) {
    final ids = enemyIds.toSet().toList()..sort();
    // A colour that is someone's by assignment is nobody else's.
    final free = [
      for (final c in Ui3dTheme.enemyColors)
        if (!assigned.containsValue(c)) c,
    ];
    return OwnerColors._({
      for (var i = 0; i < ids.length; i++) ids[i]: assigned[ids[i]] ?? free[i % free.length],
    });
  }

  Color of(String ownerId, {required bool own}) =>
      own ? Ui3dTheme.ownColor : (_enemy[ownerId] ?? Ui3dTheme.enemyColors.first);
}

/// A building about to be built, drawn see-through on its tile: green when
/// the game would take it there, red when not.
class PlacementGhost {
  final BuildingType type;
  final Position at;
  final bool ok;

  /// What the building would do to the land (a tower or a fortress; null: nothing to tell), worked out when it is first asked for:
  /// the ghost of every build button is made on every build of the panel, the answer is needed only for the one that is pressed.
  ClaimPreview? get claim => _claim ??= _claimOf?.call();

  ClaimPreview? _claim;
  final ClaimPreview? Function()? _claimOf;

  /// The state the claim is worked out in (two ghosts of the same place in different states are not the same ghost).
  final Object? _basis;

  PlacementGhost(this.type, this.at, {required this.ok, ClaimPreview? claim, ClaimPreview? Function()? claimOf, Object? basis})
      : _claim = claim,
        _claimOf = claimOf,
        _basis = basis;

  @override
  bool operator ==(Object other) =>
      other is PlacementGhost && other.type == type && other.at == at && other.ok == ok && identical(other._basis, _basis);

  @override
  int get hashCode => Object.hash(type, at, ok, identityHashCode(_basis));
}

/// The buildings the architects have planned, drawn see-through on the map
/// (set by the architect runner whenever the plans change).
final ValueNotifier<List<PlacementGhost>> plannedGhosts = ValueNotifier(const []);

/// How much of a planned building shows (0.5: half see-through).
const double plannedOpacity = 0.5;

/// What the scene layer shows besides the objects themselves.
class SceneOverlay {
  final Position? selectedTile;

  /// While a group is gathered: the tiles with units that can join it (false) or are in it (true), each with its mark.
  final Map<Position, bool> gather;
  final List<Position> moves;
  final String? selectedUnitId;
  final String? selectedBuildingId;

  /// Opponent tiles the selected unit can attack.
  final Set<Position> targets;

  /// The target of the fight verdict: a gold ring round its tile.
  final Position? focusTarget;

  /// The planned way of a travelling unit: its own tile first, the
  /// destination last (empty: none).
  final List<Position> route;

  /// Where on [route] the unit should stand at the end of turn 1, 2, ...
  final List<Position> routeStops;

  /// Destinations of own travelling units (a flag on each).
  final List<Position> goals;

  /// Own exploring units: where each stands and where it is heading.
  final List<(Position, Position)> exploring;

  /// The city sites of the autopilot's settlers.
  final List<SettlerSite> settlerSites;

  /// The player's rally points and the way to the selected building's.
  final List<RallyFlag> rallyFlags;

  /// Units of a mission on their way: a mark on the tile where each arrives.
  final List<Coming> arrivals;

  /// See [GameMap3D.named]; [occupied] are the tiles a unit stands on, which their signs keep clear.
  final List<WaitingUnit> named;

  /// The names of cities and places, written in the size [textScaler] gives.
  final List<PlaceSign> signs;
  final TextScaler textScaler;
  final List<Position> occupied;

  /// See [MapDescription.flight].
  final (Position, int)? flight;

  /// See [MapDescription.patrolAreas].
  final List<(Position, bool, int)> patrolAreas;

  /// See [MapDescription.airAim].
  final Position? airAim;

  /// See [GameMap3D.goalAreas].
  final List<Area> goalAreas;

  /// Units waiting to be handed over: grey, with their name.
  final List<WaitingUnit> waiting;
  final List<Position> rallyPath;

  /// The zones round the cities and the free sites for a selected settler
  /// (null: none).
  final FoundingView? founding;

  /// The city tiles, while they matter (null: not shown).
  final CityZoneView? zones;

  /// The borders of the land the player knows (null: the layer is off, or there is none).
  final TerritoryView? territory;

  /// The own borders shine in gold (the end of a game).
  final bool goldBorders;

  /// Whether the whole land is tinted (else only its outer tiles), and the name signs of the pieces of land (empty: none).
  final bool landTint;
  final List<LandSign> landSigns;

  /// How strongly the land of the owners is drawn: less than 1 where the far levels of the terrain (which hold it themselves) take over.
  final double territoryFade;

  /// Tower reach and enemy fire on the move tiles (null: none).
  final DefenseView? defense;

  /// Ruins, the sword's reach and a plague (random events; null: none).
  final EventMarks? events;

  final (Position, int)? missileRange;

  const SceneOverlay({
    this.missileRange,
    this.selectedTile,
    this.gather = const {},
    this.moves = const [],
    this.selectedUnitId,
    this.selectedBuildingId,
    this.targets = const {},
    this.focusTarget,
    this.route = const [],
    this.routeStops = const [],
    this.goals = const [],
    this.exploring = const [],
    this.settlerSites = const [],
    this.rallyFlags = const [],
    this.arrivals = const [],
    this.flight,
    this.patrolAreas = const [],
    this.airAim,
    this.goalAreas = const [],
    this.named = const [],
    this.signs = const [],
    this.textScaler = TextScaler.noScaling,
    this.occupied = const [],
    this.waiting = const [],
    this.rallyPath = const [],
    this.founding,
    this.zones,
    this.territory,
    this.goldBorders = false,
    this.landTint = false,
    this.landSigns = const [],
    this.territoryFade = 1,
    this.defense,
    this.events,
  });
}

/// The outlines of the borders on the screen, by owner: the tint band, the lines and the second colour between two players.
typedef _BorderPaths = ({Map<String, Path> tint, Map<String, Path> byOwner, Map<String, Path> inner});

/// The tint of the whole land of one view, chunk by chunk, and what the view before had (its paths are taken over where the
/// tiles of a chunk and their owners are the same).
class _LandTint {
  _LandTint(this.view, this.terrain, this.index, this.beforeIndex, this.beforePaths);

  final TerritoryView view;
  final Object? terrain;
  final Map<int, List<(Position, String)>> index, beforeIndex;
  final Map<int, Map<String, Path>> paths = {}, beforePaths;
}

/// Paints everything that moves or changes often: highlights, units,
/// buildings, mines and the water's glitter. Repaints with [clock].
class ScenePainter extends CustomPainter {
  final IsoCamera camera;
  final List<SceneObject> scene;
  final List<AirBaseBadge> airBases;
  final TerrainField field;
  final SceneOverlay overlay;
  final OwnerColors colors;
  final ModelPainter models;

  /// The eras the buildings are drawn in.
  final BuildingEras eras;
  final AmbientClock clock;

  /// Device pixels in a logical one (for drawing models as images
  /// that fall on whole pixels).
  final double devicePixelRatio;

  /// Visible water for the glitter and surf (empty: none drawn).
  final List<WaterTile> water;

  /// Whether the player has not seen tile p (opponents there are dimmed).
  final bool Function(Position p)? unseen;
  final void Function(Object error, StackTrace stack) onError;

  /// Animations of units and buildings, and the time for them.
  final SceneMotion? motion;
  final double Function()? motionTime;

  /// A building shown before it is built (while a build button is pressed
  /// or hovered).
  final ValueListenable<PlacementGhost?>? ghost;

  /// For a preview picture: these buildings are drawn see-through (with their
  /// opacity) instead of the architects' planned ones, without outlines.
  final List<(Building, double)>? previewGhosts;

  /// A wall plan: the one being laid out, or the selected architect's.
  final ValueListenable<WallPlanView?>? wallPlan;

  final Set<String> concealed;

  /// Equal for painters on the same ground (the same game, no tile of another kind): then what lies on the ground can be kept
  /// from one view of the land to the next. Null: nothing is kept that way.
  final Object? terrain;

  /// Which layer of the map this paints (see [ScenePass]), and what the two painters of a split map share.
  final ScenePass pass;
  final SceneSplit? split;

  /// The part of the ground plane on the screen: worked out once, for the thousands of tiles that ask (a city's zones
  /// alone are thousands, late in a game).
  late final Rect _screen = camera.visibleBase;

  /// Whether tile ([x], [y]) can show on the screen (see [IsoCamera.tileMayShow]).
  bool _shows(int x, int y) => IsoCamera.tileShowsIn(_screen, x, y);

  ScenePainter({
    this.pass = ScenePass.all,
    this.split,
    this.concealed = const {},
    this.terrain,
    required this.camera,
    required this.scene,
    this.airBases = const [],
    required this.field,
    required this.overlay,
    required this.colors,
    required this.models,
    this.eras = BuildingEras.none,
    required this.clock,
    this.devicePixelRatio = 1,
    this.water = const [],
    this.unseen,
    required this.onError,
    this.motion,
    this.motionTime,
    this.ghost,
    this.wallPlan,
    this.previewGhosts,
    Listenable? repaint,
  })  : _repaint = repaint,
        super(repaint: pass == ScenePass.still ? null : _changes(clock, repaint, ghost, wallPlan));

  final Listenable? _repaint;

  static Listenable _changes(AmbientClock clock, Listenable? repaint, Listenable? ghost, Listenable? wallPlan) =>
      Listenable.merge([clock, plannedGhosts, ?repaint, ?ghost, ?wallPlan]);

  /// What the moving layer is painted again for.
  Listenable get movingChanges => _changes(clock, _repaint, ghost, wallPlan);

  /// This painter for one layer of a split map.
  ScenePainter layer(ScenePass pass, SceneSplit split) => ScenePainter(
        pass: pass,
        split: split,
        concealed: concealed,
        terrain: terrain,
        camera: camera,
        scene: scene,
        airBases: airBases,
        field: field,
        overlay: overlay,
        colors: colors,
        models: models,
        eras: eras,
        clock: clock,
        devicePixelRatio: devicePixelRatio,
        water: water,
        unseen: unseen,
        onError: onError,
        motion: motion,
        motionTime: motionTime,
        ghost: ghost,
        previewGhosts: previewGhosts,
        wallPlan: wallPlan,
        repaint: _repaint,
      );

  bool get _drawsStill => pass != ScenePass.moving;
  bool get _drawsMoving => pass != ScenePass.still;

  /// The ground under the marks that pulse and the water that glitters: what stands there belongs to the moving layer.
  Iterable<Rect> _movingGround() sync* {
    final e = overlay.events;
    final tiles = <Position>[
      ...overlay.moves,
      ...overlay.targets,
      ?overlay.focusTarget,
      ?overlay.selectedTile,
      ...overlay.gather.keys,
      ...?overlay.zones?.spots,
      if (e != null) ...[
        ...e.mud,
        ...e.seabed,
        ...e.zone,
        ...e.flooded,
        for (final r in e.rings) r.at,
        ...e.plague,
        ...e.sick,
        ...e.aura,
        ?e.bearer,
        for (final r in e.ruins) r.at,
      ],
    ];
    for (final p in tiles) {
      if (_shows(p.x, p.y)) yield markBox(p, field.standHeight(p.x, p.y));
    }
    yield* _movingLines();
    for (final (x, y, _) in water) {
      yield markBox(Position(x: x, y: y), 0);
    }
  }

  /// Where the planned way, the exploring lines and their flags are drawn (as [_route] and [_exploring] draw them): they
  /// lie on the ground, so what stands there is drawn over them, in the moving layer as they are.
  Iterable<Rect> _movingLines() sync* {
    final visible = camera.visibleBase.inflate(64);
    Iterable<Rect> line(Position a, Position b) sync* {
      final from = _groundOf(a), to = _groundOf(b);
      // (small boxes along it: one box round a long slanting line would take in half the map)
      final steps = math.max(1, ((to - from).distance / 24).ceil());
      for (var i = 0; i <= steps; i++) {
        final box = Rect.fromCircle(center: Offset.lerp(from, to, i / steps)!, radius: 14);
        if (box.overlaps(visible)) yield box;
      }
    }

    Rect flag(Position p) {
      final base = _groundOf(p);
      return Rect.fromLTRB(base.dx - 2, base.dy - 23, base.dx + 12, base.dy + 1);
    }

    for (var i = 1; i < overlay.route.length; i++) {
      yield* line(overlay.route[i - 1], overlay.route[i]);
    }
    for (final (from, to) in overlay.exploring) {
      yield* line(from, to);
      yield flag(to);
    }
    yield* overlay.goals.map(flag);
    // The numbered stops keep their size on the screen.
    final k = math.max(1.0, 1 / (camera.zoom <= 0 ? 1.0 : camera.zoom));
    for (final p in overlay.routeStops) {
      yield Rect.fromCircle(center: _groundOf(p).translate(5 * k, -3 * k), radius: 15 * k);
    }
  }

  Set<SceneObject> _liveObjects() => split!.objects ??= liveObjects(scene,
      ground: _movingGround(),
      moves: (o) =>
          (o.own && (o.unit != null && o.unit!.id == overlay.selectedUnitId || o.building != null && o.building!.id == overlay.selectedBuildingId)) ||
          models.movesItself(o));

  @override
  void paint(Canvas canvas, Size size) {
    final watch = Stopwatch()..start();
    var saved = false;
    try {
      final cam = camera.copy()..viewport = size;
      final c = cam.centerBase;
      // Where the scene lies on the screen (the transform below), for models
      // drawn as images on whole pixels.
      final tx = size.width / 2 - c.dx * cam.zoom, ty = size.height / 2 - c.dy * cam.zoom;
      models.eras = eras;
      // (the moving layer does not age the models: those of the still layer are not drawn while its image is kept)
      models.beginFrame(sprites: SpriteGrid(cam.zoom, devicePixelRatio, tx, ty), ages: _drawsStill);
      canvas.save();
      saved = true;
      canvas.clipRect(Offset.zero & size);
      canvas.translate(size.width / 2, size.height / 2);
      canvas.scale(cam.zoom);
      canvas.translate(-c.dx, -c.dy);
      final t = clock.seconds;
      if (_drawsMoving) WaterEffects.paint(canvas, water, t);
      _tileMarks(canvas, t);
      if (_drawsMoving) {
        _route(canvas);
        if (overlay.exploring.isNotEmpty) _exploring(canvas);
      }
      final live = pass == ScenePass.all ? null : _liveObjects();
      final m = motion;
      final now = motionTime?.call() ?? 0;
      final badges = <(SceneObject, bool)>[];
      final buildingBadges = <Rect>[];
      // Where the action dots and health bars of the units lie: the name signs keep clear of them.
      final unitMarks = <Rect>[];
      for (final placed in scene) {
        final o = m == null ? placed : m.place(placed, now, field);
        final grow = m == null || o.kind == SceneKind.mine ? 1.0 : m.grow(o.id, now);
        if (grow <= 0) continue;
        if (grow < 1) {
          canvas.save();
          canvas.translate(o.ground.dx, o.ground.dy);
          canvas.scale(grow);
          canvas.translate(-o.ground.dx, -o.ground.dy);
        }
        final here = live == null || live.contains(placed) == (pass == ScenePass.moving);
        final dim = !o.own && o.kind != SceneKind.mine && (unseen?.call(o.position) ?? false);
        final hidden = o.own && o.kind == SceneKind.unit && concealed.contains(o.id);
        if (here && (dim || hidden)) {
          // (my own hidden ones stay easier to see than those of others out of sight)
          canvas.saveLayer(fadeBounds(o), Paint()..color = hidden ? const Color(0xC0000000) : const Color(0x8C000000));
        }
        if (here) _object(canvas, o, t, still: identical(o, placed), sprites: grow >= 1);
        if (here && (dim || hidden)) canvas.restore();
        if (grow < 1) canvas.restore();
        if (o.kind == SceneKind.unit && o.stackCount > 1 && grow >= 1) badges.add((o, dim));
        if (o.unit case final u? when overlay.signs.isNotEmpty) {
          final below = u.isAir && o.lift > 0 ? o.ground.translate(0, 13 - o.lift) : o.ground.translate(0, 5);
          unitMarks.add(Rect.fromCenter(center: below.translate(0, 1.6), width: 18, height: 6));
          if (u.currentHealth < u.maxHealth) {
            unitMarks.add(Rect.fromCenter(center: Offset(o.ground.dx, o.hitBox.top + 2), width: 18, height: 5));
          }
        }
        if (o.building case final b? when b.level > 1 || b.currentHealth < b.maxHealth) {
          // About where its level and health are drawn, for the counts to keep clear of.
          buildingBadges.add(Rect.fromCenter(center: Offset(o.ground.dx, o.hitBox.top + 2), width: 20, height: 11));
        }
      }
      if (!_drawsMoving) return;
      // The counts above everything, so no model covers them.
      _taken.clear();
      _troopBadges(canvas, badges, buildingBadges, SceneLayout.airBadgeAnchors(scene, airBases));
      for (final MapEntry(key: at, value: added) in overlay.gather.entries) {
        if (_shows(at.x, at.y)) GatherMarks.paint(canvas, GatherMarks.centre(_groundOf(at), camera.zoom), camera.zoom, added: added);
      }
      if (overlay.landSigns.isNotEmpty) _landSigns(canvas);
      if (overlay.events case final marks?) _battleMarks(canvas, marks);
      if (overlay.settlerSites.isNotEmpty) _settlerSites(canvas);
      if (overlay.rallyFlags.isNotEmpty || overlay.rallyPath.isNotEmpty) _rally(canvas);
      if (overlay.goalAreas.isNotEmpty) _goalAreas(canvas);
      for (final (centre, own, radius) in overlay.patrolAreas) {
        _airRim(canvas, centre, radius, own ? AirBaseView.ownPatrol : AirBaseView.enemyPatrol,
            const [(0.12, 0.38), (0.62, 0.88)]);
      }
      // (dashes and dots, unlike a mission goal, a border or a patrol)
      if (overlay.flight case (final centre, final radius)) {
        _airRim(canvas, centre, radius, const Color(0xFFFFFFFF), const [(0.05, 0.55), (0.78, 0.8)]);
      }
      if (overlay.airAim case final aim?) _airAim(canvas, aim);
      if (overlay.waiting.isNotEmpty) _waiting(canvas);
      if (overlay.named.isNotEmpty) _named(canvas);
      if (overlay.arrivals.isNotEmpty) _arrivals(canvas);
      if (overlay.signs.isNotEmpty) _nameSigns(canvas, [...buildingBadges, ...unitMarks]);
      if (overlay.targets.isNotEmpty) _targetMarkers(canvas, m, now, t);
      m?.paintEffects(canvas, now, field, models, (id, own) => colors.of(id, own: own), view: cam.visibleBase);
      _ghost(canvas, t);
      final preview = previewGhosts;
      preview == null ? _planned(canvas, t) : _preview(canvas, t, preview);
      _wallPlan(canvas, t);
    } catch (e, s) {
      onError(e, s);
    } finally {
      if (saved) canvas.restore();
      Ui3dProfile.sceneUs += watch.elapsedMicroseconds;
      if (_drawsStill) {
        Ui3dProfile.scenePaints++;
      } else {
        Ui3dProfile.movingPaints++;
      }
    }
  }

  /// The water around a swimming figure: a ring in the owner's colour under
  /// it, and in front of its feet the water with a line of foam.
  static void paintWater(Canvas canvas, Offset at, Color owner, double t, {required bool front}) {
    final swell = math.sin(t * 2.2 + at.dx) * 0.6;
    final rim = Rect.fromCenter(center: at, width: 19 + swell, height: 9.5 + swell / 2);
    if (!front) {
      canvas.drawOval(rim, Paint()..color = const Color(0xB33A86B8));
      canvas.drawOval(
          rim.inflate(1.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = owner);
      return;
    }
    final water = Path()
      ..moveTo(rim.left, at.dy - 3.5)
      ..lineTo(rim.right, at.dy - 3.5)
      ..arcTo(rim, 0, math.pi, false)
      ..close();
    canvas.drawPath(water, Paint()..color = const Color(0xD93A86B8));
    canvas.drawLine(
        Offset(rim.left + 2, at.dy - 3.5),
        Offset(rim.right - 2, at.dy - 3.5),
        Paint()
          ..strokeWidth = 1.2
          ..color = const Color(0xE6FFFFFF));
    canvas.drawArc(
        rim.inflate(1.5),
        0,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = owner);
  }

  /// The area of a unit drawn faded: its model, which [SceneObject.hitBox] already holds at its height, and the ground
  /// below, where its shadow lies.
  @visibleForTesting
  static Rect fadeBounds(SceneObject o) =>
      o.hitBox.expandToInclude(Rect.fromCircle(center: o.ground, radius: 8)).inflate(14);

  // Highlights on the ground ---------------------------------------------------

  Path _outline(Position p, {double inset = 0.06}) => Path()..addPolygon(_outlineLoop(p, inset), true);

  /// The corners of the outline of tile [p] and a few points along each edge,
  /// so that the outline lies on hills too.
  List<Offset> _outlineLoop(Position p, double inset) {
    final s = field.surface(p.x, p.y);
    final x = p.x.toDouble(), y = p.y.toDouble();
    final a = inset, b = 1 - inset;
    Offset at(double u, double v) => IsoProjection.toBase(x + u, y + v, s.heightAt(x + u, y + v) + 0.01);
    final points = [at(a, a)];
    const steps = 4;
    for (final (u0, v0, u1, v1) in [(a, a, b, a), (b, a, b, b), (b, b, a, b), (a, b, a, a)]) {
      for (var i = 1; i <= steps; i++) {
        final f = i / steps;
        points.add(at(u0 + (u1 - u0) * f, v0 + (v1 - v0) * f));
      }
    }
    return points;
  }

  // Random events ----------------------------------------------------------------

  /// A plague's region (purple), the sword's reach (blue) and the ruins.
  void _eventMarks(Canvas canvas, EventMarks e, double t, double pulse) {
    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    // Mud, fallen-dry seabed, the land a flood reaches, the flood water.
    for (final p in e.mud) {
      if (!_shows(p.x, p.y)) continue;
      fill.color = const Color(0xFF7A5230).withValues(alpha: 0.42);
      canvas.drawPath(_outline(p, inset: 0.02), fill);
    }
    for (final p in e.seabed) {
      if (!_shows(p.x, p.y)) continue;
      fill.color = const Color(0xFFD9C48E).withValues(alpha: 0.5);
      canvas.drawPath(_outline(p, inset: 0.02), fill);
    }
    for (final p in e.zone) {
      if (!_shows(p.x, p.y)) continue;
      final path = _outline(p, inset: 0.06);
      fill.color = const Color(0xFF4FA3E0).withValues(alpha: 0.16 + 0.05 * pulse);
      canvas.drawPath(path, fill);
      line
        ..color = const Color(0xFF8FD0FF).withValues(alpha: 0.75)
        ..strokeWidth = 1.3;
      canvas.drawPath(path, line);
    }
    for (final p in e.flooded) {
      if (!_shows(p.x, p.y)) continue;
      line
        ..color = const Color(0xFF9AD8FF).withValues(alpha: 0.55)
        ..strokeWidth = 1.2;
      canvas.drawPath(_outline(p, inset: 0.04), line);
    }
    // The rings of meteorites, with the rounds left in the middle.
    for (final r in e.rings) {
      if (!_shows(r.at.x, r.at.y)) continue;
      final path = _outline(r.at, inset: 0.05);
      fill.color = const Color(0xFFFF7A59).withValues(alpha: (r.rounds <= 1 ? 0.34 : 0.24) + 0.07 * pulse);
      canvas.drawPath(path, fill);
      line
        ..color = const Color(0xFFFFB199)
        ..strokeWidth = r.centre ? 2.6 : 1.8;
      canvas.drawPath(path, line);
      if (r.centre) {
        // The rounds left as dots on the middle tile (two rounds, two dots).
        final c = _groundOf(r.at).translate(0, -4);
        canvas.drawCircle(c, 10, Paint()..color = const Color(0xE6141A24));
        canvas.drawCircle(c, 10, line..strokeWidth = 1.6);
        final dots = Paint()..color = const Color(0xFFFFE3D9);
        for (var i = 0; i < r.rounds; i++) {
          canvas.drawCircle(c.translate((i - (r.rounds - 1) / 2) * 7.5, 0), 2.8, dots);
        }
      }
    }
    for (final p in e.plague) {
      if (!_shows(p.x, p.y)) continue;
      fill.color = const Color(0xFFB07CF0).withValues(alpha: 0.26 + 0.06 * pulse);
      canvas.drawPath(_outline(p, inset: 0.05), fill);
    }
    for (final p in e.sick) {
      if (!_shows(p.x, p.y)) continue;
      line
        ..color = const Color(0xFFD9B3F5)
        ..strokeWidth = 2.2;
      canvas.drawPath(_outline(p, inset: 0.14), line);
    }
    for (final p in e.aura) {
      if (!_shows(p.x, p.y)) continue;
      final path = _outline(p, inset: 0.08);
      fill.color = const Color(0xFF7EC8F0).withValues(alpha: 0.13 + 0.06 * pulse);
      canvas.drawPath(path, fill);
      line
        ..color = const Color(0xFF7EC8F0).withValues(alpha: 0.55)
        ..strokeWidth = 1.2;
      canvas.drawPath(path, line);
    }
    final bearer = e.bearer;
    if (bearer != null && _shows(bearer.x, bearer.y)) {
      line
        ..color = const Color(0xFFBFE8FF)
        ..strokeWidth = 2.4;
      canvas.drawPath(_outline(bearer, inset: 0.02), line);
    }
    for (final r in e.ruins) {
      if (!_shows(r.at.x, r.at.y)) continue;
      final color = r.sword ? const Color(0xFF7EC8F0) : const Color(0xFFE3C27E);
      line
        ..color = color.withValues(alpha: 0.6 + 0.3 * pulse)
        ..strokeWidth = 2.0;
      canvas.drawPath(_outline(r.at, inset: 0.1), line);
      final base = _groundOf(r.at);
      final c = base.translate(0, -17 - 2 * pulse);
      final diamond = Path()
        ..moveTo(c.dx, c.dy - 16)
        ..lineTo(c.dx + 12, c.dy)
        ..lineTo(c.dx, c.dy + 16)
        ..lineTo(c.dx - 12, c.dy)
        ..close();
      fill.color = const Color(0xE6141A24);
      canvas.drawPath(diamond, fill);
      line
        ..color = color
        ..strokeWidth = 1.8;
      canvas.drawPath(diamond, line);
      if (r.sword) {
        canvas.drawLine(c.translate(0, -9), c.translate(0, 8), line);
        canvas.drawLine(c.translate(-5, -2), c.translate(5, -2), line);
      } else {
        fill.color = color;
        canvas.drawCircle(c, 4.6, fill);
      }
    }
  }

  // City tiles ------------------------------------------------------------------

  static const _zoneGold = Color(0xFFE3C27E);

  /// The edge of tile [p] towards its neighbour in direction ([dx], [dy]),
  /// along the ground.
  Path _edge(Position p, int dx, int dy) => Path()..addPolygon(_edgeLine(p, dx, dy), false);

  /// The points of the line along the side ([dx], [dy]) of tile [p], on the ground.
  List<Offset> _edgeLine(Position p, int dx, int dy) {
    final s = field.surface(p.x, p.y);
    final x = p.x.toDouble(), y = p.y.toDouble();
    Offset at(double u, double v) => IsoProjection.toBase(x + u, y + v, s.heightAt(x + u, y + v) + 0.02);
    final (u0, v0, u1, v1) = switch ((dx, dy)) {
      (0, -1) => (0.0, 0.0, 1.0, 0.0),
      (1, 0) => (1.0, 0.0, 1.0, 1.0),
      (0, 1) => (1.0, 1.0, 0.0, 1.0),
      _ => (0.0, 1.0, 0.0, 0.0),
    };
    return [
      at(u0, v0),
      for (var i = 1; i <= 4; i++) at(u0 + (u1 - u0) * (i / 4), v0 + (v1 - v0) * (i / 4)),
    ];
  }

  /// The outer edges of [tiles] (the edges to a tile not in [tiles]).
  Path _rim(Set<Position> tiles) {
    final path = Path();
    for (final p in tiles) {
      if (!_shows(p.x, p.y)) continue;
      for (final (dx, dy) in const [(0, -1), (1, 0), (0, 1), (-1, 0)]) {
        if (!tiles.contains(Position(x: p.x + dx, y: p.y + dy))) path.addPath(_edge(p, dx, dy), Offset.zero);
      }
    }
    return path;
  }

  /// [path] in dashes of [on] with gaps of [off].
  static Path _dashed(Path path, double on, double off) {
    final out = Path();
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        out.addPath(m.extractPath(d, math.min(d + on, m.length)), Offset.zero);
        d += on + off;
      }
    }
    return out;
  }

  /// The borders of the land: a light tint on the outermost tiles and a line along the edge, in the colour of the owner; where
  /// two players meet the line has both colours (the other one thinner, on top).
  void _territory(Canvas canvas, TerritoryView v) {
    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Color colorOf(String id) => colors.of(id, own: id == v.me);
    // The whole land, lightly: the band below it then reads as the stronger edge of the same tint.
    if (overlay.landTint) _wholeLand(canvas, v, fill, colorOf);
    final (tint: tint, byOwner: byOwner, inner: inner) = _borderPaths(v);
    for (final e in tint.entries) {
      fill.color = colorOf(e.key).withValues(alpha: overlay.landTint ? 0.12 : 0.13);
      canvas.drawPath(e.value, fill);
    }
    line
      ..color = const Color(0x66000000)
      ..strokeWidth = 4.4;
    for (final path in byOwner.values) {
      canvas.drawPath(path, line);
    }
    for (final e in byOwner.entries) {
      line
        ..color = colorOf(e.key)
        ..strokeWidth = 2.6;
      canvas.drawPath(e.value, line);
    }
    for (final e in inner.entries) {
      line
        ..color = colorOf(e.key)
        ..strokeWidth = 1.1;
      canvas.drawPath(e.value, line);
    }
    final mine = byOwner[v.me];
    if (overlay.goldBorders && mine != null) {
      line
        ..color = const Color(0x59FFD978)
        ..strokeWidth = 7;
      canvas.drawPath(mine, line);
      line
        ..color = const Color(0xFFFFE29A)
        ..strokeWidth = 2.6;
      canvas.drawPath(mine, line);
    }
  }

  static (Object, _BorderPaths)? _borders;

  /// The points of outlines and sides on the hills, for one [terrain]: they are the same in every view of the camera, and
  /// working out the heights under them anew in each frame of a scroll or zoom was most of its time far out.
  static Object? _linesOn;
  static final Map<int, List<Offset>> _lines = {};

  /// Far more than the screen shows at once (some thousand tiles far out).
  static const _linesKept = 60000;

  /// [make] for the tile [x], [y] and the line [kind] (0: its whole outline, 1 to 4: a side), kept while the ground stays.
  List<Offset> _kept(int x, int y, int kind, List<Offset> Function() make) {
    final on = terrain;
    if (on == null) return make();
    if (on != _linesOn || _lines.length >= _linesKept) {
      _lines.clear();
      _linesOn = on;
    }
    // (no shifts: in a browser they keep 32 bits only)
    return _lines[(x * 0x100000 + y) * 8 + kind] ??= make();
  }

  List<Offset> _tileLoop(Position p) => _kept(p.x, p.y, 0, () => _outlineLoop(p, 0));

  List<Offset> _sideLine(int x, int y, int dx, int dy) =>
      _kept(x, y, dx != 0 ? (dx > 0 ? 1 : 2) : (dy > 0 ? 3 : 4), () => _edgeLine(Position(x: x, y: y), dx, dy));

  /// The outlines of the tint band and of the border lines of [v] as far as the screen shows them. Kept while the land, the
  /// ground and the view of the camera stay: most frames of an animation move none of them, and the paths are some thousand
  /// outlines on the hills.
  _BorderPaths _borderPaths(TerritoryView v) {
    final shown = camera.visibleBase;
    final key = terrain == null ? null : (ByIdentity(v), terrain, shown);
    final kept = _borders;
    if (key != null && kept != null && kept.$1 == key) return kept.$2;
    // Every tile of the border is asked about; the screen is worked out once, not for each of them.
    final shows = camera.tilesMayShow();
    final tint = <String, Path>{};
    for (final (p, owner) in v.band) {
      // (the points go straight into the owner's path: a path for each tile, copied over, costs twice as much in a browser)
      if (shows(p.x, p.y)) (tint[owner] ??= Path()).addPolygon(_tileLoop(p), true);
    }
    final byOwner = <String, Path>{};
    final inner = <String, Path>{};
    for (final e in v.edges) {
      if (!shows(e.x, e.y)) continue;
      final line = _sideLine(e.x, e.y, e.dx, e.dy);
      (byOwner[e.owner] ??= Path()).addPolygon(line, false);
      final other = e.other;
      if (other != null) (inner[other] ??= Path()).addPolygon(line, false);
    }
    final paths = (tint: tint, byOwner: byOwner, inner: inner);
    if (key != null) _borders = (key, paths);
    return paths;
  }

  /// The chunks of tiles (of this many on a side) the tint of the whole land is kept in.
  static const _tintShift = 4, _tintChunk = 1 << _tintShift;
  static const _tintChunksKept = 1500;
  static _LandTint? _tint;

  static int _chunkKey(int cx, int cy) => cx * 100003 + cy;

  /// Tints the whole land: the outline of every tile in one path for each owner and chunk, made when the chunk first shows and kept
  /// while the view is the same (the land of a big map is tens of thousands of tiles; only the chunks on the screen are drawn).
  /// The outlines follow the terrain, which does not change under a view.
  void _wholeLand(Canvas canvas, TerritoryView v, Paint fill, Color Function(String) colorOf) {
    var kept = _tint;
    if (kept == null || !identical(kept.view, v) || kept.paths.length > _tintChunksKept) {
      final index = <int, List<(Position, String)>>{};
      for (final t in v.land) {
        (index[_chunkKey(Position.floorShift(t.$1.x, _tintShift), Position.floorShift(t.$1.y, _tintShift))] ??= []).add(t);
      }
      // What the last view had is looked at once more: most of the land is as it was.
      final before = kept != null && terrain != null && kept.terrain == terrain ? kept : null;
      kept = _tint = _LandTint(v, terrain, index, before?.index ?? const {}, before?.paths ?? const {});
    }
    final r = camera.visibleTiles();
    for (var cx = (r.minX / _tintChunk).floor(); cx <= (r.maxX / _tintChunk).floor(); cx++) {
      for (var cy = (r.minY / _tintChunk).floor(); cy <= (r.maxY / _tintChunk).floor(); cy++) {
        final key = _chunkKey(cx, cy);
        final tiles = kept.index[key];
        if (tiles == null) continue;
        final paths = kept.paths[key] ??= () {
          final old = kept!.beforePaths[key];
          if (old != null && _sameTiles(kept.beforeIndex[key]!, tiles)) return old;
          final byOwner = <String, Path>{};
          for (final (p, owner) in tiles) {
            (byOwner[owner] ??= Path()).addPolygon(_outlineLoop(p, 0), true);
          }
          return byOwner;
        }();
        for (final e in paths.entries) {
          fill.color = colorOf(e.key).withValues(alpha: 0.17);
          canvas.drawPath(e.value, fill);
        }
      }
    }
  }

  static bool _sameTiles(List<(Position, String)> a, List<(Position, String)> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].$2 != b[i].$2 || a[i].$1.x != b[i].$1.x || a[i].$1.y != b[i].$1.y) return false;
    }
    return true;
  }

  void _cityZones(Canvas canvas, CityZoneView z) {
    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Own city tiles: a light gold fill and a solid edge.
    fill.color = _zoneGold.withValues(alpha: 0.16);
    for (final p in z.own) {
      if (_shows(p.x, p.y)) canvas.drawPath(_outline(p, inset: 0), fill);
    }
    final ownRim = _rim(z.own);
    line
      ..color = const Color(0x80000000)
      ..strokeWidth = 4.6;
    canvas.drawPath(ownRim, line);
    line
      ..color = _zoneGold
      ..strokeWidth = 2.6;
    canvas.drawPath(ownRim, line);
    // Other players' cities: hatched in their colour, a dotted edge.
    final byOwner = <String, Set<Position>>{};
    z.foreign.forEach((p, o) => (byOwner[o] ??= {}).add(p));
    for (final e in byOwner.entries) {
      final c = colors.of(e.key, own: false);
      for (final p in e.value) {
        if (!_shows(p.x, p.y)) continue;
        final tile = _outline(p, inset: 0);
        fill.color = c.withValues(alpha: 0.14);
        canvas.drawPath(tile, fill);
        final b = tile.getBounds();
        canvas.save();
        canvas.clipPath(tile);
        line
          ..color = c.withValues(alpha: 0.55)
          ..strokeWidth = 1.4;
        for (var x = b.left - b.height; x < b.right; x += 6) {
          canvas.drawLine(Offset(x, b.bottom), Offset(x + b.height, b.top), line);
        }
        canvas.restore();
      }
      final rim = _dashed(_rim(e.value), 1.5, 5);
      line
        ..color = const Color(0x80000000)
        ..strokeWidth = 5;
      canvas.drawPath(rim, line);
      line
        ..color = c
        ..strokeWidth = 3.2;
      canvas.drawPath(rim, line);
    }
  }

  /// Free tiles to build on: a hammer in a ring.
  void _buildSpots(Canvas canvas, CityZoneView z, double pulse) {
    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final p in z.spots) {
      if (!_shows(p.x, p.y)) continue;
      final b = _outline(p, inset: 0.2).getBounds();
      final r = b.height * 0.42;
      final c = b.center;
      fill.color = const Color(0xEB131A24);
      canvas.drawCircle(c, r, fill);
      line
        ..color = _zoneGold.withValues(alpha: 0.75 + 0.25 * pulse)
        ..strokeWidth = 1.6;
      canvas.drawCircle(c, r, line);
      final icon = _hammer(r * 1.25);
      icon.paint(canvas, c - Offset(icon.width / 2, icon.height / 2));
    }
  }

  /// The reaches of air defence, towers and radar (see [paintReach]).
  void _reaches(Canvas canvas, DefenseView d) {
    for (final a in d.areas) {
      final area = Path();
      for (final p in a.tiles) {
        if (_shows(p.x, p.y)) area.addPath(_outline(p, inset: 0), Offset.zero);
      }
      paintReach(canvas, a.kind, a.enemy, area, _rim(a.tiles), outlineOnly: a.enemy && d.enemyOutlineOnly);
    }
  }

  static final Map<String, TextPainter> _dangerText = {};

  /// The expected tower damage on a danger tile, e.g. "−14".
  static TextPainter _dangerLabel(String text) => _dangerText[text] ??= TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
            text: text,
            style: const TextStyle(color: Color(0xFF1B1408), fontSize: 9.5, fontWeight: FontWeight.w800, height: 1)),
      )..layout();

  static final Map<int, TextPainter> _hammers = {};

  /// The hammer of a build site, [size] pixels high.
  static TextPainter _hammer(double size) => _hammers[size.round()] ??= TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(Icons.construction_rounded.codePoint),
          style: TextStyle(
            fontFamily: Icons.construction_rounded.fontFamily,
            package: Icons.construction_rounded.fontPackage,
            fontSize: size.roundToDouble(),
            color: _zoneGold,
          ),
        ),
      )..layout();

  void _tileMarks(Canvas canvas, double t) {
    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 2 / 1.6);
    final territory = overlay.territory;
    if (_drawsStill && territory != null && overlay.territoryFade > 0) {
      final fade = overlay.territoryFade;
      if (fade < 1) canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, fade));
      _territory(canvas, territory);
      if (fade < 1) canvas.restore();
    }
    final zones = overlay.zones;
    if (_drawsStill && zones != null) _cityZones(canvas, zones);
    final founding = overlay.founding;
    if (_drawsStill && founding != null) _founding(canvas, founding);
    final missileRange = overlay.missileRange;
    if (_drawsStill && missileRange != null) {
      final (center, radius) = missileRange;
      final diamond = Path()
        ..addPolygon([
          _groundOf(Position(x: center.x - radius, y: center.y)),
          _groundOf(Position(x: center.x, y: center.y - radius)),
          _groundOf(Position(x: center.x + radius, y: center.y)),
          _groundOf(Position(x: center.x, y: center.y + radius)),
        ], true);
      canvas.drawPath(diamond, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Ui3dTheme.selection);
    }
    final defense = overlay.defense;
    if (_drawsStill && defense != null && defense.rings.isNotEmpty) _reaches(canvas, defense);
    if (!_drawsMoving) return;
    if (zones != null) _buildSpots(canvas, zones, pulse);
    final events = overlay.events;
    if (events != null) _eventMarks(canvas, events, t, pulse);
    // The tiles to move to: one fill and one line for all of them, not a fill
    // and a line for each. On level ground their outlines keep a gap of about
    // 5.7 pixels from one tile to the next (each is 0.1 tile in from its edge,
    // a line is 1.8 wide): none touches another, so this draws the same
    // pixels. On steep ground two outlines can overlap: the overlap is then
    // blended once, not twice. A tile whose outline turns the other way
    // (a steep slope facing away) goes into a path of its own, so that its
    // winding cannot cancel the others' fill.
    final facing = Path(), away = Path();
    var facingTiles = 0, awayTiles = 0;
    for (final p in overlay.moves) {
      if (!_shows(p.x, p.y)) continue;
      final loop = _outlineLoop(p, 0.1);
      var twice = 0.0;
      for (var i = 0; i < loop.length; i++) {
        final q = loop[(i + 1) % loop.length], o = loop[i];
        twice += o.dx * q.dy - q.dx * o.dy;
      }
      if (twice >= 0) {
        facing.addPolygon(loop, true);
        facingTiles++;
      } else {
        away.addPolygon(loop, true);
        awayTiles++;
      }
    }
    for (final (path, tiles) in [(facing, facingTiles), (away, awayTiles)]) {
      if (tiles == 0) continue;
      fill.color = Ui3dTheme.moveTarget.withValues(alpha: 0.16 + 0.08 * pulse);
      canvas.drawPath(path, fill);
      line
        ..color = Ui3dTheme.moveTarget.withValues(alpha: 0.85)
        ..strokeWidth = 1.8;
      canvas.drawPath(path, line);
    }
    // Move tiles in reach of an enemy tower: amber stripes inside the green
    // outline (still a tile to move to); the tower damage as a number only
    // where it differs between tiles (else the unit panel names it).
    if (defense != null) {
      final sameDamage = defense.danger.values.toSet().length <= 1;
      for (final e in defense.danger.entries) {
        final p = e.key;
        if (!_shows(p.x, p.y)) continue;
        final path = _outline(p, inset: 0.16);
        final b = path.getBounds();
        canvas.save();
        canvas.clipPath(path);
        line
          ..color = Ui3dTheme.towerFire.withValues(alpha: 0.75)
          ..strokeWidth = 1.6;
        for (var x = b.left - b.height; x < b.right; x += 6) {
          canvas.drawLine(Offset(x, b.bottom), Offset(x + b.height, b.top), line);
        }
        canvas.restore();
        if (!sameDamage) {
          final c = b.center.translate(0, -b.height * 0.05);
          final dmg = _dangerLabel('\u2212${e.value}');
          final r = RRect.fromRectAndRadius(
              Rect.fromCenter(center: c, width: dmg.width + 10, height: 15), const Radius.circular(7.5));
          fill.color = Ui3dTheme.towerFire;
          canvas.drawRRect(r, fill);
          dmg.paint(canvas, c - Offset(dmg.width / 2, dmg.height / 2));
        }
      }
    }
    // Tiles the selected unit can attack: a red outline on the ground, so
    // the target reads even under a crowd of units in the opponent's red.
    for (final p in overlay.targets) {
      if (!_shows(p.x, p.y)) continue;
      final path = _outline(p, inset: 0.06);
      fill.color = Ui3dTheme.attack.withValues(alpha: 0.18 + 0.12 * pulse);
      canvas.drawPath(path, fill);
      line
        ..color = const Color(0x8C000000)
        ..strokeWidth = 4.4;
      canvas.drawPath(path, line);
      line
        ..color = Ui3dTheme.attack.withValues(alpha: 0.8 + 0.2 * pulse)
        ..strokeWidth = 2.4;
      canvas.drawPath(path, line);
    }
    final focus = overlay.focusTarget;
    if (focus != null && _shows(focus.x, focus.y)) {
      // A thick gold ring (with a dark edge) round the one the verdict is about.
      final ring = _outline(focus, inset: -0.04);
      line
        ..color = const Color(0xB3000000)
        ..strokeWidth = 7.5;
      canvas.drawPath(ring, line);
      line
        ..color = Ui3dTheme.selection
        ..strokeWidth = 4.2;
      canvas.drawPath(ring, line);
    }
    for (final MapEntry(key: at, value: added) in overlay.gather.entries) {
      if (!added || at == overlay.selectedTile || !_shows(at.x, at.y)) continue;
      final path = _outline(at, inset: 0.02);
      fill.color = Ui3dTheme.selection.withValues(alpha: 0.2);
      canvas.drawPath(path, fill);
      line
        ..color = const Color(0x66000000)
        ..strokeWidth = 4.6;
      canvas.drawPath(path, line);
      line
        ..color = Ui3dTheme.selection
        ..strokeWidth = 2.6;
      canvas.drawPath(path, line);
    }
    final sel = overlay.selectedTile;
    if (sel != null) {
      final path = _outline(sel, inset: 0.02);
      fill.color = Ui3dTheme.selection.withValues(alpha: 0.14 + 0.12 * pulse);
      canvas.drawPath(path, fill);
      line
        ..color = const Color(0x66000000)
        ..strokeWidth = 4.6;
      canvas.drawPath(path, line);
      line
        ..color = Ui3dTheme.selection.withValues(alpha: 0.75 + 0.25 * pulse)
        ..strokeWidth = 2.6;
      canvas.drawPath(path, line);
    }
  }

  static const Color _routeColor = Color(0xFFFFD54F);
  static const Color _exploreColor = Color(0xFF4DD0E1);

  /// A settler is selected: the zone round each known city where no city
  /// may be founded (red, dashed), and the free tiles it could found on now.
  void _founding(Canvas canvas, FoundingView v) {
    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final p in v.sites) {
      if (!_shows(p.x, p.y)) continue;
      fill.color = FoundingView.freeColor.withValues(alpha: 0.24);
      canvas.drawPath(_outline(p, inset: 0.14), fill);
    }
    for (final city in v.cities) {
      final h = field.standHeight(city.position.x, city.position.y);
      final corners = [for (final o in FoundingView.diamond(city.position, v.gap)) IsoProjection.toBase(o.dx + 0.5, o.dy + 0.5, h)];
      final path = Path()..addPolygon(corners, true);
      if (!path.getBounds().overlaps(camera.visibleBase)) continue;
      fill.color = FoundingView.blockColor.withValues(alpha: 0.16);
      canvas.drawPath(path, fill);
      final dashes = _dashed(path, 9, 6);
      line
        ..color = const Color(0x66000000)
        ..strokeWidth = 4;
      canvas.drawPath(dashes, line);
      line
        ..color = FoundingView.blockColor
        ..strokeWidth = 2.2;
      canvas.drawPath(dashes, line);
    }
  }

  /// The goals of own exploring units: a dashed line from the unit and a
  /// flag on the goal.
  void _exploring(Canvas canvas) {
    final shadow = Paint()
      ..color = const Color(0x73000000)
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;
    final line = Paint()
      ..color = _exploreColor
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (final (from, to) in overlay.exploring) {
      if (!_shows(from.x, from.y) && !_shows(to.x, to.y)) continue;
      final path = Path()
        ..moveTo(_groundOf(from).dx, _groundOf(from).dy)
        ..lineTo(_groundOf(to).dx, _groundOf(to).dy);
      final dashes = _dashed(path, 8, 6);
      canvas.drawPath(dashes, shadow..style = PaintingStyle.stroke);
      canvas.drawPath(dashes, line..style = PaintingStyle.stroke);
      if (!_shows(to.x, to.y)) continue;
      final base = _groundOf(to);
      final top = base.translate(0, -22);
      canvas.drawLine(
          base,
          top,
          Paint()
            ..color = const Color(0xFF4E342E)
            ..strokeWidth = 1.6);
      final flag = Path()
        ..moveTo(top.dx, top.dy)
        ..lineTo(top.dx + 11, top.dy + 4)
        ..lineTo(top.dx, top.dy + 8)
        ..close();
      canvas.drawPath(flag, Paint()..color = _exploreColor);
    }
  }

  /// The sites the autopilot takes settlers to: in gold (not the red of the travel flags), the tile outlined and the
  /// settler named, as a city cannot be taken back.
  void _settlerSites(Canvas canvas) {
    final k = 1 / (camera.zoom <= 0 ? 1.0 : camera.zoom);
    for (final site in overlay.settlerSites) {
      final p = site.position;
      if (!_shows(p.x, p.y)) continue;
      final h = field.standHeight(p.x, p.y);
      final diamond = Path()
        ..addPolygon([
          IsoProjection.toBase(p.x.toDouble(), p.y.toDouble(), h),
          IsoProjection.toBase(p.x + 1.0, p.y.toDouble(), h),
          IsoProjection.toBase(p.x + 1.0, p.y + 1.0, h),
          IsoProjection.toBase(p.x.toDouble(), p.y + 1.0, h),
        ], true);
      canvas.drawPath(diamond, Paint()..color = HudStyle.gold.withValues(alpha: 0.28));
      canvas.drawPath(
          diamond,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..color = HudStyle.gold);
      final base = _groundOf(p);
      canvas.save();
      canvas.translate(base.dx, base.dy);
      canvas.scale(k);
      canvas.drawLine(
          Offset.zero,
          const Offset(0, -28),
          Paint()
            ..color = const Color(0xFF4E342E)
            ..strokeWidth = 2);
      canvas.drawPath(
          Path()
            ..moveTo(0, -28)
            ..lineTo(15, -23)
            ..lineTo(0, -18)
            ..close(),
          Paint()..color = HudStyle.gold);
      final name = _signText(site.label, 12, FontWeight.w700, HudStyle.text);
      final back = Rect.fromCenter(center: const Offset(0, -42), width: name.width + 14, height: name.height + 8);
      canvas.drawRRect(RRect.fromRectAndRadius(back, const Radius.circular(9)), Paint()..color = const Color(0xE6101722));
      name.paint(canvas, back.topLeft + const Offset(7, 4));
      canvas.restore();
    }
  }

  /// The rally points: the tile outlined, a gold flag and the building's name; and the dashed way to the selected one.
  void _rally(Canvas canvas) {
    final path = overlay.rallyPath;
    if (path.length > 1) {
      final line = Path()..moveTo(_groundOf(path.first).dx, _groundOf(path.first).dy);
      for (final p in path.skip(1)) {
        line.lineTo(_groundOf(p).dx, _groundOf(p).dy);
      }
      final dashes = _dashed(line, 8, 6);
      canvas.drawPath(
          dashes,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0x99000000)
            ..strokeWidth = 4.2);
      canvas.drawPath(
          dashes,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = HudStyle.gold
            ..strokeWidth = 2.2);
    }
    final k = 1 / (camera.zoom <= 0 ? 1.0 : camera.zoom);
    for (final flag in overlay.rallyFlags) {
      final p = flag.position;
      if (!_shows(p.x, p.y)) continue;
      final h = field.standHeight(p.x, p.y);
      canvas.drawPath(
          Path()
            ..addPolygon([
              IsoProjection.toBase(p.x.toDouble(), p.y.toDouble(), h),
              IsoProjection.toBase(p.x + 1.0, p.y.toDouble(), h),
              IsoProjection.toBase(p.x + 1.0, p.y + 1.0, h),
              IsoProjection.toBase(p.x.toDouble(), p.y + 1.0, h),
            ], true),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..color = HudStyle.gold);
      final base = _groundOf(p);
      canvas.save();
      canvas.translate(base.dx, base.dy);
      canvas.scale(k);
      canvas.drawLine(
          Offset.zero,
          const Offset(0, -34),
          Paint()
            ..color = const Color(0xFF2B1F10)
            ..strokeWidth = 3.4);
      final cloth = Path()
        ..moveTo(0, -34)
        ..lineTo(18, -28)
        ..lineTo(0, -21)
        ..close();
      canvas.drawPath(cloth, Paint()..color = HudStyle.gold);
      canvas.drawPath(
          cloth,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = const Color(0xFF2B1F10));
      if (flag.label.isNotEmpty) {
        final name = _signText(flag.label, 12, FontWeight.w700, HudStyle.text);
        final back = Rect.fromCenter(center: const Offset(0, 16), width: name.width + 14, height: name.height + 6);
        canvas.drawRRect(RRect.fromRectAndRadius(back, const Radius.circular(8)), Paint()..color = const Color(0xE6101722));
        name.paint(canvas, back.topLeft + const Offset(7, 3));
        _taken.add(back.shift(base * camera.zoom));
      }
      canvas.restore();
      _taken.add(Rect.fromLTWH(base.dx * camera.zoom - 2, base.dy * camera.zoom - 36, 22, 36));
    }
  }

  /// What waits to be handed over: a broken frame on its tile, a grey figure and, not too far out, its name.
  void _waiting(Canvas canvas) {
    final k = 1 / (camera.zoom <= 0 ? 1.0 : camera.zoom);
    final zoom = camera.zoom;
    // Far out only the marks stay.
    final names = <String, TextPainter>{
      if (zoom >= .6)
        for (final unit in overlay.waiting)
          if (unit.name.isNotEmpty) unit.name: _signText(unit.name, 12, FontWeight.w700, HudStyle.text),
    };
    final signs = zoom < .6
        ? const <(List<WaitingUnit>, Rect)>[]
        : waitingSigns(WaitingUnit.groups(overlay.waiting), (p) => _groundOf(p) * zoom, (name) => names[name]!.width + 14, zoom);
    void sign(List<WaitingUnit> group, Rect rect) => _sign(canvas, names[group.first.name]!, rect, zoom);

    // (a unit alone carries its sign with it; the sign of a group lies over all its figures)
    final alone = {for (final (group, rect) in signs) if (group.length == 1) group.single.place: (group, rect)};
    for (final unit in overlay.waiting) {
      final p = unit.place;
      if (!_shows(p.x, p.y)) continue;
      final h = field.standHeight(p.x, p.y);
      paintWaitingFrame(canvas, [
        IsoProjection.toBase(p.x.toDouble(), p.y.toDouble(), h),
        IsoProjection.toBase(p.x + 1.0, p.y.toDouble(), h),
        IsoProjection.toBase(p.x + 1.0, p.y + 1.0, h),
        IsoProjection.toBase(p.x.toDouble(), p.y + 1.0, h),
      ], 2.5 * k);
      paintWaitingFigure(canvas, _groundOf(p), unit.type, 30);
      if (alone[p] case (final group, final rect)) sign(group, rect);
    }
    for (final (group, rect) in signs) {
      if (group.length > 1) sign(group, rect);
    }
  }

  /// The marks of what is on its way, the same size on the screen however far the view is.
  void _arrivals(Canvas canvas) {
    final k = 1 / (camera.zoom <= 0 ? 1.0 : camera.zoom);
    for (final coming in overlay.arrivals) {
      final p = coming.place;
      if (!_shows(p.x, p.y)) continue;
      final base = _groundOf(p);
      canvas.save();
      canvas.translate(base.dx, base.dy);
      canvas.scale(k);
      paintArrivalMark(canvas, Offset.zero, coming.kind, coming.rounds, 28);
      canvas.restore();
      _taken.add(Rect.fromCenter(center: base * camera.zoom, width: 36, height: 36));
    }
  }

  /// The name signs of the player's own units a mission names: a sign only, which takes no tap.
  void _named(Canvas canvas) {
    final zoom = camera.zoom;
    if (zoom < .6) return;
    final names = <String, TextPainter>{
      for (final unit in overlay.named) unit.name: _signText(unit.name, 12, FontWeight.w700, HudStyle.text),
    };
    // (a sign moves off the figures of others, and off what stands there)
    final signs = waitingSigns(WaitingUnit.groups(overlay.named), (p) => _groundOf(p) * zoom,
        (name) => names[name]!.width + 14, zoom,
        others: overlay.occupied);
    for (final (group, rect) in signs) {
      if (group.any((u) => _shows(u.place.x, u.place.y))) _sign(canvas, names[group.first.name]!, rect, zoom);
    }
  }

  /// What the counts and signs of this picture cover, in screen pixels: the place signs keep clear of it.
  final List<Rect> _taken = [];

  void _take(Rect base, double zoom) => _taken.add(Rect.fromPoints(base.topLeft * zoom, base.bottomRight * zoom));

  /// The names of the cities and places, over everything that is written on the map.
  void _nameSigns(Canvas canvas, List<Rect> marks) {
    final zoom = camera.zoom <= 0 ? 1.0 : camera.zoom;
    final shown = [for (final p in overlay.signs) if (_shows(p.at.x, p.at.y)) p];
    canvas.save();
    canvas.scale(1 / zoom);
    PlaceSigns.paint(canvas, shown, [for (final p in shown) _groundOf(p.at) * zoom],
        scaler: overlay.textScaler,
        keepClear: _taken,
        marks: [for (final m in marks) Rect.fromPoints(m.topLeft * zoom, m.bottomRight * zoom)]);
    canvas.restore();
  }

  /// A dark name sign with the text [name] at [rect], given in screen pixels.
  void _sign(Canvas canvas, TextPainter name, Rect rect, double zoom) {
    _taken.add(Rect.fromCenter(center: rect.center, width: rect.width, height: name.height + 6));
    final box = Rect.fromCenter(center: Offset.zero, width: rect.width, height: name.height + 6);
    canvas.save();
    canvas.translate(rect.center.dx / zoom, rect.center.dy / zoom);
    canvas.scale(1 / zoom);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), Paint()..color = const Color(0xE6101722));
    name.paint(canvas, box.topLeft + const Offset(7, 3));
    canvas.restore();
  }

  /// A line round the ground of each goal, along the outer edges of its tiles: broad, light and dashed, so that it is not
  /// taken for the border of a land.
  void _goalAreas(Canvas canvas) {
    final k = 1 / (camera.zoom <= 0 ? 1.0 : camera.zoom);
    final shadow = Paint()
      ..color = const Color(0xE6000000)
      ..strokeWidth = 9 * k
      ..strokeCap = StrokeCap.round;
    final line = Paint()
      ..color = const Color(0xFFFFF6DC)
      ..strokeWidth = 5 * k
      ..strokeCap = StrokeCap.round;
    for (final paint in [shadow, line]) {
      for (final area in overlay.goalAreas) {
        // One side of the tile at [x], [y], from one of its corners to another.
        void side(int x, int y, int ax, int ay, int bx, int by) {
          if (!_shows(x, y)) return;
          final h = field.standHeight(x, y);
          final from = IsoProjection.toBase((x + ax).toDouble(), (y + ay).toDouble(), h);
          final to = IsoProjection.toBase((x + bx).toDouble(), (y + by).toDouble(), h);
          // One dash in the middle of each side of a tile.
          canvas.drawLine(Offset.lerp(from, to, 0.22)!, Offset.lerp(from, to, 0.78)!, paint);
        }

        for (var x = area.left; x <= area.right; x++) {
          side(x, area.top, 0, 0, 1, 0);
          side(x, area.bottom, 0, 1, 1, 1);
        }
        for (var y = area.top; y <= area.bottom; y++) {
          side(area.left, y, 0, 0, 0, 1);
          side(area.right, y, 1, 0, 1, 1);
        }
      }
    }
  }

  /// A thin line with a dark rim round the tiles within [radius] of [centre], each side of a tile drawn in [pieces].
  void _airRim(Canvas canvas, Position centre, int radius, Color color, List<(double, double)> pieces) {
    final k = 1 / (camera.zoom <= 0 ? 1.0 : camera.zoom);
    final paints = [
      Paint()
        ..color = const Color(0xCC000000)
        ..strokeWidth = 4 * k
        ..strokeCap = StrokeCap.round,
      Paint()
        ..color = color
        ..strokeWidth = 2 * k
        ..strokeCap = StrokeCap.round,
    ];
    for (final paint in paints) {
      for (final (x, y, dx, dy) in AirBaseView.rim(centre, radius)) {
        if (!_shows(x, y)) continue;
        final h = field.standHeight(x, y);
        // The two corners of that side of the tile.
        final (ax, ay, bx, by) = dx == 0 ? (0, dy > 0 ? 1 : 0, 1, dy > 0 ? 1 : 0) : (dx > 0 ? 1 : 0, 0, dx > 0 ? 1 : 0, 1);
        final from = IsoProjection.toBase((x + ax).toDouble(), (y + ay).toDouble(), h);
        final to = IsoProjection.toBase((x + bx).toDouble(), (y + by).toDouble(), h);
        for (final (a, b) in pieces) {
          canvas.drawLine(Offset.lerp(from, to, a)!, Offset.lerp(from, to, b)!, paint);
        }
      }
    }
  }

  /// A light crosshair with a dark rim on the ground of [p].
  void _airAim(Canvas canvas, Position p) {
    final k = 1 / (camera.zoom <= 0 ? 1.0 : camera.zoom);
    final at = _groundOf(p);
    for (final (color, width) in const [(Color(0xCC000000), 4.5), (Color(0xFFFFFFFF), 2.0)]) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width * k;
      canvas.drawCircle(at, 11 * k, paint);
      for (final d in const [Offset(1, 0), Offset(-1, 0), Offset(0, 1), Offset(0, -1)]) {
        canvas.drawLine(at + d * (7 * k), at + d * (17 * k), paint);
      }
    }
  }

  Offset _groundOf(Position p) => IsoProjection.toBase(p.x + 0.5, p.y + 0.5, field.standHeight(p.x, p.y));

  /// The planned way of a travelling unit (dashes on the ground), the end of
  /// each turn on it (numbered) and the flags on the destinations.
  void _route(Canvas canvas) {
    final route = overlay.route;
    if (route.length > 1) {
      final shadow = Paint()
        ..color = const Color(0x73000000)
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round;
      final line = Paint()
        ..color = _routeColor
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      for (var i = 1; i < route.length; i++) {
        final a = route[i - 1], b = route[i];
        if (!_shows(a.x, a.y) && !_shows(b.x, b.y)) continue;
        final ga = _groundOf(a), gb = _groundOf(b);
        final from = Offset.lerp(ga, gb, 0.2)!, to = Offset.lerp(ga, gb, 0.8)!;
        canvas.drawLine(from, to, shadow);
        canvas.drawLine(from, to, line);
      }
    }
    // Markers keep a readable size on the screen; zoomed far out only every
    // n-th turn is numbered (and the last), so the stops can be counted.
    final stops = overlay.routeStops;
    final zoom = camera.zoom <= 0 ? 1.0 : camera.zoom;
    final k = math.max(1.0, 1 / zoom);
    final gap = stops.length > 1 ? (_groundOf(stops[1]) - _groundOf(stops[0])).distance : double.infinity;
    var every = 1;
    for (final n in const [1, 2, 5, 10, 20, 50, 100, 200]) {
      every = n;
      if (gap * n >= 7.5 * k * 2.6) break;
    }
    for (var i = 0; i < stops.length; i++) {
      final p = stops[i];
      final last = i == stops.length - 1;
      if (!last && (i + 1) % every != 0) continue;
      if (!_shows(p.x, p.y)) continue;
      final c = _groundOf(p).translate(last ? 11 * k : 0, last ? -6 * k : 0);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(k);
      canvas.drawCircle(Offset.zero, 7.5, Paint()..color = const Color(0xC0000000));
      canvas.drawCircle(
          Offset.zero,
          7.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..color = _routeColor);
      final text = TextPainter(
        text: TextSpan(
            text: '${i + 1}',
            style: TextStyle(
                color: const Color(0xFFFFFFFF), fontSize: i + 1 >= 100 ? 6.5 : 8.5, fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
      canvas.restore();
    }
    for (final g in overlay.goals.toSet()) {
      if (!_shows(g.x, g.y)) continue;
      final base = _groundOf(g);
      final top = base.translate(0, -22);
      canvas.drawLine(
          base,
          top,
          Paint()
            ..color = const Color(0xFF4E342E)
            ..strokeWidth = 1.6);
      final flag = Path()
        ..moveTo(top.dx, top.dy)
        ..lineTo(top.dx + 11, top.dy + 4)
        ..lineTo(top.dx, top.dy + 8)
        ..close();
      canvas.drawPath(flag, Paint()..color = Ui3dTheme.attack);
    }
  }

  // Objects --------------------------------------------------------------------

  /// [still]: not moving now, so its model may come from the pictures made
  /// before ([ModelPainter.cachedBuilding]).
  void _object(Canvas canvas, SceneObject o, double t, {bool still = false, bool sprites = true}) {
    switch (o.kind) {
      case SceneKind.mine:
        models.seaMine(canvas, o.ground, t + o.position.x * 0.37);
      case SceneKind.building:
        final b = o.building!;
        final selected = o.own && b.id == overlay.selectedBuildingId;
        if (selected) _ring(canvas, o.ground, SceneLayout.buildingHalfWidth * 0.95, t);
        if (still) {
          models.cachedObject(canvas, o, colors.of(b.ownerID, own: o.own), t, sprites: sprites);
        } else {
          models.building(canvas, b, o.ground, colors.of(b.ownerID, own: o.own), t, links: o.links);
        }
      case SceneKind.unit:
        final u = o.unit!;
        final selected = o.own && u.id == overlay.selectedUnitId;
        if (selected) _ring(canvas, o.ground, u.isNaval ? 15 : 10, t);
        if (o.swimming) paintWater(canvas, o.ground, colors.of(u.ownerID, own: o.own), t, front: false);
        if (still) {
          models.cachedObject(canvas, o, colors.of(u.ownerID, own: o.own), t, sprites: sprites);
        } else {
          models.unit(canvas, u, o.ground, o.lift, colors.of(u.ownerID, own: o.own), t);
        }
        if (o.swimming) paintWater(canvas, o.ground, colors.of(u.ownerID, own: o.own), t, front: true);
        if (selected) _arrow(canvas, o.anchor.translate(0, -SceneLayout.unitHeight - 6), t);
    }
  }

  /// The counts of the troops ([SceneObject.stackCount]) and of the aircraft on their bases, drawn after all
  /// models. They keep one size on the screen at every zoom. Where two would
  /// overlap, the less important one moves up: the selected troop's count
  /// stays in place first, then my own, then the others'.
  void _troopBadges(Canvas canvas, List<(SceneObject, bool)> badges, List<Rect> keepClear,
      List<(AirBaseBadge, SceneObject, Offset)> air) {
    if (badges.isEmpty && air.isEmpty) return;
    final zoom = camera.zoom <= 0 ? 1.0 : camera.zoom;
    final k = TroopBadge.screenHeight(zoom) / (SceneLayout.badgeHeight * zoom);
    final selected = overlay.selectedUnitId;
    final all = <({TroopBadge badge, Offset home, Unit unit, int rank, bool dim})>[
      for (final (o, dim) in badges)
        (
          badge: _troopBadgeOf(o),
          home: o.anchor.translate(0, -SceneLayout.unitHeight - 3 - _troopBadgeOf(o).size.height * k / 2),
          unit: o.unit!,
          rank: o.unit!.id == selected ? 0 : (o.own ? 1 : 2),
          dim: dim,
        ),
      for (final (base, o, home) in air)
        (
          badge: TroopBadge(count: base.count, ready: base.ready, own: base.own, air: true, label: base.label),
          home: home,
          unit: base.lead,
          rank: base.own ? 1 : 2,
          dim: !base.own && (unseen?.call(o.position) ?? false),
        ),
    ]..sort((a, b) => a.rank.compareTo(b.rank));
    final wanted = [for (final e in all) (e.home, e.badge.size * k)];
    final at = TroopBadge.place(wanted, keepClear: keepClear, k: k);
    for (var i = 0; i < all.length; i++) {
      _take(Rect.fromCenter(center: at[i], width: wanted[i].$2.width, height: wanted[i].$2.height), zoom);
    }
    // The most important on top.
    for (var i = all.length - 1; i >= 0; i--) {
      final e = all[i];
      TroopBadge.paintStem(canvas, at[i], e.home, k);
      _troopBadge(canvas, e.badge, e.unit, at[i], k, colors.of(e.unit.ownerID, own: e.badge.own), faded: e.dim);
    }
  }

  TroopBadge _troopBadgeOf(SceneObject o) => TroopBadge(count: o.stackCount, ready: o.stackReady, own: o.own);

  /// One count (see [TroopBadge]) with the rank of the front unit.
  void _troopBadge(Canvas canvas, TroopBadge badge, Unit unit, Offset c, double k, Color owner, {bool faded = false}) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(k);
    // The same count looks the same everywhere: drawn once, then played back.
    models.cachedStill(canvas, ('troop badge', badge.count, badge.ready, badge.own, badge.air, badge.label, owner.toARGB32(), faded),
        (canvas) => badge.paint(canvas, owner, faded: faded));
    if (!badge.air) badge.paintRank(canvas, unit);
    canvas.restore();
  }

  /// The buildings the architects have planned: the same see-through look as
  /// [_ghost], paler, with a gold outline (they are plans, not yet built).
  void _planned(Canvas canvas, double t) {
    for (final g in plannedGhosts.value) {
      if (!_shows(g.at.x, g.at.y)) continue;
      final path = _outline(g.at, inset: 0.1);
      canvas.drawPath(path, Paint()..color = Ui3dTheme.selection.withValues(alpha: 0.2));
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..color = Ui3dTheme.selection.withValues(alpha: 0.95));
      final ground = IsoProjection.toBase(g.at.x + 0.5, g.at.y + 0.5, field.standHeight(g.at.x, g.at.y));
      final probe = Building.create(g.type, g.at, ownerID: '');
      final box = Rect.fromLTRB(ground.dx - 60, ground.dy - 100, ground.dx + 60, ground.dy + 24);
      canvas.saveLayer(box, Paint()..color = const Color.fromRGBO(255, 255, 255, plannedOpacity));
      models.building(canvas, probe, ground, Ui3dTheme.ownColor, t);
      canvas.restore();
    }
  }

  void _preview(Canvas canvas, double t, List<(Building, double)> ghosts) {
    // Back to front, so a nearer roof covers the one behind it.
    final sorted = [...ghosts]..sort((a, b) => (a.$1.position.x + a.$1.position.y).compareTo(b.$1.position.x + b.$1.position.y));
    for (final (building, opacity) in sorted) {
      final at = building.position;
      final ground = IsoProjection.toBase(at.x + 0.5, at.y + 0.5, field.standHeight(at.x, at.y));
      final box = Rect.fromLTRB(ground.dx - 60, ground.dy - 100, ground.dx + 60, ground.dy + 24);
      canvas.saveLayer(box, Paint()..color = Color.fromRGBO(255, 255, 255, opacity));
      models.building(canvas, building, ground, Ui3dTheme.ownColor, t);
      canvas.restore();
    }
  }

  void _ghost(Canvas canvas, double t) {
    final g = ghost?.value;
    if (g == null || !_shows(g.at.x, g.at.y)) return;
    final color = g.ok ? Ui3dTheme.moveTarget : Ui3dTheme.attack;
    final path = _outline(g.at, inset: 0.04);
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.22));
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = color.withValues(alpha: 0.9));
    // What a tower or a fortress would claim: a dashed ring round the tiles of its diamond (the borders show the rest once it stands).
    final (tier, reach) = TerritorySource.claimFor(g.type);
    final claim = g.claim;
    if (g.ok && claim != null) {
      _claimPreview(canvas, g, claim);
    } else if (g.ok && tier == SourceTier.fortification) {
      final ring = _dashed(
          _rim({
            for (var dx = -reach; dx <= reach; dx++)
              for (var dy = -(reach - dx.abs()); dy <= reach - dx.abs(); dy++) Position(x: g.at.x + dx, y: g.at.y + dy),
          }),
          6,
          5);
      canvas.drawPath(
          ring,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round
            ..color = color.withValues(alpha: 0.85));
    }
    final ground = IsoProjection.toBase(g.at.x + 0.5, g.at.y + 0.5, field.standHeight(g.at.x, g.at.y));
    final probe = Building.create(g.type, g.at, ownerID: '');
    final box = Rect.fromLTRB(ground.dx - 60, ground.dy - 100, ground.dx + 60, ground.dy + 24);
    canvas.saveLayer(box, Paint()..color = Color.fromRGBO(255, 255, 255, g.ok ? 0.65 : 0.45));
    models.building(canvas, probe, ground, g.ok ? Ui3dTheme.ownColor : Ui3dTheme.attack, t);
    canvas.restore();
  }

  static final Map<String, TextPainter> _signTexts = {};

  /// The texts of the signs and of the preview chip, laid out once (the words repeat from frame to frame); the few that there are
  /// are dropped together when they have grown (a chip counts tiles).
  static TextPainter _signPainter(String key, TextSpan Function() span) {
    final kept = _signTexts[key];
    if (kept != null) return kept;
    if (_signTexts.length >= 256) {
      for (final p in _signTexts.values) {
        p.dispose();
      }
      _signTexts.clear();
    }
    return _signTexts[key] = TextPainter(textDirection: TextDirection.ltr, text: span())..layout();
  }

  static TextPainter _signText(String text, double size, FontWeight weight, Color color) =>
      _signPainter('$text|$size|${weight.value}|${color.toARGB32()}',
          () => TextSpan(text: text, style: TextStyle(fontFamily: 'Roboto', fontSize: size, fontWeight: weight, color: color, height: 1.1)));

  static TextPainter _signIcon(IconData icon, double size) => _signPainter(
      'icon|${icon.codePoint}|$size',
      () => TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: size, color: const Color(0xFFFFFFFF)),
          ));

  /// How much of the sign of a piece of land of [tiles] tiles shows at [zoom] when the map is far out: nothing where the piece is
  /// only a speck beside the sign, all of it where it is a fifth of its size or more, smoothly between (which signs have room among each
  /// other is decided where they are drawn, the larger pieces first). The player's own land counts as three times as large. Close up
  /// every sign shows.
  static double signVisibility(double zoom, int tiles, {required bool own}) {
    if (zoom >= IsoCamera.detailStart) return 1;
    // The room of the piece on the screen (a tile is a diamond of 64 x 32 base pixels) against that of a sign.
    final area = tiles * (own ? 3 : 1) * 1024 * zoom * zoom;
    const sign = 150.0 * 36;
    final t = ((area - 0.05 * sign) / (0.15 * sign)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  /// What lies behind the words of a sign: see-through, so that the map shows.
  static const Color signBack = Color(0x8C101722);

  /// A great battle: a gold ring round the place a tapped goal points at, and a ring and a crown for the enemy general.
  void _battleMarks(Canvas canvas, EventMarks marks) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    for (final (p, width) in [(marks.general, 2.2), (marks.spot, 4.5)]) {
      if (p == null || !_shows(p.x, p.y)) continue;
      final ring = _outline(p, inset: -0.04);
      canvas.drawPath(ring, line..color = const Color(0xB3000000)..strokeWidth = width + 3);
      canvas.drawPath(ring, line..color = Ui3dTheme.selection..strokeWidth = width);
    }
    final at = marks.general;
    if (at == null || !_shows(at.x, at.y)) return;
    // The badge keeps its size on the screen, as the name signs do.
    final inv = signScale(camera.zoom) / camera.zoom;
    final ground = IsoProjection.toBase(at.x + 0.5, at.y + 0.5, field.standHeight(at.x, at.y));
    canvas.save();
    // Beside his head: within what the map brings into view for a tile.
    canvas.translate(ground.dx + 20 * inv, ground.dy - 34 * inv);
    canvas.scale(inv);
    GeneralBadge.paint(canvas);
    canvas.restore();
  }

  /// The size of the signs: as ever close up, down to three quarters far out, so that they do not cover the land they name.
  static double signScale(double zoom) => (zoom / 0.06).clamp(0.75, 1.0);

  /// The name signs of the pieces of land (design A): the owner's colour, the name and what the diplomacy says, with the sign
  /// of the status on the right. They keep their size on the screen (a little smaller far out, see [signScale]) and are see-through,
  /// so that the map under them can be read. Far out they are small: the colour, the name and only a status that is worth a sign.
  void _landSigns(Canvas canvas) {
    final shows = camera.tilesMayShow();
    final inv = signScale(camera.zoom) / camera.zoom;
    final far = camera.zoom < IsoCamera.detailStart;
    // Far out the signs of the large and own pieces come first and keep their room.
    final signs = far
        ? ([...overlay.landSigns]..sort((a, b) => (a.status == null) != (b.status == null)
            ? (a.status == null ? -1 : 1)
            : b.tiles.compareTo(a.tiles)))
        : overlay.landSigns;
    final taken = <Rect>[];
    for (final g in signs) {
      if (!shows(g.at.x, g.at.y)) continue;
      final visible = signVisibility(camera.zoom, g.tiles, own: g.status == null);
      if (visible <= 0.02) continue;
      final look = StatusLook.of(g.status, passage: g.passage);
      final ring = look.color;
      final icon = look.icon;
      final word = look.word;
      final status = g.status;
      final name = _signText(g.name, far ? 11.5 : 12.5, FontWeight.w700, const Color(0xFFFFFFFF));
      final sub = far
          ? null
          : _signText(
              status == null
                  ? word
                  : (g.open ? tr('scenePainter:statusOpen', args: {'status': word}) : tr('scenePainter:statusClosed', args: {'status': word})),
              10.5,
              FontWeight.w400,
              const Color(0xFFD3D9E2));
      // (far out "at peace" and "your land" are not said: most are, and the dot shows the own land by its blue)
      final marked = !far || g.passage || (status != null && status != DiplomaticStatus.peace);
      final text = sub == null || name.width > sub.width ? name.width : sub.width;
      final padX = far ? 6.0 : 9.0, dot = far ? 9.0 : 11.0, disc = far ? 14.0 : 20.0, gap = far ? 5.0 : 7.0;
      final w = padX + dot + gap + text + (marked ? gap + disc : 0) + padX, h = far ? 21.0 : 36.0;
      final ground = IsoProjection.toBase(g.at.x + 0.5, g.at.y + 0.5, field.standHeight(g.at.x, g.at.y));
      if (far) {
        final room = Rect.fromLTWH(ground.dx - w / 2 * inv, ground.dy - (22 + h) * inv, w * inv, h * inv);
        if (taken.any(room.overlaps)) continue;
        taken.add(room);
      }
      _take(Rect.fromLTWH(ground.dx - w / 2 * inv, ground.dy - (22 + h) * inv, w * inv, h * inv), camera.zoom);
      canvas.save();
      canvas.translate(ground.dx, ground.dy - 22 * inv);
      canvas.scale(inv);
      final box = RRect.fromRectAndRadius(Rect.fromLTWH(-w / 2, -h, w, h), Radius.circular(far ? 8 : 11));
      if (visible < 1) canvas.saveLayer(box.outerRect.inflate(4), Paint()..color = Color.fromRGBO(0, 0, 0, visible));
      canvas.drawRRect(box, Paint()..color = signBack);
      canvas.drawRRect(
          box,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = far ? 1 : 1.5
            ..color = ring.withValues(alpha: 0.75));
      final x0 = -w / 2 + padX;
      final cy = -h / 2;
      final owner = colors.of(g.owner, own: status == null);
      canvas.drawCircle(Offset(x0 + dot / 2, cy), dot / 2, Paint()..color = owner);
      canvas.drawCircle(
          Offset(x0 + dot / 2, cy),
          dot / 2,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = const Color(0xFFFFFFFF));
      final tx = x0 + dot + gap;
      name.paint(canvas, Offset(tx, sub == null ? cy - name.height / 2 : cy - name.height + 1));
      sub?.paint(canvas, Offset(tx, cy + 1));
      if (marked) {
        final dc = Offset(w / 2 - padX - disc / 2, cy);
        canvas.drawCircle(dc, disc / 2, Paint()..color = ring);
        final ic = _signIcon(icon, far ? 9 : 13);
        ic.paint(canvas, dc - Offset(ic.width / 2, ic.height / 2));
      }
      if (visible < 1) canvas.restore();
      canvas.restore();
    }
  }

  /// What a tower or a fortress would do to the land (design A): the free tiles it takes in gold, the tiles another player holds
  /// hatched in red (they stay with them), a dashed rim round everything the player would hold there, and the count in a chip.
  void _claimPreview(Canvas canvas, PlacementGhost g, ClaimPreview c) {
    const gold = Color(0xFFFFE08A);
    final fill = Paint()..style = PaintingStyle.fill;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final fresh = Path();
    for (final p in c.fresh) {
      if (_shows(p.x, p.y)) fresh.addPath(_outline(p, inset: 0.02), Offset.zero);
    }
    fill.color = gold.withValues(alpha: 0.4);
    canvas.drawPath(fresh, fill);
    for (final (p, _) in c.kept) {
      if (!_shows(p.x, p.y)) continue;
      final path = _outline(p, inset: 0.02);
      fill.color = Ui3dTheme.attack.withValues(alpha: 0.2);
      canvas.drawPath(path, fill);
      final b = path.getBounds();
      canvas.save();
      canvas.clipPath(path);
      line
        ..color = Ui3dTheme.attack.withValues(alpha: 0.85)
        ..strokeWidth = 2.2;
      for (var x = b.left - b.height; x < b.right; x += 7) {
        canvas.drawLine(Offset(x, b.bottom), Offset(x + b.height, b.top), line);
      }
      canvas.restore();
    }
    final all = {...c.fresh, ...c.mine};
    if (all.isNotEmpty) {
      line
        ..color = const Color(0x99000000)
        ..strokeWidth = 4.4;
      final ring = _dashed(_rim(all), 7, 5);
      canvas.drawPath(ring, line);
      line
        ..color = gold
        ..strokeWidth = 2.6;
      canvas.drawPath(ring, line);
    }
    final ground = IsoProjection.toBase(g.at.x + 0.5, g.at.y + 0.5, field.standHeight(g.at.x, g.at.y));
    final label = _signText(c.gain, 12.5, FontWeight.w800, gold);
    final rest = c.keptNote.isEmpty ? null : _signText(c.keptNote, 11.5, FontWeight.w400, const Color(0xFFEFE8DA));
    final w = label.width + (rest?.width ?? 0) + 22, h = 26.0;
    final inv = 1 / camera.zoom;
    canvas.save();
    canvas.translate(ground.dx, ground.dy - 84 * inv);
    canvas.scale(inv);
    final box = RRect.fromRectAndRadius(Rect.fromLTWH(-w / 2, -h / 2, w, h), const Radius.circular(13));
    canvas.drawRRect(box, Paint()..color = const Color(0xF2131A24));
    canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = gold);
    label.paint(canvas, Offset(-w / 2 + 11, -label.height / 2));
    rest?.paint(canvas, Offset(-w / 2 + 11 + label.width, -rest.height / 2 + 0.5));
    canvas.restore();
  }

  /// A wall plan on the map: see-through walls where walls go, numbered in
  /// the order the architect builds them, the next one bright; water and
  /// mountains that close the line, gates left open and tiles where nothing
  /// can go, each marked.
  void _wallPlan(Canvas canvas, double t) {
    final v = wallPlan?.value;
    if (v == null || v.isEmpty) return;
    _planBuildings(canvas, t, v);
    final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 2 / 1.2);
    final fill = Paint();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    final walls = <(Position, Offset)>[];
    for (final tile in v.tiles) {
      final p = tile.at;
      if (!_shows(p.x, p.y)) continue;
      final next = p == v.next;
      final color = switch (tile.spot) {
        // Still to build: a pale ghost, so it reads neither as a standing
        // wall nor as the gold of the selection; only the next one is gold.
        PlanSpot.wall => next ? Ui3dTheme.selection : _planGhost,
        PlanSpot.built => null,
        PlanSpot.barrier => _planBlue,
        PlanSpot.gate => _planGold,
        PlanSpot.blocked => _planRed,
      };
      if (color == null) continue;
      final path = _outline(p, inset: 0.07);
      if (tile.spot != PlanSpot.gate) {
        fill.color = color.withValues(alpha: next ? 0.2 + 0.14 * pulse : 0.14);
        canvas.drawPath(path, fill);
      }
      line
        ..color = const Color(0x66000000)
        ..strokeWidth = 3.6;
      canvas.drawPath(path, line);
      line
        ..color = color.withValues(alpha: tile.spot == PlanSpot.wall && !next && !v.draft ? 0.7 : 0.95)
        ..strokeWidth = next ? 2.6 : 1.8;
      canvas.drawPath(path, line);
      if (tile.spot == PlanSpot.wall) {
        walls.add((p, IsoProjection.toBase(p.x + 0.5, p.y + 0.5, field.standHeight(p.x, p.y))));
      }
    }
    if (walls.isNotEmpty) {
      // One see-through layer for all the planned walls.
      var box = Rect.fromCenter(center: walls.first.$2, width: 1, height: 1);
      for (final (_, g) in walls) {
        box = box.expandToInclude(Rect.fromLTRB(g.dx - 40, g.dy - 60, g.dx + 40, g.dy + 20));
      }
      // Cooled down and faint: plans, not buildings.
      canvas.saveLayer(
          box,
          Paint()
            ..color = Color.fromRGBO(255, 255, 255, v.draft ? 0.5 : 0.38)
            ..colorFilter = const ColorFilter.mode(Color(0xFFB4CCEE), BlendMode.modulate));
      for (final (p, g) in walls) {
        if (p != v.next) models.building(canvas, _planWall(p), g, Ui3dTheme.ownColor, t);
      }
      canvas.restore();
      final next = v.next;
      final at = walls.where((w) => w.$1 == next).firstOrNull;
      if (next != null && at != null) {
        // The next wall keeps its colours, a little stronger.
        canvas.saveLayer(box, Paint()..color = const Color.fromRGBO(255, 255, 255, 0.7));
        models.building(canvas, _planWall(next), at.$2, Ui3dTheme.selection, t);
        canvas.restore();
      }
    }
    for (final tile in v.tiles) {
      final p = tile.at;
      if (!_shows(p.x, p.y)) continue;
      final (text, bg, fg) = switch (tile.spot) {
        PlanSpot.wall => (
            v.labels != null ? v.labels![p] ?? '' : '${v.order[p] ?? ''}',
            p == v.next ? Ui3dTheme.selection : _planGhost,
            const Color(0xFF1A2230)
          ),
        PlanSpot.built => ('', _planGold, _planGold),
        PlanSpot.barrier => (
            field.tileAt(p.x, p.y).type == TileType.water ? '~' : '^',
            const Color(0xFF0F2A3A),
            _planBlue
          ),
        PlanSpot.gate => (tr('scenePainter:gate'), const Color(0xFF131A24), _planGold),
        PlanSpot.blocked => ('\u00d7', const Color(0xFF2A1512), _planRed),
      };
      if (text.isEmpty) continue;
      // A running wall plan: only the next number. A blueprint numbers all its steps.
      if (tile.spot == PlanSpot.wall && v.labels == null && !v.draft && p != v.next) continue;
      final ground = IsoProjection.toBase(p.x + 0.5, p.y + 0.5, field.standHeight(p.x, p.y));
      final lift = tile.spot == PlanSpot.wall ? 34.0 + (p == v.next ? 2 * pulse : 0) : 10.0;
      _planBadge(canvas, ground.translate(0, -lift), text, bg, fg, outlined: tile.spot != PlanSpot.wall);
    }
  }

  /// The buildings of a blueprint (see-through, numbered), those of the city
  /// plan (dashed) and the numbers of the architects.
  void _planBuildings(Canvas canvas, double t, WallPlanView v) {
    void building(BuildingType type, Position p, double opacity) {
      final ground = IsoProjection.toBase(p.x + 0.5, p.y + 0.5, field.standHeight(p.x, p.y));
      final box = Rect.fromLTRB(ground.dx - 60, ground.dy - 100, ground.dx + 60, ground.dy + 24);
      canvas.saveLayer(box, Paint()..color = Color.fromRGBO(255, 255, 255, opacity));
      models.building(canvas, Building.create(type, p, ownerID: ''), ground, Ui3dTheme.ownColor, t);
      canvas.restore();
    }

    for (final (type, p) in v.cityJobs) {
      if (!_shows(p.x, p.y)) continue;
      final path = _outline(p, inset: 0.1);
      final dash = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = _planGhost.withValues(alpha: 0.9);
      for (final m in path.computeMetrics()) {
        for (var s = 0.0; s < m.length; s += 10) {
          canvas.drawPath(m.extractPath(s, s + 5), dash);
        }
      }
      building(type, p, 0.28);
    }
    for (final (type, p) in v.buildings) {
      if (!_shows(p.x, p.y)) continue;
      final path = _outline(p, inset: 0.1);
      canvas.drawPath(path, Paint()..color = _planGold.withValues(alpha: 0.2));
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..color = p == v.next ? Ui3dTheme.selection : _planGold);
      building(type, p, plannedOpacity);
      final label = v.labels?[p];
      if (label != null) {
        final ground = IsoProjection.toBase(p.x + 0.5, p.y + 0.5, field.standHeight(p.x, p.y));
        _planBadge(canvas, ground.translate(0, -30), label, const Color(0xF2131A24), _planGold, outlined: true);
      }
    }
    // Whose a tile of another blueprint is, walls and dams too (the building is drawn like a job of the city plan).
    for (final e in v.others.entries) {
      final p = e.key;
      if (!_shows(p.x, p.y)) continue;
      final ground = IsoProjection.toBase(p.x + 0.5, p.y + 0.5, field.standHeight(p.x, p.y));
      _planBadge(canvas, ground.translate(0, -34), e.value, const Color(0xF2131A24), _planGold, outlined: true);
    }
    for (final e in v.tags.entries) {
      final p = e.key;
      if (!_shows(p.x, p.y)) continue;
      final ground = IsoProjection.toBase(p.x + 0.5, p.y + 0.5, field.standHeight(p.x, p.y));
      _planBadge(canvas, ground.translate(0, 12), e.value, const Color(0xF2131A24), _planGold, outlined: true);
    }
  }

  static const Color _planGold = Color(0xFFE3C27E);
  static const Color _planGhost = Color(0xFFE6EEFA);
  static const Color _planBlue = Color(0xFF9AD3F0);
  static const Color _planRed = Color(0xFFFF8A7A);

  static final Map<Position, Building> _planWalls = {};

  /// A wall at [p] to draw a planned one with (kept, as the models cache by
  /// building).
  static Building _planWall(Position p) {
    if (_planWalls.length > 400) _planWalls.clear();
    return _planWalls.putIfAbsent(p, () => Building.create(BuildingType.wall, p, ownerID: ''));
  }

  static final Map<String, TextPainter> _badgeText = {};

  void _planBadge(Canvas canvas, Offset c, String text, Color bg, Color fg, {required bool outlined}) {
    final key = '$text|${fg.toARGB32()}';
    if (_badgeText.length > 200) _badgeText.clear();
    final tp = _badgeText.putIfAbsent(
        key,
        () => TextPainter(
              text: TextSpan(
                  text: text, style: TextStyle(fontFamily: 'Roboto', color: fg, fontSize: 10.5, fontWeight: FontWeight.w800, height: 1)),
              textDirection: TextDirection.ltr,
            )..layout());
    final w = math.max(17.0, tp.width + 9);
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: w, height: 17), const Radius.circular(8.5));
    canvas.drawRRect(r.shift(const Offset(0, 1)), Paint()..color = const Color(0x66000000));
    canvas.drawRRect(r, Paint()..color = bg);
    if (outlined) {
      canvas.drawRRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..color = fg);
    }
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  void _ring(Canvas canvas, Offset ground, double r, double t) {
    final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 2 / 1.2);
    final rect = Rect.fromCenter(center: ground, width: r * 2.4, height: r * 1.2);
    canvas.drawOval(rect, Paint()..color = Ui3dTheme.selection.withValues(alpha: 0.18 + 0.12 * pulse));
    final line = Paint()..style = PaintingStyle.stroke;
    // A dark rim below the gold line keeps it readable on light ground.
    canvas.drawOval(
        rect,
        line
          ..strokeWidth = 3.4
          ..color = const Color(0x55000000));
    canvas.drawOval(
        rect,
        line
          ..strokeWidth = 2.1
          ..color = Ui3dTheme.selection);
  }

  void _arrow(Canvas canvas, Offset tip, double t) {
    // (a hop in 0.9 s: the clock shows it ten times a second)
    final p = tip.translate(0, -2.5 * math.sin(t * math.pi * 2 / 1.8).abs());
    final path = Path()
      ..moveTo(p.dx, p.dy)
      ..lineTo(p.dx - 4.5, p.dy - 6)
      ..lineTo(p.dx + 4.5, p.dy - 6)
      ..close();
    canvas.drawPath(path, Paint()..color = Ui3dTheme.selection);
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = const Color(0x8A000000));
  }

  /// One marker per target tile, floating above the tallest model there:
  /// a white disc with a red cross-hair and a pointer down to the tile.
  /// White on dark outline stands out from red units and from the ground.
  void _targetMarkers(Canvas canvas, SceneMotion? m, double now, double t) {
    final tops = targetTops(scene, overlay.targets, place: m == null ? null : (o) => m.place(o, now, field));
    for (final top in tops.values) {
      _targetMarker(canvas, top, t);
    }
  }

  /// Where the target marker of each target tile stands (base pixels): above
  /// the tallest opponent's model there. [place] moves a model to where it is
  /// drawn right now (while it walks).
  static Map<Position, Offset> targetTops(List<SceneObject> scene, Set<Position> targets,
      {SceneObject Function(SceneObject o)? place}) {
    final tops = <Position, Offset>{};
    for (final placed in scene) {
      if (placed.own || placed.kind == SceneKind.mine || !targets.contains(placed.position)) continue;
      final o = place == null ? placed : place(placed);
      final top = Offset(o.anchor.dx, o.hitBox.top); // the hit box already rides the lift
      final had = tops[o.position];
      tops[o.position] = had == null ? top : Offset((had.dx + top.dx) / 2, math.min(had.dy, top.dy));
    }
    return tops;
  }

  /// The centre of the marker above [top] (without its gentle bob).
  static Offset targetMarkerCenter(Offset top) => top.translate(0, -15);

  /// The target tile whose marker a tap at [base] hits, if any. The marker
  /// floats above the model, often over a tile the unit could walk to; a tap
  /// on it means the target, not that tile. The area to hit is at least
  /// [minScreen] screen pixels wide at [zoom] (a finger).
  static Position? targetMarkerAt(List<SceneObject> scene, Set<Position> targets, Offset base, double zoom,
      {double minScreen = 44}) {
    if (targets.isEmpty) return null;
    final radius = math.max(11.0, minScreen / 2 / zoom);
    Position? best;
    var bestD = double.infinity;
    for (final e in targetTops(scene, targets).entries) {
      final d = (targetMarkerCenter(e.value) - base).distance;
      if (d <= radius && d < bestD) {
        best = e.key;
        bestD = d;
      }
    }
    return best;
  }

  void _targetMarker(Canvas canvas, Offset top, double t) {
    final bob = 1.6 * math.sin(t * math.pi * 2 / 1.2);
    final c = targetMarkerCenter(top).translate(0, bob);
    const r = 8.5;
    final tip = c.translate(0, r + 6);
    final pointer = Path()
      ..moveTo(c.dx - 4.5, c.dy + r - 1.5)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(c.dx + 4.5, c.dy + r - 1.5)
      ..close();
    canvas.drawCircle(c.translate(0, 1.2), r + 1.8, Paint()..color = const Color(0x66000000));
    canvas.drawPath(pointer, Paint()..color = Ui3dTheme.attack);
    canvas.drawCircle(c, r + 1.4, Paint()..color = Ui3dTheme.attack);
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFFFFF));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = Ui3dTheme.attack;
    canvas.drawCircle(c, r * 0.5, line);
    for (final d in [const Offset(1, 0), const Offset(-1, 0), const Offset(0, 1), const Offset(0, -1)]) {
      canvas.drawLine(c + d * (r * 0.25), c + d * (r * 0.8), line);
    }
  }

  @override
  bool shouldRepaint(covariant ScenePainter old) => true;
}
