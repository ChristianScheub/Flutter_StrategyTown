import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable, defaultTargetPlatform, listEquals, setEquals;
import 'package:flutter/gestures.dart';
// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart' show SemanticsBinding;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:game_core/game_core.dart';

import 'free_view.dart';
import 'reveal_queue.dart';
import 'waiting_mark.dart';
import '../render/place_signs.dart';
import '../hud/waiting_units.dart';
import '../hud/arrival_news.dart';
import '../../widgets/map_controller.dart';
import '../../widgets/map_description.dart';
import '../../services/auto_harvest/auto_travel_service.dart' show TravelRoute;
import '../../widgets/explore_marks.dart';
import '../../widgets/founding_view.dart';
import '../../widgets/explored_area.dart';
import '../camera/iso_camera.dart';
import '../hud/hud_style.dart';
import '../hud/model_icon.dart';
import '../hud/faction_view.dart';
import '../hud/territory_layer.dart' show BordersPopover, TerritoryLayerButton;
import '../hud/world_overview.dart' show WorldOverviewButton;
import '../input/picking.dart';
import '../input/tap_resolver.dart';
import '../render/ambient_clock.dart';
import '../render/air_bases_view.dart';
import '../render/building_eras.dart';
import '../render/gather_marks.dart';
import '../render/by_identity.dart';
import '../render/land_signs.dart';
import '../render/live_layer.dart';
import '../render/territory_view.dart';
import '../render/refresh_probe.dart';
import '../render/motion.dart';
import '../render/resource_look.dart';
import '../render/profile.dart';
import '../render/models.dart';
import '../render/scene.dart';
import '../render/scene_detail.dart';
import '../render/city_zones.dart';
import '../render/defense_view.dart';
import '../render/event_marks.dart';
import '../render/terrain_coarse.dart';
import '../render/world_picture.dart';
import 'frozen_map.dart';
import 'map_still.dart';
import '../render/scene_painter.dart';
import '../render/terrain_chunk.dart' show SeenLookup;
import '../render/terrain_field.dart';
import '../plan/wall_plan_draft.dart' show WallPlanView;
import '../render/terrain_layer_painter.dart';
import '../render/terrain_renderer.dart';
import '../render/water_fx.dart';
import 'mini_map_3d.dart';
import '../../l10n/app_texts.dart';
import '../../l10n/engine_texts.dart';

/// The map drawn as a tilted 3D landscape.
///
/// It only reads what it is given and reports taps through the callbacks; it
/// never changes the game. If drawing fails the device cannot show the map: it
/// says so instead.
class GameMap3D extends StatefulWidget {
  final TileMap map;
  final List<Unit> units;
  final List<Building> buildings;
  final Position cameraPosition;
  final String? selectedUnitId;
  final String? selectedBuildingId;
  final Position? selectedTilePosition;
  final List<Position> validMovePositions;

  /// The marks of a group being gathered (see [MapDescription.gather]).
  final Map<Position, bool> gather;
  final List<Position> mines;
  final Function(Position) onTileTap;
  final Function(String) onUnitTap;
  final Function(String) onBuildingTap;

  /// Selects all my units of one kind on a tile as a troop. Without it a
  /// tile with several of my units asks for one of them.
  final void Function(Position at, UnitType type)? onTroopTap;

  /// "Send to…" waits for its destination (see [TapResolver.picksTile]).
  final bool picksTile;
  final bool Function(Position at)? boards;

  /// Whether a tap on the own things there adds them to a group (see [TapResolver.gathers]).
  final bool Function(Position at)? gathers;
  final void Function(Position at)? onTapAt;

  /// My and others' units on board a ship: the ship stands for them on the
  /// map, and they are no troop (each is chosen on its own to go ashore).
  final Set<String> concealed;
  final Set<String> passengers;
  final List<AirBaseBadge> airBases;
  final GameMapController? controller;
  final List<Unit>? enemyUnits;
  final List<Building>? enemyBuildings;
  final ExploredArea? explored;

  /// With fog of war: whether the player sees a tile now; others' things
  /// elsewhere are remembered and drawn faded. Null: what is not explored fades.
  final bool Function(Position p)? inSight;

  /// Destinations of own travelling units (a flag on each).
  final List<Position> travelDestinations;

  /// See [MapDescription.flight].
  final (Position, int)? flight;

  /// See [MapDescription.patrolAreas].
  final List<(Position, bool, int)> patrolAreas;

  /// See [MapDescription.airAim].
  final Position? airAim;

  /// Planned ways of own travelling units (a line with the turn stops).
  final List<TravelRoute> travelRoutes;

  /// Where own exploring units are heading (a flag and a dashed line each).
  final List<ExploreMark> exploreMarks;

  /// The sites of the autopilot's settlers.
  final List<SettlerSite> settlerSites;
  final List<RallyFlag> rallyFlags;
  final List<Coming> arrivals;

  /// The ground the current goals of a mission are about, outlined on the map.
  final List<Area> goalAreas;

  /// What the units of a kind are called where they stand together, for the chooser of a tile (null: by their kind).
  final String Function(UnitType type, List<Unit> units)? unitName;

  /// The player's own units a mission names, with the sign each group of them carries.
  final List<WaitingUnit> named;

  /// The names on the map: the cities and the places a mission names.
  final List<PlaceSign> signs;
  final List<WaitingUnit> waiting;

  /// Before [onTileTap]: the waiting unit the tap was near (null: none).
  final void Function(Position?)? onNearWaiting;
  final List<Position> rallyPath;

  /// While a settler is selected in a game with a city gap: the zones round
  /// the cities and the free sites (null: none).
  final FoundingView? founding;

  /// Opens the world overview (a button under the mini map; null: none).
  final VoidCallback? onOverview;

  /// Whether the borders are shown, and the switch for it (null: none).
  final bool territoryOn;
  final VoidCallback? onTerritory;

  /// Whether the whole land is tinted and whether the pieces of land carry name signs, with their switches.
  final bool landTint, landNames;
  final VoidCallback? onLandTint, onLandNames;

  /// The name signs of the pieces of land (empty: none).
  final List<LandSign> landSigns;

  /// The borders of the land the player knows (null: none, or the layer is off).
  final TerritoryView? territory;

  /// The end of a game: the own borders shine in gold and the map shows none of its controls.
  final bool ending;

  /// Keeps the map's own controls (mini map, zoom buttons, position) this far
  /// from the edges, for panels laid over the map.
  final EdgeInsets controlsInsets;

  /// Shows the tile in the middle of the view (bottom left).
  final bool showPosition;

  /// A building shown see-through before it is built (set by the action
  /// panel while a build button is pressed or hovered).
  final ValueListenable<PlacementGhost?>? ghost;

  /// A preview picture's see-through buildings (see [ScenePainter.previewGhosts]).
  final List<(Building, double)>? previewGhosts;

  /// Tiles the selected unit can attack, worked out by the screen with the
  /// game's own rule. Without it the map guesses from the unit's range.
  final Set<Position>? attackTargets;

  /// The target the fight verdict is about: it gets a ring (null: none).
  final Position? focusTarget;

  /// A wall plan to show (being laid out, or the selected architect's).
  final ValueListenable<WallPlanView?>? wallPlan;

  /// While a wall plan is laid out: taps go to it instead of selecting, and
  /// one finger draws on the map (two fingers still move and zoom it).
  final MapTileInput? planInput;

  /// Tiles to bring into view above a bottom sheet (the wall plan being laid
  /// out): each new value moves the map there, and zooms out if it is wider.
  final ValueListenable<TileRect?>? frame;

  /// The city tiles to show (null: none).
  final CityZoneView? cityZones;

  /// Tower reach and enemy fire on the move tiles (null: none).
  final DefenseView? defense;

  /// Ruins, the sword's reach and a plague (random events; null: none).
  final EventMarks? eventMarks;

  /// Where panels over the map cover it (global pixels). When a unit is
  /// selected and some of the tiles it can go to or attack lie under them,
  /// the map moves just far enough to show them.
  final ValueListenable<List<Rect>>? covered;

  /// Tells where everything of the screen lies over the map (top bar, chips, banners, hints, panels).
  final BlockedAreas? blocked;

  /// True while a tile is being chosen: a changed panel does not move the map then.
  final ValueListenable<bool>? holdView;

  /// The factions of the scenario (the colours of their land on the mini map); null: none.
  final FactionView? factions;

  /// The eras the buildings are drawn in (each owner's).
  final BuildingEras eras;

  const GameMap3D({
    super.key,
    this.controller,
    required this.map,
    required this.units,
    required this.buildings,
    required this.cameraPosition,
    this.selectedUnitId,
    this.selectedBuildingId,
    this.selectedTilePosition,
    this.gather = const {},
    this.validMovePositions = const [],
    this.mines = const [],
    required this.onTileTap,
    required this.onUnitTap,
    required this.onBuildingTap,
    this.onTroopTap,
    this.picksTile = false,
    this.boards,
    this.gathers,
    this.onTapAt,
    this.concealed = const {},
    this.passengers = const {},
    this.airBases = const [],
    this.enemyUnits,
    this.enemyBuildings,
    this.explored,
    this.inSight,
    this.travelDestinations = const [],
    this.flight,
    this.patrolAreas = const [],
    this.airAim,
    this.travelRoutes = const [],
    this.exploreMarks = const [],
    this.settlerSites = const [],
    this.rallyFlags = const [],
    this.arrivals = const [],
    this.goalAreas = const [],
    this.named = const [],
    this.signs = const [],
    this.unitName,
    this.waiting = const [],
    this.onNearWaiting,
    this.rallyPath = const [],
    this.founding,
    this.onOverview,
    this.territoryOn = true,
    this.onTerritory,
    this.landTint = false,
    this.landNames = false,
    this.landSigns = const [],
    this.onLandTint,
    this.onLandNames,
    this.territory,
    this.ending = false,
    this.controlsInsets = EdgeInsets.zero,
    this.showPosition = true,
    this.ghost,
    this.previewGhosts,
    this.attackTargets,
    this.focusTarget,
    this.wallPlan,
    this.planInput,
    this.frame,
    this.covered,
    this.blocked,
    this.holdView,
    this.cityZones,
    this.defense,
    this.eventMarks,
    this.factions,
    this.eras = BuildingEras.none,
  });

  /// The 3D map with everything [map] was given.
  factory GameMap3D.fromDescription(MapDescription map,
          {Key? key,
          EdgeInsets controlsInsets = EdgeInsets.zero,
          bool showPosition = true,
          ValueListenable<PlacementGhost?>? ghost,
          Set<Position>? attackTargets,
          Position? focusTarget,
          ValueListenable<WallPlanView?>? wallPlan,
          MapTileInput? planInput,
          ValueListenable<TileRect?>? frame,
          ValueListenable<List<Rect>>? covered,
          BlockedAreas? blocked,
          ValueListenable<bool>? holdView,
          CityZoneView? cityZones,
          TerritoryView? territory,
          bool ending = false,
          bool landTint = false,
          bool landNames = false,
          List<LandSign> landSigns = const [],
          VoidCallback? onLandTint,
          VoidCallback? onLandNames,
          DefenseView? defense,
          EventMarks? eventMarks,
          FactionView? factions,
          void Function(Position at, UnitType type)? onTroopTap,
          Set<String> concealed = const {},
          Set<String> passengers = const {}}) =>
      GameMap3D(
        key: key,
        controller: map.controller,
        map: map.map,
        units: map.units,
        buildings: map.buildings,
        cameraPosition: map.cameraPosition,
        selectedUnitId: map.selectedUnitId,
        picksTile: map.picksTile,
        boards: map.boards,
        gathers: map.gathers,
        onTapAt: map.onTapAt,
        selectedBuildingId: map.selectedBuildingId,
        selectedTilePosition: map.selectedTilePosition,
        validMovePositions: map.validMovePositions,
        gather: map.gather,
        mines: map.mines,
        onTileTap: map.onTileTap,
        onUnitTap: map.onUnitTap,
        onBuildingTap: map.onBuildingTap,
        onTroopTap: onTroopTap,
        concealed: concealed,
        passengers: passengers,
        airBases: map.airBases,
        enemyUnits: map.enemyUnits,
        enemyBuildings: map.enemyBuildings,
        explored: map.explored,
        inSight: map.inSight,
        travelDestinations: map.travelDestinations,
        flight: map.flight,
        patrolAreas: map.patrolAreas,
        airAim: map.airAim,
        travelRoutes: map.travelRoutes,
        exploreMarks: map.exploreMarks,
        settlerSites: map.settlerSites,
        rallyFlags: map.rallyFlags,
        arrivals: map.arrivals,
        goalAreas: map.goalAreas,
        named: map.named,
        signs: map.signs,
        unitName: map.unitName,
        waiting: map.waiting,
        onNearWaiting: map.onNearWaiting,
        rallyPath: map.rallyPath,
        founding: map.founding,
        onOverview: map.onOverview,
        territoryOn: map.territoryOn,
        onTerritory: map.onTerritory,
        landTint: landTint,
        landNames: landNames,
        landSigns: landSigns,
        onLandTint: onLandTint,
        onLandNames: onLandNames,
        territory: territory,
        ending: ending,
        controlsInsets: controlsInsets,
        showPosition: showPosition,
        ghost: ghost,
        attackTargets: attackTargets,
        focusTarget: focusTarget,
        wallPlan: wallPlan,
        planInput: planInput,
        frame: frame,
        covered: covered,
        blocked: blocked,
        holdView: holdView,
        cityZones: cityZones,
        defense: defense,
        eventMarks: eventMarks ?? map.eventMarks,
        factions: factions,
        eras: map.eras,
      );

  @override
  State<GameMap3D> createState() => GameMap3DState();
}

/// Taps and one-finger drags on tiles, for laying out a plan on the map.
class MapTileInput {
  final void Function(Position tile) onTap;
  final void Function(Position tile)? onDragStart;
  final void Function(Position tile)? onDragUpdate;
  final VoidCallback? onDragEnd;

  const MapTileInput({required this.onTap, this.onDragStart, this.onDragUpdate, this.onDragEnd});
}

class GameMap3DState extends State<GameMap3D> with TickerProviderStateMixin {
  late IsoCamera _camera;
  final TerrainRenderer _terrain = TerrainRenderer();
  final RepaintTick _tick = RepaintTick();
  final FrozenMap _frozen = FrozenMap();
  final ModelPainter _models = ModelPainter();

  /// Drives everything that moves (water, selection, aircraft).
  final AmbientClock _clock = AmbientClock();

  /// Units gliding to their new tile, new things growing out of the ground;
  /// a vsync ticker repaints while something of that moves.
  final SceneMotion _motion = SceneMotion();
  final Stopwatch _motionWatch = Stopwatch()..start();
  final ValueNotifier<int> _motionFrame = ValueNotifier(0);
  late final Ticker _motionTicker;

  /// Far out the map is small and so is what moves on it: a unit gliding to
  /// its new tile covers a few logical pixels (about the same size on any
  /// screen) in a frame at 30 frames a second, and the screen has to repaint
  /// the whole map for each. There (at this zoom and below) the frames come
  /// from a timer about every other vsync ([_paceStep]) instead of from the
  /// ticker, which repaints the whole map at every vsync. This holds for all
  /// that moves on the map (flashes, lunges, rings…), they share the frames.
  static const double _pacedZoom = 0.4;

  /// Once paced, the map stays so until the zoom is this much above
  /// [_pacedZoom] (a pinch around the limit does not switch back and forth).
  static const double _paceHysteresis = 0.03;
  bool _paced = false;

  /// From the start of one frame to the timer for the next: two vsyncs at
  /// 60 Hz less a little room for the timer to be late. The next frame is the
  /// first vsync after the timer: about 30 frames a second at 60 Hz, a few
  /// more at higher refresh rates, fewer if the timer is late.
  static const Duration _paceGap = Duration(milliseconds: 27);
  Timer? _paceTimer;

  /// Tells a fast screen (about 105 Hz and up) from the gaps of the ticker's
  /// frames. On one the map is paced close up too, to about 60 frames a
  /// second: twice that many repaints of the whole map are not seen as much
  /// as they heat the phone. A 60 or 90 Hz screen keeps the ticker.
  final RefreshProbe _refresh = RefreshProbe();

  /// The gap of the pace on a fast screen: a little under two of its frames.
  Duration get _fastGap => Duration(microseconds: (_refresh.paceGapMs * 1000).round());

  /// The frame a step asked for, until it begins.
  int? _paceFrame;

  /// When the last frame of the pace began (null: the pace has just started).
  Duration? _lastPaceFrame;
  bool _tickerEnabled = true;

  double get _now => _motionWatch.elapsedMicroseconds / 1e6;

  /// Flight of the camera to a new place.
  /// The flight of the camera (a tap far out, [flyTo]): its own clock, which never takes a step of more than [_flightStepMax]
  /// between two frames. A frame that takes long (the first one with the near terrain after zooming out) would else use up the whole
  /// flight, and the view would jump instead of flying.
  late final Ticker _flight;
  static const Duration _flightTime = Duration(milliseconds: 450), _flightStepMax = Duration(milliseconds: 50);
  Duration _flightAt = Duration.zero, _flightLast = Duration.zero;
  Duration _flightDuration = _flightTime;
  (double, double) _flightFrom = (0, 0);
  (double, double) _flightTo = (0, 0);

  Offset _lastFocal = Offset.zero;
  double _lastScale = 1;

  /// The map keeps sliding a little after a quick swipe and slows down.
  late final Ticker _glide;
  Offset _glideVelocity = Offset.zero;
  Duration _glideLast = Duration.zero;

  /// How fast a glide slows down (per second, exponential).
  static const double _glideFriction = 4.5;

  /// Why the map gave up (null: it draws). Another [TileMap] (a new or loaded game) is tried afresh.
  Object? _failure;

  /// So many draws in a row must fail before the map gives up: one bad frame is drawn again.
  static const int _drawTries = 3;
  int _failedDraws = 0;
  bool _drawFailed = false;

  /// Counts the redraws after a failed draw; as a key it makes every painter paint again.
  int _redraw = 0;

  /// The camera (for tests and the screen around the map).
  IsoCamera get camera => _camera;

  /// The land at its far levels (see [TerrainCoarse]), for the map zoomed out and for the chunks of the near terrain that are not
  /// made yet.
  final TerrainCoarse _coarse = TerrainCoarse();

  /// The world the map is zoomed out to see whole: the tiles that are shown (null: not known yet,
  /// then the zoom range is the old one).
  Rect? _frameRect;

  /// The colours of the opponents as of the last frame (the mini map is built from it).
  OwnerColors _ownerColorsNow = OwnerColors.of(const []);

  /// A tap where things are too small to be picked zooms in on the place, to this zoom.
  static const double _tapZoom = 0.35;

  @override
  void initState() {
    super.initState();
    final from = widget.cameraPosition;
    // A map that left before this one was there says where it looked.
    final left = widget.controller?.leftView;
    widget.controller?.leftView = null;
    final at = left?.tile ?? from;
    _camera = IsoCamera.atTile(at.x, at.y,
        zoom: (IsoCamera.fromControllerZoomFactor * (left?.zoom ?? 1)).clamp(IsoCamera.minZoom, IsoCamera.maxZoom));
    _flight = createTicker(_onFlightTick);
    _glide = createTicker(_onGlide);
    _motionTicker = createTicker((elapsed) {
      if (_mapHidden) {
        // Only the far levels are drawn: nothing that moves can be seen, so the glides need no frames
        // (they go on in time; the next build starts the ticker again where they can be seen).
        _motionTicker.stop();
        return;
      }
      if (!_motion.busy(_now)) {
        _motion.prune(_now);
        _motionTicker.stop();
        _splitAgain();
      } else if (!_refresh.fast) {
        _refresh.tick(elapsed);
      }
      _motionFrame.value++;
      // A fast screen has just shown itself: from the next frame on the timer
      // paces the map ([_syncMotion] stops the ticker).
      if (_refresh.fast && _motionTicker.isActive) _syncMotion(_tickerEnabled);
    });
    _attach(widget.controller);
    widget.frame?.addListener(_onFrame);
    _wakeZoom();
    widget.covered?.addListener(_onCovered);
    if (_stats) SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  /// `--dart-define=UI3D_STATS=true` prints frame times to the console.
  static const bool _stats = bool.fromEnvironment('UI3D_STATS');
  final List<FrameTiming> _timings = [];
  DateTime _lastStats = DateTime.now();

  void _onTimings(List<FrameTiming> timings) {
    _timings.addAll(timings);
    final now = DateTime.now();
    if (now.difference(_lastStats).inSeconds < 3 || _timings.isEmpty) return;
    _lastStats = now;
    double ms(Duration d) => d.inMicroseconds / 1000;
    String line(String name, List<double> v) {
      v.sort();
      final avg = v.reduce((a, b) => a + b) / v.length;
      return '$name avg ${avg.toStringAsFixed(1)} p95 ${v[(v.length * 0.95).floor().clamp(0, v.length - 1)].toStringAsFixed(1)} ms';
    }

    final t = _terrain.stats;
    debugPrint('ui3d ${_timings.length} frames | ${line('build', [for (final f in _timings) ms(f.buildDuration)])}'
        ' | ${line('raster', [for (final f in _timings) ms(f.rasterDuration)])}'
        ' | ${line('total', [for (final f in _timings) ms(f.totalSpan)])}'
        ' | chunks ${t.chunksVisible} visible, ${t.cachedChunks} cached, images ${(t.imageBytes / 1048576).toStringAsFixed(0)} MB | ${Ui3dProfile.report()}');
    _timings.clear();
  }

  @override
  void didUpdateWidget(GameMap3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cameraPosition != widget.cameraPosition) flyTo(widget.cameraPosition);
    if (oldWidget.controller != widget.controller) _attach(widget.controller);
    if (oldWidget.frame != widget.frame) {
      oldWidget.frame?.removeListener(_onFrame);
      widget.frame?.addListener(_onFrame);
    }
    if (oldWidget.map.seed != widget.map.seed || oldWidget.map.mapId != widget.map.mapId) {
      // Another world: nothing of the old one may stand in for it.
      _terrain.clear();
      _coarse.clear();
      _farMap = null;
    }
    if (!identical(oldWidget.map, widget.map)) {
      _failure = null;
      _failedDraws = 0;
    }
    if (oldWidget.covered != widget.covered) {
      oldWidget.covered?.removeListener(_onCovered);
      widget.covered?.addListener(_onCovered);
    }
    final newUnit = widget.selectedUnitId != null && widget.selectedUnitId != oldWidget.selectedUnitId;
    if (newUnit) {
      _clearFor = widget.selectedUnitId;
    } else if (widget.selectedUnitId == null) {
      _clearFor = null;
    }
    // The panel of the new selection is laid out in this frame; look after it.
    if (newUnit || (widget.selectedBuildingId != null && widget.selectedBuildingId != oldWidget.selectedBuildingId)) {
      // (a map still gliding would leave the new selection where it happens to be)
      _stopGlide();
      _queue.selected();
    }
  }

  /// The panel at the bottom or the turn buttons changed their place (a sheet of another height).
  void _onCovered() {
    if (_clearTarget != null || widget.focusTarget != null) {
      _keepTargetsClear();
    } else if (!(widget.holdView?.value ?? false) &&
        (widget.selectedUnitId != null || widget.selectedBuildingId != null)) {
      _queue.ask();
    }
  }

  /// When the map moves by itself (see [RevealQueue] and [_reveal]).
  late final RevealQueue _queue = RevealQueue((ask) {
    if (mounted) _reveal(ask);
  });

  /// A finger or the mouse drags or zooms the map; it is not moved under it.
  bool _gesturing = false;

  /// The flight under way is one the map began by itself (a jump of the engine, a selection brought into view): a tap
  /// during it stops it and does nothing else, as the map moves under the finger.
  bool _autoFlight = false;
  bool _swallowTap = false;

  /// The keys of the map's own controls, which lie over it too.
  final GlobalKey _miniMapKey = GlobalKey(), _zoomKey = GlobalKey();

  /// Moves the map, at most once, so that what was just selected (or the target of a jump) stands free of all panels; with
  /// a newly selected unit, first so far that its move tiles come out from under the panel at the bottom. A figure that is
  /// free already stays where it is.
  void _reveal(RevealAsk ask) {
    final (:jump, :focus, :newSelection) = ask;
    if (_gesturing || _glide.isActive) return;
    final (x, y) = jump != null
        ? (jump.x + 0.5, jump.y + 0.5)
        : _flight.isActive
            ? _flightTo
            : (_camera.centerX, _camera.centerY);
    // (a jump goes to its place whatever follows)
    void stay() {
      if (jump != null) {
        _flyToWorld(x, y);
        _autoFlight = true;
      }
    }
    // (the card of an attack has its own rule, see [_keepTargetsClear])
    if (jump == null && widget.focusTarget != null) return;
    final unitId = _clearFor;
    _clearFor = null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return stay();
    final unit = widget.units.where((u) => u.id == widget.selectedUnitId).firstOrNull;
    final city = widget.buildings
        .where((b) => b.id == widget.selectedBuildingId && b.type == BuildingType.cityCenter)
        .firstOrNull;
    final at = jump ?? focus ?? unit?.position ?? city?.position;
    if (at == null) return stay();
    Rect local(Rect r) => Rect.fromPoints(box.globalToLocal(r.topLeft), box.globalToLocal(r.bottomRight));
    final covered = [for (final r in widget.covered?.value ?? const <Rect>[]) local(r)];
    final blocked = [
      for (final r in widget.blocked?.measure() ?? const <Rect>[]) local(r),
      for (final key in [_miniMapKey, _zoomKey])
        for (final r in paintedRects(key.currentContext?.findRenderObject())) local(r),
    ];
    // Without a HUD that tells what stands on the map, the panels of [covered] are all there is.
    if (widget.blocked == null) blocked.addAll(covered);
    if (covered.isEmpty && widget.blocked == null) return stay();
    final zooming = _flight.isActive && _flightZoomTo != _flightZoomFrom;
    final cam = _camera.copy()
      ..centerX = x
      ..centerY = y
      ..zoom = zooming ? _flightZoomTo : _camera.zoom;
    Offset screenOf(Position p) =>
        cam.worldToScreen(p.x + 0.5, p.y + 0.5, TerrainField(_tileAt).standHeight(p.x, p.y));
    if (jump == null && !newSelection && !(Offset.zero & box.size).contains(screenOf(at))) return;
    // What is off the screen comes to the middle first, and from there out from under the panels.
    if (!(Offset.zero & box.size).contains(screenOf(at))) {
      cam
        ..centerX = at.x + 0.5
        ..centerY = at.y + 0.5;
    }
    if (jump == null && unit != null && unit.id == unitId && covered.isNotEmpty) {
      final shift = keepClearShift(
          [for (final p in {...widget.validMovePositions, ..._targets(), ...widget.gather.keys}) screenOf(p)],
          covered, screenOf(unit.position), box.size);
      cam.panBy(-shift);
    }
    final stands = screenOf(at);
    final k = (cam.zoom / IsoCamera.fromControllerZoomFactor).clamp(0.5, 1.6);
    // (a unit in a city stands beside the city's houses, not in the middle of the tile: the city's box holds both)
    final isCity = widget.buildings.any((b) => b.position == at && b.type == BuildingType.cityCenter);
    // (the "+" or tick of a tile stands above its figure)
    final mark = widget.gather.containsKey(at) ? 2 * GatherMarks.radius : 0.0;
    final figure = isCity
        ? Rect.fromLTRB(stands.dx - 36 * k, stands.dy - 52 * k - mark, stands.dx + 36 * k, stands.dy + 18 * k)
        : Rect.fromLTRB(stands.dx - 20 * k, stands.dy - 38 * k - mark, stands.dx + 20 * k, stands.dy + 10 * k);
    // The top bar begins at the top; the panel at the bottom is the wide one of [covered].
    final head = blocked
        .where((r) => r.top <= 1 && r.width > box.size.width / 2)
        .fold(0.0, (h, r) => math.max(h, r.bottom));
    final sheet = covered.where((r) => r.width >= r.height).fold(box.size.height, (s, r) => math.min(s, r.top));
    cam.panBy(moveIntoFreeView(figure, blocked, Offset.zero & box.size, head: head, sheet: sheet));
    final (toX, toY) = _flight.isActive ? _flightTo : (_camera.centerX, _camera.centerY);
    if ((cam.centerX - toX).abs() < 1e-6 && (cam.centerY - toY).abs() < 1e-6) return;
    if (zooming || !_bendFlight(cam.centerX, cam.centerY)) {
      _flyToWorld(cam.centerX, cam.centerY, zoom: zooming ? cam.zoom : null);
    }
    _autoFlight = true;
  }

  /// The unit whose tiles are still to be kept clear of the panels: only
  /// once, right after it was selected, so the map does not move while one
  /// plays on.
  String? _clearFor;

  /// The target of the attack card that has just opened: it and the unit must not lie under the card.
  Position? _clearTarget;

  void _keepClear(Position target) {
    _clearFor = widget.selectedUnitId;
    _clearTarget = target;
    WidgetsBinding.instance.addPostFrameCallback((_) => _keepTargetsClear());
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  /// How far (screen pixels) the tiles one can tap keep away from a panel.
  static const double _clearance = 24;

  /// Moves the map, if needed, so that the unit and the target of the attack card are not under the card (the tiles a
  /// newly selected unit can go to are seen to by [_reveal]).
  void _keepTargetsClear() {
    final id = _clearFor;
    final target = _clearTarget;
    final covered = widget.covered?.value ?? const <Rect>[];
    if (!mounted || target == null || id == null || id != widget.selectedUnitId || covered.isEmpty) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    _clearFor = null;
    _clearTarget = null;
    final unit = widget.units.where((u) => u.id == id).firstOrNull;
    // (held sideways the card of an attack stands beside the unit)
    if (unit == null || box.size.height < 560) return;
    Offset screenOf(Position p) => _camera.baseToScreen(IsoProjection.toBase(p.x + 0.5, p.y + 0.5));
    final shift = keepClearShift([screenOf(unit.position), screenOf(target)],
        [for (final r in covered) Rect.fromPoints(box.globalToLocal(r.topLeft), box.globalToLocal(r.bottomRight))],
        screenOf(unit.position), box.size);
    if (shift == Offset.zero) return;
    final cam = _camera.copy()..panBy(-shift);
    _flyToWorld(cam.centerX, cam.centerY);
    _autoFlight = true;
  }

  /// How far the view must move (screen pixels; positive = the tiles move
  /// up or left) so that no point of [tiles] lies under or within [_clearance]
  /// of a rectangle of [covered]. A wide rectangle (a panel at the bottom)
  /// pushes the tiles up, a tall one (buttons at the side) to the left. The
  /// [unit] stays at least 120 px from the top and 40 px from the left of
  /// [view].
  static Offset keepClearShift(List<Offset> tiles, List<Rect> covered, Offset unit, Size view) {
    var dx = 0.0, dy = 0.0;
    for (final r in covered) {
      final zone = Rect.fromLTRB(r.left - _clearance, r.top - _clearance, r.right + _clearance, r.bottom);
      for (final t in tiles) {
        if (!zone.contains(t)) continue;
        // (a tall card over most of a narrow screen is a panel at the bottom too)
        if (r.width >= r.height || r.width > view.width / 2) {
          dy = math.max(dy, t.dy - zone.top);
        } else {
          dx = math.max(dx, t.dx - zone.left);
        }
      }
    }
    dy = math.min(dy, math.max(0.0, unit.dy - 120));
    dx = math.min(dx, math.max(0.0, unit.dx - 40));
    return Offset(dx, dy);
  }

  /// "Next unit" and the like: the selection may or may not change, and the map moves only if [p] does not stand free.
  void _revealAt(Position p) {
    if (!mounted) return;
    _stopGlide();
    _queue.reveal(p);
  }

  /// A jump of the engine ("Find settler", "Go to city"): once the panels of what it selected are there, flies to [p]
  /// and out from under them in one movement (see [_reveal]).
  void _show(Position p) {
    if (!mounted) return;
    _flight.stop();
    _stopGlide();
    _queue.show(p);
  }

  /// Where tile [p] is on the screen (its middle, on the ground), or null while the map has no place yet.
  Offset? _screenOfTile(Position p) {
    final box = context.findRenderObject();
    if (!mounted || box is! RenderBox || !box.attached || !box.hasSize) return null;
    final local = _camera.worldToScreen(p.x + 0.5, p.y + 0.5, TerrainField(_tileAt).standHeight(p.x, p.y));
    return box.localToGlobal(local);
  }

  void _attach(GameMapController? c) {
    if (c == null) return;
    c.jumpToPosition = flyTo;
    c.show = _show;
    c.reveal = _revealAt;
    c.flyToView = _flyToView;
    c.screenOf = _screenOfTile;
    c.pointOf = _screenOfTile;
    c.keepClear = _keepClear;
    c.panBy = _panByKeys;
    c.zoomBy = _zoomByKeys;
    c.closeOverlay = _closeBorders;
    c.setZoom =
        (z) => setState(() {
              _camera.zoom = (z * IsoCamera.fromControllerZoomFactor).clamp(_camera.zoomFloor, IsoCamera.maxZoom);
              _keepInView();
            });
  }

  void _panByKeys(Offset delta) {
    if (!mounted) return;
    _queue.playerMoved();
    _flight.stop();
    _stopGlide();
    setState(() {
      _camera.panBy(delta);
      _keepInView();
    });
  }

  void _zoomByKeys(double factor) {
    if (!mounted) return;
    _queue.playerMoved();
    _flight.stop();
    _stopGlide();
    _zoomBy(factor);
  }

  bool _closeBorders() {
    if (!mounted || !_bordersOpen) return false;
    setState(() => _bordersOpen = false);
    return true;
  }

  @override
  void dispose() {
    _noteTimer?.cancel();
    _zoomTimer?.cancel();
    _queue.dispose();
    if (_stats) SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    // The controller must not keep a closure over this camera (tear-offs of the same method compare equal).
    if (widget.controller?.screenOf == _screenOfTile) widget.controller!.screenOf = null;
    if (widget.controller?.pointOf == _screenOfTile) widget.controller!.pointOf = null;
    _handOver();
    widget.frame?.removeListener(_onFrame);
    _coarse.clear();
    widget.covered?.removeListener(_onCovered);
    _flight.dispose();
    _motionTicker.dispose();
    _paceTimer?.cancel();
    _lookTimer?.cancel();
    _settleTimer?.cancel();
    if (_paceFrame != null) SchedulerBinding.instance.cancelFrameCallbackWithId(_paceFrame!);
    _glide.dispose();
    _motionFrame.dispose();
    _clock.dispose();
    _models.dispose();
    _terrain.dispose();
    _frozen.dispose();
    _tick.dispose();
    super.dispose();
  }

  /// When another map takes over the controller while this one is
  /// replaced, it starts where this view was, at about the same zoom. A map
  /// that is not there yet finds the view in the controller.
  void _handOver() {
    final c = widget.controller;
    // After a failure there is no view to hand over.
    if (c == null || _failure != null) return;
    final ownJump = flyTo; // tear-offs of the same method compare equal
    // Where the view was going counts, not where it happens to be: the jump that still waits for its panels, or the end
    // of the flight under way (at a game's start this map only stands in while the other one loads).
    final waiting = _queue.waitingJump;
    final (x, y) = waiting != null
        ? (waiting.x, waiting.y)
        : _flight.isActive
            ? (_flightTo.$1.floor(), _flightTo.$2.floor())
            : _camera.centerTile;
    final zoom = _camera.zoom / IsoCamera.fromControllerZoomFactor;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (c.jumpToPosition == null || c.jumpToPosition == ownJump) {
        c.leftView = (tile: Position(x: x, y: y), zoom: zoom.clamp(0.1, 2.5));
        if (c.jumpToPosition == ownJump) {
          c.jumpToPosition = null;
          c.show = null;
          c.reveal = null;
          c.flyToView = null;
          c.setZoom = null;
        }
        return;
      }
      c.setZoom?.call(zoom.clamp(0.1, 2.5));
      c.jumpToPosition?.call(Position(x: x, y: y));
    });
  }

  /// Moves the view smoothly so that tile [p] is in the middle.
  void flyTo(Position p) {
    // (the same place as a jump that waits for its panels: that one flies there)
    if (_queue.waitsFor(p)) return;
    _flyToWorld(p.x + 0.5, p.y + 0.5);
  }

  /// A slow flight that also zooms: [zoom] as for [GameMapController.setZoom], [lift] screen pixels above the middle
  /// where the tile is to stand (a sheet covers the lower part), [duration] null for no motion at all.
  void _flyToView(Position p, {required double zoom, double lift = 0, Duration? duration}) {
    final to = (_camera.zoomFloor > zoom * IsoCamera.fromControllerZoomFactor
        ? _camera.zoomFloor
        : math.min(zoom * IsoCamera.fromControllerZoomFactor, IsoCamera.maxZoom));
    final was = (_camera.centerX, _camera.centerY, _camera.zoom);
    _camera.centerX = p.x + 0.5;
    _camera.centerY = p.y + 0.5;
    _camera.zoom = to;
    _camera.panBy(Offset(0, -lift));
    final target = (_camera.centerX, _camera.centerY);
    _camera.centerX = was.$1;
    _camera.centerY = was.$2;
    _camera.zoom = was.$3;
    _flyToWorld(target.$1, target.$2, zoom: to, duration: duration ?? Duration.zero);
  }

  /// Brings [widget.frame] into the upper half of the view, which a bottom
  /// sheet leaves free, zooming out if it does not fit there.
  void _onFrame() {
    // After the frame: the panel that asks for this has its new height then.
    SchedulerBinding.instance.addPostFrameCallback((_) => _showFrame());
    SchedulerBinding.instance.scheduleFrame();
  }

  void _showFrame() {
    if (!mounted) return;
    final r = widget.frame?.value;
    final view = _camera.viewport;
    if (r == null || !mounted || view.isEmpty) return;
    final corners = [
      IsoProjection.toBase(r.minX.toDouble(), r.minY.toDouble()),
      IsoProjection.toBase(r.maxX + 1.0, r.minY.toDouble()),
      IsoProjection.toBase(r.minX.toDouble(), r.maxY + 1.0),
      IsoProjection.toBase(r.maxX + 1.0, r.maxY + 1.0),
    ];
    final box = corners
        .skip(1)
        .fold(Rect.fromPoints(corners[0], corners[0]), (b, c) => b.expandToInclude(Rect.fromPoints(c, c)));
    // Walls and badges stand above their tiles.
    final shown = Rect.fromLTRB(box.left, box.top - 2 * IsoProjection.heightPx, box.right, box.bottom);
    // Down to the panel that covers the lower part, so that nothing of the frame lies under it.
    const top = 0.1;
    var bottom = 0.52;
    for (final c in widget.covered?.value ?? const <Rect>[]) {
      if (c.width > view.width / 2 && c.top / view.height < bottom) bottom = math.max(0.3, c.top / view.height);
    }
    final fit = math.min(view.width * 0.8 / shown.width, view.height * (bottom - top) / shown.height);
    if (fit < _camera.zoom) setState(() => _camera.zoom = math.max(IsoCamera.minZoom, fit));
    // The middle of the frame goes to the middle of the free part.
    final lift = (0.5 - (top + bottom) / 2) * view.height / _camera.zoom;
    final (x, y) = IsoProjection.toWorld(shown.center + Offset(0, lift));
    _flyToWorld(x, y);
  }

  /// Zoom of the flight: from where it started to where it ends (the same when it only moves).
  double _flightZoomFrom = 1, _flightZoomTo = 1;

  /// Moves the view to ([x], [y]); with [zoom] it zooms there as well, always as a flight.
  void _flyToWorld(double x, double y, {double? zoom, Duration duration = _flightTime}) {
    if (!mounted) return;
    _stopGlide();
    // (another place to go: no longer the map's own flight)
    _autoFlight = _autoFlight && (x, y) == _flightTo;
    _flightFrom = (_camera.centerX, _camera.centerY);
    _flightTo = (x, y);
    _flightZoomFrom = _camera.zoom;
    _flightZoomTo = zoom == null ? _camera.zoom : zoom.clamp(_camera.zoomFloor, IsoCamera.maxZoom);
    final far = (_flightTo.$1 - _flightFrom.$1).abs() + (_flightTo.$2 - _flightFrom.$2).abs() > 80;
    // (a far move, a hidden map, and a person who asked for no motion: the view is there at once)
    _flightDuration = duration;
    if ((far && zoom == null) || duration == Duration.zero || !TickerMode.valuesOf(context).enabled || SemanticsBinding.instance.disableAnimations) {
      if (_flight.isActive) _flight.stop();
      setState(() {
        _camera.centerX = _flightTo.$1;
        _camera.centerY = _flightTo.$2;
        _camera.zoom = _flightZoomTo;
        _keepInView();
      });
      return;
    }
    _flightAt = Duration.zero;
    _flightLast = Duration.zero;
    if (_flight.isActive) _flight.stop();
    _flight.start();
  }

  /// Gives the flight under way another end ([x], [y]) without starting it anew: the view stays where it is now and goes
  /// on at its speed. "Next unit" and the like jump first and the panels of what they select are measured after; a new
  /// flight then would be a stop in mid-air. False when there is no flight, or it has all but arrived.
  bool _bendFlight(double x, double y) {
    if (!_flight.isActive) return false;
    final t = Curves.easeInOutCubic.transform((_flightAt.inMicroseconds / _flightDuration.inMicroseconds).clamp(0.0, 1.0));
    if (t > 0.9) return false;
    // (the start that puts the flight, this far along, exactly where the view is)
    _flightFrom = ((_camera.centerX - x * t) / (1 - t), (_camera.centerY - y * t) / (1 - t));
    _flightTo = (x, y);
    return true;
  }

  void _onFlightTick(Duration elapsed) {
    final step = elapsed - _flightLast;
    _flightLast = elapsed;
    _flightAt += step > _flightStepMax ? _flightStepMax : step;
    final value = (_flightAt.inMicroseconds / _flightDuration.inMicroseconds).clamp(0.0, 1.0);
    _onFlight(value);
    if (value >= 1 && _flight.isActive) _flight.stop();
  }

  void _onFlight(double value) {
    final t = Curves.easeInOutCubic.transform(value);
    setState(() {
      _camera.centerX = _flightFrom.$1 + (_flightTo.$1 - _flightFrom.$1) * t;
      _camera.centerY = _flightFrom.$2 + (_flightTo.$2 - _flightFrom.$2) * t;
      if (_flightZoomTo != _flightZoomFrom) {
        // Zooms are felt by their ratio: the steps are equal in the logarithm.
        _camera.zoom = math.exp(math.log(_flightZoomFrom) + (math.log(_flightZoomTo) - math.log(_flightZoomFrom)) * t);
      }
      _keepInView();
    });
  }

  /// A tap far out (where there is nothing to select): zooms in on the place.
  void _zoomInOn(Offset screen) {
    // In a world seen very wide a finger near one of the player's own goes exactly there.
    final own = widget.explored?.limit == null
        ? null
        : nearestMark([
            for (final b in widget.buildings)
              if (b.type == BuildingType.cityCenter) b.position,
            for (final u in widget.units) u.position,
          ], screen, (p) => _camera.worldToScreen(p.x + 0.5, p.y + 0.5), 24);
    if (own != null) return _flyToWorld(own.x + 0.5, own.y + 0.5, zoom: _tapZoom);
    final (x, y) = _camera.screenToGround(screen);
    _flyToWorld(x, y, zoom: _tapZoom);
  }

  /// Zoomed far out the world is on the screen as a whole: a drag or a flight must not lose it.
  void _keepInView() {
    // Looking around in an endless world ends at its limit: the middle of the screen does not leave it.
    final limit = widget.explored?.limit;
    if (limit != null) {
      _camera.centerX = _camera.centerX.clamp(limit.minX.toDouble(), limit.maxX + 1.0);
      _camera.centerY = _camera.centerY.clamp(limit.minY.toDouble(), limit.maxY + 1.0);
    }
    final r = limit == null ? _frameRect : _limitRect(limit);
    if (r != null && _camera.zoom < IsoCamera.detailStart) _camera.keepWorldInView(r);
  }

  static Rect _limitRect(({int minX, int minY, int maxX, int maxY}) l) =>
      Rect.fromLTRB(l.minX.toDouble(), l.minY.toDouble(), l.maxX + 1.0, l.maxY + 1.0);

  Timer? _lookTimer;

  void _lookSoon() {
    _lookTimer?.cancel();
    _lookTimer = Timer(_settle, () {
      if (mounted) _lookAround();
    });
  }

  /// What is on the screen, once the camera rests, belongs to the shown world (an endless one without fog of war).
  void _lookAround() {
    final explored = widget.explored;
    if (_gesturing || explored?.limit == null) return;
    final corners = MiniMapView.iso(_camera).corners;
    if (corners.isEmpty) return;
    explored!.view = [for (final c in corners) (c.dx, c.dy)];
    final xs = [for (final c in corners) c.dx], ys = [for (final c in corners) c.dy];
    if (explored.lookAt(xs.reduce(math.min).floor(), ys.reduce(math.min).floor(), xs.reduce(math.max).ceil(), ys.reduce(math.max).ceil())) {
      setState(() {});
    }
  }


  /// How the tile at ([x], [y]) is drawn (resources scaled to how much was
  /// first seen there).
  @visibleForTesting
  Tile debugLookAt(int x, int y) => _lookAt(x, y);

  /// The far levels of the terrain (for tests).
  @visibleForTesting
  TerrainCoarse get debugCoarse => _coarse;

  /// As if a draw had failed (for tests).
  @visibleForTesting
  void debugFailDraw(Object error) => _drawError(error, StackTrace.current);

  void _report(Object error, StackTrace stack) =>
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: '3D map'));

  /// A painter could not draw: draws again, and gives up only if that keeps failing.
  void _drawError(Object error, StackTrace stack) {
    if (_failure != null || _drawFailed) return;
    _drawFailed = true;
    _report(error, stack);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _drawFailed = false;
      if (++_failedDraws >= _drawTries) {
        setState(() => _failure = error);
        return;
      }
      setState(() => _redraw++);
      // The redraw went well: the count starts anew.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_drawFailed) _failedDraws = 0;
      });
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  Tile _tileAt(int x, int y) => widget.map.getTileAt(x, y);

  /// How much each resource tile held when this map first showed it, so a
  /// tile looks as full as it was found and emptier with every harvest
  /// (tiles start with different amounts). Kept with this map only.
  final Map<int, int> _found = {};
  int? _foundSeed;

  /// Tiles as the terrain draws them: the resource amount scaled to what
  /// the tile was found with.
  Tile _lookAt(int x, int y) {
    final t = widget.map.getTileAt(x, y);
    final type = t.resourceType;
    if (_foundSeed != widget.map.seed) {
      _found.clear();
      _foundSeed = widget.map.seed;
    }
    final key = (x + 0x4000) * 0x8000 + (y + 0x4000);
    if (type == null || t.resourceAmount <= 0) {
      // A forest whose wood was seen and is now gone is drawn as cut forest
      // (wood with nothing left); a forest that never had wood stays wild.
      if (t.type == TileType.forest && _found.containsKey(key)) {
        return t.copyWith(resourceType: ResourceType.wood, resourceAmount: 0);
      }
      return t;
    }
    final found = _found.putIfAbsent(key, () => t.resourceAmount);
    final full = ResourceLook.fullAmount(type, t.type);
    final shown = found <= 0 ? full : (t.resourceAmount * full / found).ceil();
    return shown == t.resourceAmount ? t : t.copyWith(resourceAmount: shown);
  }

  int get _seenVersion {
    final e = widget.explored;
    if (e == null) return 0;
    return Object.hash(e.count, e.minX, e.maxX, e.minY, e.maxY, e.showAll);
  }

  // Input ----------------------------------------------------------------------

  /// True while one finger draws a plan instead of moving the map.
  bool _drawing = false;

  void _onScaleStart(ScaleStartDetails d) {
    _gesturing = true;
    _queue.playerMoved();
    _flight.stop();
    _stopGlide();
    _lastFocal = d.localFocalPoint;
    _lastScale = 1;
    final input = widget.planInput;
    if (input?.onDragStart != null && d.pointerCount == 1) {
      final tile = _tileUnder(d.localFocalPoint);
      if (tile != null) {
        _drawing = true;
        input!.onDragStart!(tile);
      }
    }
  }

  /// The tile drawn under [screen], or null if picking failed.
  Position? _tileUnder(Offset screen) {
    try {
      return TilePicker.pick(_camera.screenToBase(screen), TerrainField(_tileAt));
    } catch (e, s) {
      _report(e, s);
      return null;
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    if (_drawing) {
      if (d.pointerCount > 1) {
        // A second finger: it was a pinch after all.
        _drawing = false;
        widget.planInput?.onDragEnd?.call();
      } else {
        final tile = _tileUnder(d.localFocalPoint);
        if (tile != null) widget.planInput?.onDragUpdate?.call(tile);
        _lastFocal = d.localFocalPoint;
        return;
      }
    }
    setState(() {
      if (d.scale != _lastScale) {
        _camera.zoomAt(d.localFocalPoint, d.scale / _lastScale);
        _lastScale = d.scale;
      }
      _camera.panBy(d.localFocalPoint - _lastFocal);
      _lastFocal = d.localFocalPoint;
      _keepInView();
    });
  }

  void _onScaleEnd(ScaleEndDetails d) {
    _gesturing = false;
    // Held still before lifting: nothing is built any more that would ask.
    _lookSoon();
    if (_drawing) {
      _drawing = false;
      widget.planInput?.onDragEnd?.call();
      return;
    }
    final v = d.velocity.pixelsPerSecond;
    // Only after a swipe with one finger (or the mouse), not after a pinch.
    if (_lastScale != 1 || d.pointerCount > 1 || v.distance < 200 || !TickerMode.valuesOf(context).enabled) return;
    _glideVelocity = v.distance > 4000 ? v / v.distance * 4000 : v;
    _glideLast = Duration.zero;
    _glide.start();
  }

  void _onGlide(Duration elapsed) {
    final dt = ((elapsed - _glideLast).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _glideLast = elapsed;
    if (dt == 0) return;
    final decay = math.exp(-_glideFriction * dt);
    // The distance covered in dt while slowing down from v to v * decay.
    final step = _glideVelocity * ((1 - decay) / _glideFriction);
    _glideVelocity *= decay;
    setState(() {
      _camera.panBy(step);
      _keepInView();
    });
    if (_glideVelocity.distance < 15) _stopGlide();
  }

  void _stopGlide() {
    if (_glide.isActive) _glide.stop();
    _glideVelocity = Offset.zero;
  }

  /// The mouse wheel zooms; on a touchpad two fingers move the map and a
  /// pinch zooms (in a browser these arrive as signals, not as gestures).
  void _onPointerSignal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent && e is! PointerScaleEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (event) {
      _flight.stop();
      _stopGlide();
      _queue.playerMoved();
      setState(() {
        if (event is PointerScaleEvent) {
          _camera.zoomAt(event.localPosition, event.scale);
        } else if (event is PointerScrollEvent) {
          if (event.kind == PointerDeviceKind.trackpad) {
            _camera.panBy(-event.scrollDelta);
          } else {
            _camera.zoomAt(event.localPosition, math.exp(-event.scrollDelta.dy / 400));
          }
        }
        _keepInView();
      });
    });
  }

  List<SceneObject> _scene = const [];

  /// Every object of the game, laid out ([SceneLayout.layout]), and what it
  /// was laid out from.
  List<SceneObject> _layout = const [];
  List<Object?>? _layoutInputs;
  final SceneCache _sceneCache = SceneCache();

  static bool _sameAll(List<Object?> a, List<Object?> b) {
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  /// The units, buildings and the land of the layout's inputs: the very same ones, in the same order.
  static bool _sameThings(List<Object?> a, List<Object?> b) {
    for (var i = 0; i < 4; i++) {
      final x = a[i] as List<Object>?, y = b[i] as List<Object>?;
      if (identical(x, y)) continue;
      if (x == null || y == null || x.length != y.length) return false;
      for (var k = 0; k < x.length; k++) {
        if (!identical(x[k], y[k])) return false;
      }
    }
    return identical(a[5], b[5]);
  }

  /// The rest of the layout's inputs: mines, the selected unit and who is on board.
  static bool _sameChoices(List<Object?> a, List<Object?> b) =>
      listEquals(a[4] as List<Position>, b[4] as List<Position>) &&
      a[6] == b[6] &&
      setEquals(a[7] as Set<String>, b[7] as Set<String>);

  // Visible water, kept while the view stays on the same tiles.
  (TileRect, int, int)? _waterKey;
  List<WaterTile> _water = const [];

  /// Below this zoom the water's glitter is too small to see, and so is the
  /// bob of ships and aircraft: the clock ticks [_clockFar] for them too
  /// (kept until the zoom is [_clockHysteresis] above it).
  static const double _waterFxZoom = 0.55;
  static const double _clockHysteresis = 0.03;
  bool _clockSlow = false;
  static const Duration _clockNear = Duration(milliseconds: 50), _clockFar = Duration(milliseconds: 100);

  List<WaterTile> _visibleWater(SeenLookup? seen) {
    if (_camera.zoom < _waterFxZoom) return const [];
    final r = _camera.visibleTiles(maxZ: 0, above: 0);
    // (the water asks only the kind of each tile; maps compared by value would be gone through tile by tile)
    final key = (r, _farStamp(), _seenVersion);
    if (key != _waterKey) {
      _waterKey = key;
      _water = WaterEffects.collect(r, _tileAt, seen);
    }
    return _water;
  }

  TapResolver get _resolver => TapResolver(
        units: widget.units,
        buildings: widget.buildings,
        enemyUnits: widget.enemyUnits ?? const [],
        enemyBuildings: widget.enemyBuildings ?? const [],
        selectedUnitId: widget.selectedUnitId,
        validMoves: widget.validMovePositions,
        picksTile: widget.picksTile,
        boards: widget.boards,
        gathers: widget.gathers,
      );

  /// What a tap at [screen] (local pixels) asks for.
  MapTap tapAt(Offset screen) {
    final base = _camera.screenToBase(screen);
    // A tap on a target marker attacks that target, even where the marker
    // floats over a tile the unit could walk to.
    final marked = ScenePainter.targetMarkerAt(_scene, _targets(), base, _camera.zoom);
    if (marked != null) return TapTile(marked);
    final object = SceneLayout.hit(_scene, base);
    final tile = TilePicker.pick(base, TerrainField(_tileAt));
    final selected = widget.units.where((u) => u.id == widget.selectedUnitId).firstOrNull;
    if (selected != null && selected.spec.nuclearBlast &&
        selected.canAct && tile != selected.position &&
        selected.combatCapability!.canAttackAt(selected.position, tile)) {
      return TapTile(tile);
    }
    return _resolver.resolve(object: object, tile: tile);
  }

  /// So far out that nothing that stands on the map is shown (see [SceneDetail]): nothing that moves or grows can be seen.
  bool get _mapHidden => _camera.zoom < SceneDetail.citiesNone;

  /// The far levels show only the kind of each tile, so they are made again only when one of them changes, not with every change
  /// of the map (a harvest, a building).
  int _farStamp() {
    final map = widget.map;
    final before = _farMap;
    if (!identical(map, before)) {
      if (before == null || !TileType.values.every((kind) => TileMap.sameBy(before, map, (t) => t.type == kind))) _farVersion++;
      _farMap = map;
    }
    return _farVersion;
  }

  TileMap? _farMap;
  int _farVersion = 0;

  (Object?, Object?, Object)? _enemyColorsOf;

  /// The colours of the opponents in view. Kept while the lists are the same: a frame that moves the camera need not look at
  /// thousands of buildings again.
  OwnerColors _enemyColors() {
    final of = (widget.enemyUnits, widget.enemyBuildings, OwnerColors.assigned as Object);
    if (of == _enemyColorsOf) return _ownerColorsNow;
    _enemyColorsOf = of;
    final ids = <String>{};
    for (final u in widget.enemyUnits ?? const <Unit>[]) {
      ids.add(u.ownerID);
    }
    for (final b in widget.enemyBuildings ?? const <Building>[]) {
      ids.add(b.ownerID);
    }
    return OwnerColors.of(ids);
  }

  /// A number that is the same while the land of the owners is: the view of it is made again with every change of the game.
  int _landStamp(TerritoryView view) {
    if (!identical(view, _landView)) {
      _landView = view;
      // Every tile of every owner: land that ends at the sea has no border lines, but is coloured all the same.
      var h = 0;
      for (final (p, owner) in view.land) {
        // (mixed by hand: there are some hundred thousand tiles, and no list of their hashes is needed)
        h = 0x1fffffff & (h * 31 + p.x);
        h = 0x1fffffff & (h * 31 + p.y);
        h = 0x1fffffff & (h * 31 + owner.hashCode);
      }
      _landHash = Object.hash(view.me, h);
    }
    return _landHash;
  }

  TerritoryView? _landView;
  int _landHash = 0;

  /// How often what repaints the map has been asked to (a frame of the ticker or of the pace).
  @visibleForTesting
  int get motionFrames => _motionFrame.value;

  /// Whether the map stood still at its last build.
  bool _wasStill = false;

  /// Stops what [_syncMotion] started.
  void _stopMotion() {
    if (_motionTicker.isActive) _motionTicker.stop();
    _paceTimer?.cancel();
    _paceTimer = null;
    if (_paceFrame != null) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(_paceFrame!);
      _paceFrame = null;
    }
  }

  /// Once nothing glides any more the map is built again, to be split into its still and moving layers.
  void _splitAgain() {
    if (_clock.running && mounted) setState(() {});
  }

  /// The camera of the last build: the layers are split only while it rests (see [ScenePass]).
  (double, double, double, Size)? _builtView;
  Timer? _settleTimer;

  /// How long the camera must rest before the map is split: longer than the models wait before they make their sprites
  /// ([ModelPainter.spriteSettleMs]), so that the still image is made with them.
  static const Duration _settle = Duration(milliseconds: 300);

  /// Whether the camera is where the last build saw it; if not, looks again once it has rested.
  bool _rested(Size size) {
    final view = (_camera.centerX, _camera.centerY, _camera.zoom, size);
    final rested = view == _builtView;
    _builtView = view;
    // Its own timer: a build that sees the same view must not call off looking around.
    if (!rested) _lookSoon();
    _settleTimer?.cancel();
    _settleTimer = rested
        ? null
        : Timer(_settle, () {
            if (mounted && _clock.running) setState(() {});
          });
    return rested;
  }

  /// Starts what repaints the map while something glides, grows or flashes
  /// (and switches between the ticker and the paced timer when the zoom
  /// crosses [_pacedZoom]).
  void _syncMotion(bool enabled) {
    _tickerEnabled = enabled;
    if (!enabled || _mapHidden || !_motion.busy(_now)) return;
    _paced = _camera.zoom <= _pacedZoom || (_paced && _camera.zoom <= _pacedZoom + _paceHysteresis);
    if (_paced || _refresh.fast) {
      if (_motionTicker.isActive) _motionTicker.stop();
      if (_paceTimer == null && _paceFrame == null) {
        _lastPaceFrame = null;
        _paceTimer = Timer(Duration.zero, _paceStep);
      }
    } else {
      _paceTimer?.cancel();
      _paceTimer = null;
      if (_paceFrame != null) {
        SchedulerBinding.instance.cancelFrameCallbackWithId(_paceFrame!);
        _paceFrame = null;
      }
      if (!_motionTicker.isActive) {
        _refresh.restart();
        _motionTicker.start();
      }
    }
  }

  /// One paced frame, and the timer for the next. The timer starts when the
  /// frame begins (not when the step runs), so the frames keep their beat
  /// with the screen: a vsync, the next one skipped, the next one drawn.
  void _paceStep() {
    _paceTimer = null;
    if (!mounted || !_tickerEnabled || _mapHidden) return;
    final busy = _motion.busy(_now);
    if (!busy) _motion.prune(_now);
    // One more frame when it is over, as the ticker paints: the end state.
    _motionFrame.value++;
    if (!busy) {
      _splitAgain();
      return;
    }
    _paceFrame = SchedulerBinding.instance.scheduleFrameCallback((stamp) {
      _paceFrame = null;
      if (!mounted) return;
      // On a fast screen the frames of the pace show whether the screen is
      // still as fast as it was measured: if it is not (a phone that went
      // from 120 to 90 Hz), the ticker takes over and measures it again.
      if (!_paced && _refresh.fast) {
        final last = _lastPaceFrame;
        _lastPaceFrame = stamp;
        if (last != null && _refresh.notePaced((stamp - last).inMicroseconds / 1000) && _motion.busy(_now)) {
          _syncMotion(_tickerEnabled);
          return;
        }
      }
      _paceTimer = Timer(_paced || !_refresh.fast ? _paceGap : _fastGap, _paceStep);
    });
  }

  void _onTapUp(TapUpDetails d) {
    if (_swallowTap) {
      _swallowTap = false;
      return;
    }
    // A tap on the map closes the window of the flag button.
    if (_bordersOpen) setState(() => _bordersOpen = false);
    // Far out the things are too small to be picked: a tap zooms in on the place.
    if (_camera.zoom < IsoCamera.tapZoomsBelow && widget.planInput == null) {
      _zoomInOn(d.localPosition);
      return;
    }
    final input = widget.planInput;
    if (input != null) {
      final tile = _tileUnder(d.localPosition);
      if (tile == null) return;
      if (_fingers) HapticFeedback.selectionClick();
      _motion.tap(tile, _now);
      _syncMotion(TickerMode.valuesOf(context).enabled);
      input.onTap(tile);
      return;
    }
    final MapTap tap;
    try {
      final under = _airBaseTap(d.localPosition) ?? tapAt(d.localPosition);
      tap = _gatherTap(d.localPosition, under) ?? under;
    } catch (e, s) {
      _report(e, s);
      return;
    }
    // A short tick and flash under the finger: the tap was taken.
    if (_fingers) HapticFeedback.selectionClick();
    if (tap case TapTile(:final position) || ChooseAt(:final position)) {
      _motion.tap(position, _now);
      _syncMotion(TickerMode.valuesOf(context).enabled);
    }
    final at = switch (tap) {
      TapTile(:final position) || ChooseAt(:final position) => position,
      TapUnit(:final id) => widget.units.where((u) => u.id == id).firstOrNull?.position,
      TapBuilding() => null,
    };
    if (at != null) widget.onTapAt?.call(at);
    switch (tap) {
      case TapTile(:final position):
        _foundingNoteFor(position);
        // (the tile tapped stays what it is: who asks for a command gets this one)
        widget.onNearWaiting?.call(_waitingAt(d.localPosition, position));
        widget.onTileTap(position);
      case TapUnit(:final id):
        widget.onUnitTap(id);
      case TapBuilding(:final id):
        widget.onBuildingTap(id);
      case ChooseAt(:final position):
        _choose(position);
    }
  }

  /// A tap on a "+" or tick of a group: the tile it belongs to. Null: it is not on one, and means what it would reach
  /// without the marks ([under], see [GatherMarks.within]).
  MapTap? _gatherTap(Offset screen, MapTap under) {
    if (widget.gather.isEmpty) return null;
    final within = GatherMarks.within(under,
        marked: widget.gather.keys,
        targets: _targets(),
        units: widget.units,
        buildings: widget.buildings,
        ground: (p) => _tileAt(p.x, p.y).type,
        enemyUnits: widget.enemyUnits,
        enemyBuildings: widget.enemyBuildings);
    if (within == 0) return null;
    final base = _camera.screenToBase(screen);
    final field = TerrainField(_tileAt);
    final hit = GatherMarks.hit([
      for (final p in widget.gather.keys)
        (
          (GatherMarks.centre(IsoProjection.toBase(p.x + 0.5, p.y + 0.5, field.standHeight(p.x, p.y)), _camera.zoom) - base) *
              _camera.zoom,
          p,
        ),
    ], within: within);
    return hit == null ? null : TapTile(hit);
  }

  /// A tap on the number of aircraft of a base (48 dp), see [AirBaseView.tap]. Null: it is not on one.
  MapTap? _airBaseTap(Offset screen) {
    final anchors = SceneLayout.airBadgeAnchors(_scene, widget.airBases);
    if (anchors.isEmpty) return null;
    final base = _camera.screenToBase(screen);
    final hit = AirBaseView.hit([for (final (badge, o, home) in anchors) ((home - base) * _camera.zoom, (badge, o))]);
    if (hit == null) return null;
    final (badge, o) = hit;
    return AirBaseView.tap(badge,
        under: TilePicker.pick(base, TerrainField(_tileAt)),
        picksTile: widget.picksTile,
        moves: widget.validMovePositions,
        targets: _targets().toSet(),
        buildingId: o.building?.id,
        carrierId: o.unit?.id);
  }

  /// A waiting unit is small on a map seen from far: a tap within 48 dp of its figure, or on its name, is near it. Null
  /// where something stands on the tile tapped or on the waiting one.
  Position? _waitingAt(Offset at, Position tile) {
    bool taken(Position p) =>
        widget.units.any((u) => u.position == p) ||
        widget.buildings.any((b) => b.position == p) ||
        (widget.enemyUnits?.any((u) => u.position == p) ?? false) ||
        (widget.enemyBuildings?.any((b) => b.position == p) ?? false);
    if (taken(tile)) return null;
    Offset ground(Position p) => _camera.worldToScreen(p.x + 0.5, p.y + 0.5, TerrainField(_tileAt).standHeight(p.x, p.y));
    // A name sign stands for its group: any of its free tiles opens the same card.
    final signs = _camera.zoom >= .6
        ? waitingSigns(WaitingUnit.groups(widget.waiting), ground, waitingSignWidth, _camera.zoom)
        : const <(List<WaitingUnit>, Rect)>[];
    Position? signed(bool Function(List<WaitingUnit>) which) {
      for (final (group, rect) in signs) {
        final free = group.map((u) => u.place).where((p) => !taken(p)).firstOrNull;
        // (several: only what is drawn; one alone, which comes last, a little more)
        if (which(group) && free != null && rect.inflate(group.length > 1 ? 0 : 2.4).contains(at)) return free;
      }
      return null;
    }

    // The sign of several lies on top of the map and has room of its own, so it comes before the tile under it.
    final shared = signed((group) => group.length > 1);
    if (shared != null) return shared;
    // A tap on a waiting unit's own tile means that one, whatever figure of a neighbour reaches over it.
    if (widget.waiting.any((u) => u.place == tile)) return null;
    Position? nearest;
    var best = double.infinity;
    void offer(Position p, Offset middle) {
      final distance = (at - middle).distanceSquared;
      if (!taken(p) && distance < best) (nearest, best) = (p, distance);
    }

    for (final unit in widget.waiting) {
      final figure = Rect.fromCenter(center: ground(unit.place).translate(0, -10), width: 48, height: 48);
      if (figure.contains(at)) offer(unit.place, figure.center);
    }
    return nearest ?? signed((group) => group.length == 1);
  }

  /// "Aircraft (6)" under an airfield with aircraft.
  String? _aircraftNote(BuildContext context, Building b) {
    if (b.type != BuildingType.airfield) return null;
    final base = widget.airBases.where((a) => a.at == b.position && a.lead.ownerID == b.ownerID).firstOrNull;
    return base == null ? null : context.t('air:inHangar', args: {'count': base.count});
  }

  /// Several of my things on one tile. Units of one kind are one troop: a
  /// tile with only one troop, or with only workers, selects it at once;
  /// otherwise the player
  /// chooses, from large rows that are easy to hit with a finger, one row per
  /// building and per troop (not per unit).
  void _choose(Position position) {
    final buildings = widget.buildings.where((b) => b.position == position).toList();
    final units = widget.units.where((u) => u.position == position).toList();
    final troops = <UnitType, List<Unit>>{};
    final aboard = <Unit>[];
    for (final u in units) {
      if (widget.passengers.contains(u.id)) {
        aboard.add(u);
      } else {
        (troops[u.type] ??= []).add(u);
      }
    }
    final onTroop = widget.onTroopTap;
    if (onTroop != null && buildings.isEmpty && aboard.isEmpty && troops.length == 1) {
      onTroop(position, troops.keys.single);
      return;
    }
    // Only workers (with a building or not): no question. The kind with one
    // that can still act is chosen, the most of them first; the panel then
    // offers the building and the other kinds on the tile.
    if (onTroop != null && aboard.isEmpty && troops.isNotEmpty && units.every((u) => !u.isCombatUnit)) {
      final kinds = troops.entries.toList()
        ..sort((a, b) {
          final ready = (b.value.any((u) => u.canAct) ? 1 : 0).compareTo(a.value.any((u) => u.canAct) ? 1 : 0);
          return ready != 0 ? ready : b.value.length.compareTo(a.value.length);
        });
      onTroop(position, kinds.first.key);
      return;
    }
    // Right: always what it is (building, unit, troop, on board); a troop's
    // readiness is a second line under its name.
    Widget row(BuildContext context, Widget icon, String title, String kind, VoidCallback pick, {String? note}) =>
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            Navigator.of(context).pop();
            pick();
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF263040),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: HudStyle.rim),
            ),
            child: Row(children: [
              SizedBox.square(dimension: 40, child: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: const TextStyle(color: HudStyle.text, fontWeight: FontWeight.w600, fontSize: 15)),
                  if (note != null) Text(note, style: const TextStyle(color: HudStyle.gold, fontSize: 12)),
                ]),
              ),
              Text(kind, style: const TextStyle(color: HudStyle.muted, fontSize: 12)),
            ]),
          ),
        );
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('tapDispatcher:title')),
        content: SizedBox(
          width: 340,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final b in buildings)
                row(context, ModelIcon.building(b.type, ownerId: b.ownerID), b.type.nameIn(context), context.t('tapDispatcher:building'), () => widget.onBuildingTap(b.id),
                    note: _aircraftNote(context, b)),
              // The largest troops first.
              for (final MapEntry(key: type, value: list) in troops.entries.toList()
                ..sort((a, b) => b.value.length.compareTo(a.value.length)))
                if (onTroop == null)
                  for (final u in list)
                    row(context, ModelIcon.unit(u.type), widget.unitName?.call(u.type, [u]) ?? u.type.nameIn(context), context.t('tapDispatcher:unit'), () => widget.onUnitTap(u.id))
                else if (list.length == 1)
                  row(context, ModelIcon.unit(type), widget.unitName?.call(type, list) ?? type.nameIn(context), context.t('tapDispatcher:unit'), () => widget.onUnitTap(list.single.id))
                else
                  row(context, ModelIcon.unit(type), '${list.length} ${widget.unitName?.call(type, list) ?? type.nameIn(context, count: list.length)}', context.t('tapDispatcher:troop'),
                      () => onTroop(position, type),
                      note: context.t('tapDispatcher:ready', args: {'ready': list.where((u) => u.canAct).length, 'total': list.length})),
              for (final u in aboard)
                row(context, ModelIcon.unit(u.type), widget.unitName?.call(u.type, [u]) ?? u.type.nameIn(context), context.t('tapDispatcher:onBoard'), () => widget.onUnitTap(u.id)),
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(0, HudStyle.touch)),
            onPressed: () {
              Navigator.of(context).pop();
              widget.onTileTap(position);
            },
            child: Text(context.t('tapDispatcher:justTile')),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(96, HudStyle.touch)),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.t('common:cancel')),
          ),
        ],
      ),
    );
  }

  /// Opponent tiles the selected unit can attack: as the screen worked
  /// them out, else by the unit's range alone.
  Set<Position> _targets() {
    final given = widget.attackTargets;
    if (given != null) return given;
    final id = widget.selectedUnitId;
    if (id == null) return const {};
    final unit = widget.units.where((u) => u.id == id).firstOrNull;
    final reach = unit?.combatCapability;
    if (unit == null || reach == null || !unit.canAct) return const {};
    return {
      for (final u in widget.enemyUnits ?? const <Unit>[])
        if (reach.canAttackAt(unit.position, u.position)) u.position,
      for (final b in widget.enemyBuildings ?? const <Building>[])
        if (reach.canAttackAt(unit.position, b.position)) b.position,
    };
  }

  /// Why the last tapped tile is no place for a city (shown for a moment).
  String? _foundingNote;
  Timer? _noteTimer;

  /// A tap on a tile while a settler is selected: says what is wrong when
  /// the tile is too close to a city.
  void _foundingNoteFor(Position p) {
    final text = widget.founding?.messageAt(p);
    _noteTimer?.cancel();
    if (text != null || _foundingNote != null) setState(() => _foundingNote = text);
    if (text != null) {
      _noteTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _foundingNote = null);
      });
    }
  }

  void _zoomBy(double factor) {
    setState(() {
      _camera.zoomAt(_camera.screenCenter, factor);
      _keepInView();
    });
    _wakeZoom();
  }

  /// How long the zoom buttons stay fully visible on a narrow screen after
  /// they were last used; then they fade, so they do not sit on the map.
  static const Duration zoomFadeAfter = Duration(seconds: 3);

  /// The zoom buttons are faded (a narrow screen, unused for a while).
  bool _zoomFaded = false;
  Timer? _zoomTimer;

  /// Shows the zoom buttons fully and fades them again after [zoomFadeAfter].
  void _wakeZoom() {
    _zoomTimer?.cancel();
    if (_zoomFaded) setState(() => _zoomFaded = false);
    _zoomTimer = Timer(zoomFadeAfter, () {
      if (mounted) setState(() => _zoomFaded = true);
    });
  }

  // Building -----------------------------------------------------------------

  /// The planned way of the (one) travelling unit shown: its tile first.
  List<Position> _routeTiles() {
    if (widget.travelRoutes.isEmpty) return const [];
    final r = widget.travelRoutes.first;
    final unit = widget.units.where((u) => u.id == r.unitId).firstOrNull;
    return unit == null ? const [] : [unit.position, ...r.tiles];
  }

  @override
  Widget build(BuildContext context) {
    if (_failure != null) {
      return ColoredBox(
        color: Colors.black,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(context.t('gameMap3d:noWebgl'),
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white)),
          ),
        ),
      );
    }
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      _camera.viewport = size;
      final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
      final explored = widget.explored;
      // The map zooms out until the whole shown world is on the screen (and no less far than it
      // always did); where the world is small that is the old limit.
      _frameRect = _worldFrame(explored);
      // In an endless world without fog of war it zooms out further, to as far as looking around may take it.
      final reach = explored?.limit == null ? _frameRect : _limitRect(explored!.limit!);
      _camera.zoomFloor = reach == null ? IsoCamera.minZoom : _camera.fitZoom(reach);
      if (_camera.zoom < _camera.zoomFloor) {
        _camera.zoom = _camera.zoomFloor;
        _keepInView();
      }
      // Zoomed out far, the same land is drawn at its far levels (with fewer points), which take over from the near terrain.
      final coarseAmount = _camera.coarseAmount;
      final ownerColors = _ownerColorsNow = _enemyColors();
      final coarseLand = _coarseLand(ownerColors);
      final field = TerrainField(_tileAt);
      final farStamp = _farStamp();
      // The objects change only with the game; a frame that only moves the
      // camera (most of them) takes them as they were.
      final inputs = [
        widget.units,
        widget.buildings,
        widget.enemyUnits,
        widget.enemyBuildings,
        widget.mines,
        widget.map,
        widget.selectedUnitId,
        widget.passengers,
      ];
      final changed = _layoutInputs == null || !_sameAll(inputs, _layoutInputs!);
      // The screen makes its lists anew with every change of its own (a selection, a window): what is in them says
      // whether the units, buildings and land are still those of the last look.
      final sameThings = _layoutInputs != null && (!changed || _sameThings(inputs, _layoutInputs!));
      if (!sameThings) {
        final mine = {for (final u in widget.units) u.ownerID, for (final b in widget.buildings) b.ownerID};
        _motion.update(
          units: [...widget.units, ...?widget.enemyUnits],
          buildings: [...widget.buildings, ...?widget.enemyBuildings],
          now: _now,
          own: mine.contains,
          tileAt: _tileAt,
        );
      }
      if (!sameThings || (changed && !_sameChoices(inputs, _layoutInputs!))) {
        _layout = SceneLayout.layout(
          field: field,
          units: widget.units,
          buildings: widget.buildings,
          enemyUnits: widget.enemyUnits ?? const [],
          enemyBuildings: widget.enemyBuildings ?? const [],
          mines: widget.mines,
          selectedUnitId: widget.selectedUnitId,
          passengers: widget.passengers,
          cache: _sceneCache,
          terrain: farStamp,
        );
      }
      if (changed) _layoutInputs = inputs;
      // While rounds run on their own the map stands still (see [MapStill]): each new state is shown as it ends up.
      final still = MapStill.of(context);
      if (still) {
        if (changed || !_wasStill) _motion.settle();
        _stopMotion();
      } else {
        _motion.prune(_now);
        _syncMotion(TickerMode.valuesOf(context).enabled);
      }
      _wasStill = still;
      // (the further out the less of the things on the map is shown, see [SceneDetail]; the selected unit and building stay)
      _scene = SceneLayout.visible(_layout, _camera,
          detail: _camera.zoom, keep: {if (widget.selectedUnitId != null) widget.selectedUnitId!, if (widget.selectedBuildingId != null) widget.selectedBuildingId!});
      final targets = _targets();
      final selected = widget.units.where((u) => u.id == widget.selectedUnitId).firstOrNull;
      final missileRange = selected != null && (selected.spec.expendable || selected.spec.missileClass != null)
          ? (selected.position, selected.combatCapability!.attackRange)
          : null;
      // Without fog of war nothing is dark: the whole world counts as seen (see ExploredArea.showWorld).
      final SeenLookup? seen = explored == null || explored.showAll ? null : (x, y) => explored.contains(Position(x: x, y: y));
      final water = _visibleWater(seen);
      // Far out the little movements are a logical pixel or less.
      _clockSlow = _camera.zoom < _waterFxZoom || (_clockSlow && _camera.zoom < _waterFxZoom + _clockHysteresis);
      // Tick only while something on the screen moves.
      _clock.running = TickerMode.valuesOf(context).enabled &&
          !still &&
          !_mapHidden &&
          (widget.selectedTilePosition != null ||
              widget.selectedUnitId != null ||
              widget.selectedBuildingId != null ||
              targets.isNotEmpty ||
              water.isNotEmpty ||
              _scene.any((o) => o.kind == SceneKind.mine || o.isAir));
      // Water, flags, wheels and the pulse of what is chosen are calm enough for ten frames a second (the arrow over the
      // chosen unit hops slowly for it); ships and aircraft close up keep twice as many.
      _clock.interval = !_clockSlow && _scene.any((o) => o.isAir || (o.unit?.isNaval ?? false)) ? _clockNear : _clockFar;
      // While only the small movements go on, the map is split: what stays is kept as one image, and only the moving layer
      // is painted on a tick of the clock.
      final rested = _rested(size);
      final split = _clock.running && rested && !_motion.busy(_now);
      // While the map stands still it is kept as one image (see [FrozenMap]).
      _frozen.update(
          still: still || split,
          camera: (_camera.centerX, _camera.centerY, _camera.zoom),
          size: constraints.biggest,
          pixelRatio: dpr,
          changes: split ? [_tick] : [_tick, _motionFrame, _clock, plannedGhosts, widget.ghost, widget.wallPlan]);
      final scenePainter = ScenePainter(
        camera: _camera.copy(),
        scene: _scene,
        airBases: widget.airBases,
        field: field,
        terrain: (_sceneCache, farStamp),
        overlay: SceneOverlay(
          selectedTile: widget.selectedTilePosition,
          gather: widget.gather,
          moves: widget.validMovePositions,
          selectedUnitId: widget.selectedUnitId,
          selectedBuildingId: widget.selectedBuildingId,
          targets: targets,
          missileRange: missileRange,
          focusTarget: widget.focusTarget,
          route: _routeTiles(),
          routeStops: [
            for (final r in widget.travelRoutes)
              for (final i in r.turnEnds) r.tiles[i],
          ],
          goals: widget.travelDestinations,
          flight: widget.flight,
          patrolAreas: widget.patrolAreas,
          airAim: widget.airAim,
          exploring: [for (final m in widget.exploreMarks) (m.from, m.target)],
          founding: widget.founding,
          settlerSites: widget.settlerSites,
          rallyFlags: widget.rallyFlags,
          arrivals: widget.arrivals,
          goalAreas: widget.goalAreas,
          named: widget.named,
          signs: widget.signs,
          textScaler: MediaQuery.textScalerOf(context),
          occupied: widget.named.isEmpty
              ? const []
              : [for (final u in widget.units) u.position, for (final u in widget.enemyUnits ?? const <Unit>[]) u.position],
          waiting: widget.waiting,
          rallyPath: widget.rallyPath,
          zones: widget.cityZones,
          // (far out the land of the owners is in the ground itself, see [TerrainCoarse])
          territory: coarseAmount < 1 ? widget.territory : null,
          territoryFade: 1 - coarseAmount,
          landTint: widget.landTint,
          landSigns: widget.landSigns,
          goldBorders: widget.ending,
          defense: widget.defense,
          events: widget.eventMarks,
        ),
        colors: ownerColors,
        models: _models,
        eras: widget.eras,
        clock: _clock,
        devicePixelRatio: dpr,
        water: water,
        concealed: widget.concealed,
        unseen: widget.inSight != null
            ? (p) => !widget.inSight!(p)
            : explored == null || explored.showAll
                ? null
                : (p) => !explored.contains(p),
        onError: _drawError,
        motion: AmbientClock.frozen ? null : _motion,
        motionTime: () => _now,
        repaint: _motionFrame,
        ghost: widget.ghost,
        previewGhosts: widget.previewGhosts,
        wallPlan: widget.wallPlan,
      );
      final shared = SceneSplit();
      return Listener(
        onPointerSignal: _onPointerSignal,
        onPointerUp: (e) => _queue.pointerGone(e.pointer),
        onPointerCancel: (e) => _queue.pointerGone(e.pointer),
        onPointerDown: (e) {
          _queue.pointerDown(e.pointer);
          _stopGlide();
          _swallowTap = _autoFlight && _flight.isActive;
          if (_swallowTap) _flight.stop();
          if (e.kind == PointerDeviceKind.touch && !_touched) setState(() => _touched = true);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: _onScaleStart,
          onScaleEnd: _onScaleEnd,
          onScaleUpdate: _onScaleUpdate,
          onTapUp: _onTapUp,
          child: Stack(
            children: [
              Positioned.fill(
                child: SnapshotWidget(
                  key: ValueKey(_redraw),
                  controller: _frozen.controller,
                  child: Stack(children: [
                    if (coarseAmount > 0)
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(
                            key: const ValueKey('coarse-land'),
                            painter: TerrainCoarsePainter(
                              coarse: _coarse,
                              camera: _camera.copy(),
                              // An endless world is made as it is looked at: nothing past its end, and spread over frames.
                              typeAt: explored?.limit == null ? widget.map.terrainAt : TerrainCoarse.within(widget.map.terrainAt, ExploredArea.worldEdge),
                              waits: explored?.limit != null,
                              seen: seen,
                              mapStamp: farStamp,
                              seenStamp: _seenVersion,
                              land: coarseLand,
                              tick: _tick,
                              onError: _drawError,
                            ),
                          ),
                        ),
                      ),
                    if (coarseAmount < 1)
                      Positioned.fill(
                        child: _fadeOut(
                          coarseAmount,
                          RepaintBoundary(
                            child: CustomPaint(
                              painter: TerrainLayerPainter(
                                held: () => _frozen.controller.allowSnapshotting,
                                renderer: _terrain,
                                camera: _camera.copy(),
                                devicePixelRatio: dpr,
                                tileAt: _lookAt,
                                seen: seen,
                                mapVersion: ByIdentity(widget.map),
                                seenVersion: _seenVersion,
                                tick: _tick,
                                onError: _drawError,
                                standIn: (canvas, cx, cy, make) => _coarse.drawTiles(canvas, cx, cy,
                                    typeAt: widget.map.terrainAt, seen: seen, mapStamp: farStamp, seenStamp: _seenVersion, make: make),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: split ? scenePainter.layer(ScenePass.still, shared) : scenePainter,
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
              if (split)
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(key: const ValueKey('moving-layer'), painter: _MovingLayer(scenePainter.layer(ScenePass.moving, shared))),
                  ),
                ),
              if (widget.showPosition && !widget.ending)
                Positioned(
                  bottom: 10 + widget.controlsInsets.bottom,
                  left: 10 + widget.controlsInsets.left,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        context.t('sceneMapControls:position', args: {'x': _camera.centerTile.$1, 'y': _camera.centerTile.$2}),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              // Phones and tablets zoom with two fingers; the buttons are
              // for mouse and trackpad.
              if (!_fingers && !widget.ending)
                Positioned(
                  left: 10 + widget.controlsInsets.left,
                  top: widget.controlsInsets.top,
                  bottom: widget.controlsInsets.bottom,
                  child: Center(
                    // On a narrow screen they fade after a while (they sit
                    // on the map there); using one brings them back.
                    child: AnimatedOpacity(
                      key: const ValueKey('zoomButtons'),
                      opacity: _zoomFaded && (MediaQuery.maybeSizeOf(context)?.width ?? 1000) < 600 ? 0.4 : 1,
                      duration: const Duration(milliseconds: 300),
                      child: Column(
                        key: _zoomKey,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _zoomButton(Icons.add, context.t('sceneMapControls:zoomIn'), 1.25),
                          const SizedBox(height: 8),
                          _zoomButton(Icons.remove, context.t('sceneMapControls:zoomOut'), 0.8),
                        ],
                      ),
                    ),
                  ),
                ),
              // Nothing known yet (before the first game starts): no mini map,
              // else only its view frame would stand there, like a broken sign.
              // While a plan is drawn on the map, the mini map and its buttons give it their room.
              // Far out in an endless world the player's own are too small to see: marks of a fixed size show them.
              if (explored?.limit != null && coarseAmount > 0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      key: const ValueKey('own-marks'),
                      painter: OwnMarksPainter(
                        camera: _camera.copy(),
                        cities: [for (final b in widget.buildings) if (b.type == BuildingType.cityCenter) b.position],
                        troops: [for (final u in widget.units) u.position],
                        strength: coarseAmount,
                      ),
                    ),
                  ),
                ),
              if (explored != null && explored.count > 0 && !widget.ending && widget.planInput == null) _miniMap(explored),
              if (_foundingNote != null) FoundingNote(_foundingNote!),
            ],
          ),
        ),
      );
    });
  }

  /// [child] fading out as the far levels take over (not wrapped at all while they have not begun).
  Widget _fadeOut(double coarseAmount, Widget child) =>
      coarseAmount > 0 ? Opacity(opacity: 1 - coarseAmount, child: child) : child;

  /// The tiles that are shown, as a rectangle (null when nothing is known yet).
  static Rect? _worldFrame(ExploredArea? e) {
    if (e == null || (e.count == 0 && !(e.showAll && e.box != null))) return null;
    return Rect.fromLTRB(e.frameMinX.toDouble(), e.frameMinY.toDouble(), e.frameMaxX + 1.0, e.frameMaxY + 1.0);
  }

  /// The land of the mini map: the land the map shows, in the colours of its owners (null: the borders are off).
  WorldLand? _worldLand(OwnerColors colors) {
    final view = widget.territory;
    return view == null ? null : WorldLand.of(view, factions: widget.factions, colors: colors);
  }

  /// The land painted into the ground where the map is drawn at its far levels: the same land and colours as the borders close up
  /// (null: the borders are off).
  CoarseLand? _coarseLand(OwnerColors colors) {
    final view = widget.territory;
    if (view == null) return null;
    final others = view.others.toList()..sort();
    return CoarseLand(
      ownerAt: view.ownerAt,
      colorOf: (owner) => colors.of(owner, own: owner == view.me).toARGB32(),
      stamp: (_landStamp(view), widget.landTint, Object.hashAll([for (final o in others) colors.of(o, own: false).toARGB32()])),
      tint: widget.landTint ? CoarseLand.strong : CoarseLand.plain,
    );
  }

  Widget _miniMap(ExploredArea explored) {
    final phone = (MediaQuery.maybeSizeOf(context)?.width ?? 1000) < MiniMap3D.largeFrom;
    final size = phone ? const Size(118, 72) : const Size(184, 112);
    return Positioned(
      left: 8 + widget.controlsInsets.left,
      top: 8 + widget.controlsInsets.top,
      child: Column(key: _miniMapKey, crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        MiniMap3D(
          map: widget.map,
          explored: explored,
          myBuildings: widget.buildings,
          myUnits: widget.units,
          enemyBuildings: widget.enemyBuildings ?? const [],
          view: MiniMapView.iso(_camera, held: explored.limit != null),
          arrivals: widget.arrivals,
          waiting: widget.waiting,
          size: size,
          onJump: (p) {
            _queue.playerMoved();
            // With the whole of an endless world on the screen it stands in the middle: a jump has to come nearer.
            if (explored.limit != null && _camera.zoom < IsoCamera.detailStart) {
              // At once: a flight begun anew with every step of a drag would not get anywhere.
              _flight.stop();
              setState(() {
                _camera.zoom = _tapZoom;
                _camera.centerX = p.x + 0.5;
                _camera.centerY = p.y + 0.5;
                _keepInView();
              });
            } else {
              flyTo(p);
            }
          },
          land: _worldLand(_ownerColorsNow),
        ),
        if (widget.onOverview != null) ...[
          const SizedBox(height: 6),
          WorldOverviewButton(onPressed: widget.onOverview!),
          if (widget.onTerritory != null) ...[
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TerritoryLayerButton(
                  on: widget.territoryOn, opensWindow: true, onPressed: () => setState(() => _bordersOpen = !_bordersOpen)),
              if (_bordersOpen) ...[
                const SizedBox(width: 8),
                BordersPopover(
                  borders: widget.territoryOn,
                  tint: widget.landTint,
                  names: widget.landNames,
                  onBorders: widget.onTerritory!,
                  onTint: widget.onLandTint ?? () {},
                  onNames: widget.onLandNames ?? () {},
                  onClose: () => setState(() => _bordersOpen = false),
                ),
              ],
            ]),
          ],
        ],
      ]),
    );
  }

  bool _bordersOpen = false;

  /// A finger has touched the map (seen from the first touch, for browsers
  /// that do not tell the platform).
  bool _touched = false;

  bool get _fingers =>
      _touched || defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;

  Widget _zoomButton(IconData icon, String tooltip, double factor) =>
      HudButton(icon: icon, tooltip: tooltip, onPressed: () => _zoomBy(factor));
}

/// The moving layer of a split map (not itself a [ScenePainter]: of those the map has one).
class _MovingLayer extends CustomPainter {
  _MovingLayer(this.scene) : super(repaint: scene.movingChanges);

  final ScenePainter scene;

  @override
  void paint(Canvas canvas, Size size) => scene.paint(canvas, size);

  @override
  bool shouldRepaint(_MovingLayer old) => true;
}
