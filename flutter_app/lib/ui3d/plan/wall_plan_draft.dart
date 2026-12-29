import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import 'wall_plan.dart';

/// How the player lays out a plan.
enum PlanMode { ring, line, tap }

/// What the map shows of a wall plan: each tile with what it is, the build
/// order of the walls and the wall the architect goes for next.
class WallPlanView {
  final List<PlanTile> tiles;
  final Map<Position, int> order;
  final Position? next;

  /// A plan being laid out (brighter, with gates and barriers marked).
  final bool draft;

  /// A blueprint: the step number on each of its tiles (null: a plan of walls,
  /// numbered by [order]).
  final Map<Position, String>? labels;

  /// The buildings of the blueprint still to build, drawn see-through.
  final List<(BuildingType, Position)> buildings;

  /// Buildings of the city plan (the autopilot's): shown dashed, to take over.
  final List<(BuildingType, Position)> cityJobs;

  /// The tiles other blueprints have taken, with the architect's tag.
  final Map<Position, String> others;

  /// The numbers of the architects, on the tiles they stand on.
  final Map<Position, String> tags;

  const WallPlanView(
      {required this.tiles,
      required this.order,
      this.next,
      this.draft = false,
      this.labels,
      this.buildings = const [],
      this.cityJobs = const [],
      this.others = const {},
      this.tags = const {}});

  bool get isEmpty => tiles.isEmpty && buildings.isEmpty && cityJobs.isEmpty && others.isEmpty && tags.isEmpty;

  /// The view of [tiles] with walls numbered in their order.
  factory WallPlanView.of(List<PlanTile> tiles, {Position? next, bool draft = false}) {
    final order = <Position, int>{};
    var n = 0;
    for (final t in tiles) {
      if (t.spot == PlanSpot.wall || t.spot == PlanSpot.built) order[t.at] = ++n;
    }
    return WallPlanView(tiles: tiles, order: order, next: next, draft: draft);
  }

  @override
  bool operator ==(Object other) =>
      other is WallPlanView &&
      other.draft == draft &&
      other.next == next &&
      listEquals(other.tiles, tiles) &&
      mapEquals(other.order, order) &&
      mapEquals(other.labels, labels) &&
      listEquals(other.buildings, buildings) &&
      listEquals(other.cityJobs, cityJobs) &&
      mapEquals(other.others, others) &&
      mapEquals(other.tags, tags);

  @override
  int get hashCode => Object.hash(Object.hashAll(tiles), next, draft, Object.hashAll(buildings), Object.hashAll(cityJobs));
}

/// A wall plan while the player lays it out: a ring around a city, a line
/// drawn with the finger, or tiles tapped one by one. Gates are walls of the
/// ring or line the player left open.
class WallPlanDraft extends ChangeNotifier {
  WallPlanDraft({required this.unitId, required GameState state, this.type = BuildingType.wall}) : _state = state {
    // A dam has no ring around a city.
    if (isDam && mode == PlanMode.ring) mode = PlanMode.tap;
    final unit = GameState.unitById(state.units, unitId);
    final at = unit?.position ?? const Position(x: 0, y: 0);
    center = nearestCity(state, unit?.ownerID ?? state.currentPlayerId, at);
  }

  final String unitId;

  /// What the plan builds: walls or dams.
  final BuildingType type;
  bool get isDam => type == BuildingType.dam;

  GameState _state;

  /// Whether this changes a plan that was already running.
  bool changing = false;

  /// Tiles tapped one by one at first: the simplest, and it never runs
  /// through a city by surprise. Afterwards the mode last used (in this
  /// session).
  PlanMode mode = lastMode;
  static PlanMode lastMode = PlanMode.tap;

  /// The city the ring goes around.
  Position? center;

  /// How far outside the city tiles the ring goes (1: right next to them;
  /// see [WallPlanner.aroundLabels]).
  int radius = 1;

  /// The corners of the drawn line, and the end the finger is on now.
  final List<Position> corners = [];
  Position? _dragEnd;

  /// Tiles tapped one by one, in order.
  final List<Position> picked = [];

  /// Walls left open.
  final Set<Position> gates = {};

  /// A tap on a tile of the plan leaves it open as a gate (or closes it).
  bool gateTool = false;

  void setGateTool(bool on) {
    if (on == gateTool) return;
    gateTool = on;
    notifyListeners();
  }

  static const int maxRadius = 4;

  /// The id of the city the ring goes around.
  String? get cityId {
    final c = center;
    if (c == null) return null;
    final b = _state.getBuildingAt(c);
    return b is CityCenter ? b.id : null;
  }

  GameState get state => _state;

  /// Takes the newest game state without telling listeners (the screen
  /// passes it while it builds anyway).
  void updateState(GameState s) => _state = s;

  String get _player => GameState.unitById(_state.units, unitId)?.ownerID ?? _state.currentPlayerId;

  /// The own city closest to [at].
  static Position? nearestCity(GameState state, String playerId, Position at) {
    Position? best;
    for (final b in state.buildings) {
      if (b.type != BuildingType.cityCenter || b.ownerID != playerId) continue;
      if (best == null || b.position.manhattanDistance(at) < best.manhattanDistance(at)) best = b.position;
    }
    return best;
  }

  /// The tiles of the plan, in the order they are walked; a dam's in the
  /// order they can be built.
  List<Position> get tiles => isDam ? WallPlanner.damOrder(_state, _player, _drawn) : _drawn;

  List<Position> get _drawn {
    final unit = GameState.unitById(_state.units, unitId);
    switch (mode) {
      case PlanMode.ring:
        final id = cityId;
        return id == null ? const [] : WallPlanner.aroundCity(_state, id, radius, startNear: unit?.position);
      case PlanMode.line:
        final points = [...corners, if (_dragEnd != null && (corners.isEmpty || corners.last != _dragEnd)) _dragEnd!];
        final drawn = WallPlanner.polyline(points);
        // A dam is walked on: no diagonal steps.
        final line = isDam
            ? WallPlanner.walkable(drawn, prefer: (p) => _state.map.getTile(p).type == TileType.water)
            : drawn;
        // Start at the end the architect is closer to.
        if (unit != null &&
            line.length > 1 &&
            line.last.manhattanDistance(unit.position) < line.first.manhattanDistance(unit.position)) {
          return line.reversed.toList();
        }
        return line;
      case PlanMode.tap:
        return List.of(picked);
    }
  }

  List<PlanTile> get classified => WallPlanner.classify(_state, _player, tiles, gates: gates, type: type);

  WallPlanView get view => WallPlanView.of(classified, draft: true);

  /// The plan to start (null while it has no wall to build).
  WallPlan? get plan {
    final p = WallPlanner.planOf(unitId, classified, type: type);
    return WallPlanner.remaining(_state, _player, p).isEmpty ? null : p;
  }

  /// Walls still to build in this plan.
  /// About how many rounds the architect needs for the walls still to build.
  int get rounds => WallPlanner.roundsFor(
      GameState.unitById(_state.units, unitId)?.position,
      [
        for (final t in classified)
          if (t.spot == PlanSpot.wall) t.at
      ],
      type: type,
      own: (p) => Territory.of(_state).ownerAt(p) == _player);

  /// The gates and the tiles with a building in the way.
  (int, int) get openings {
    final c = classified;
    return (c.where((t) => t.spot == PlanSpot.gate).length, c.where((t) => t.spot == PlanSpot.blocked).length);
  }

  int get wallsToBuild => classified.where((t) => t.spot == PlanSpot.wall).length;

  void setMode(PlanMode m) {
    if (m == mode) return;
    mode = m;
    // A dam's way of drawing is not carried over to the next wall plan.
    if (!isDam) lastMode = m;
    gates.clear();
    notifyListeners();
  }

  /// The walls a ring [distance] tiles out would take (still to build).
  int wallsAt(int distance) {
    final id = cityId;
    if (id == null) return 0;
    return WallPlanner.classify(_state, _player, WallPlanner.aroundCity(_state, id, distance))
        .where((t) => t.spot == PlanSpot.wall)
        .length;
  }

  void setRadius(int r) {
    final v = r.clamp(1, maxRadius);
    if (v == radius) return;
    radius = v;
    gates.clear();
    notifyListeners();
  }

  /// A tap on the map while planning.
  void tapTile(Position p) {
    if (gateTool && mode != PlanMode.ring) {
      if (tiles.contains(p)) {
        _toggleGate(p);
        notifyListeners();
      }
      return;
    }
    switch (mode) {
      case PlanMode.ring:
        final building = _state.getBuildingAt(p);
        if (building != null && building.type == BuildingType.cityCenter && building.ownerID == _player) {
          center = p;
          gates.clear();
        } else if (tiles.contains(p)) {
          _toggleGate(p);
        } else {
          return;
        }
      case PlanMode.line:
        if (!isDam && tiles.contains(p) && corners.length > 1) {
          _toggleGate(p);
        } else if (corners.isEmpty || corners.last != p) {
          corners.add(p);
        } else {
          return;
        }
      case PlanMode.tap:
        if (!picked.remove(p)) picked.add(p);
    }
    notifyListeners();
  }

  void _toggleGate(Position p) {
    final spot = WallPlanner.spotOf(_state, _player, p);
    if (spot != PlanSpot.wall) return;
    if (!gates.remove(p)) gates.add(p);
  }

  /// The finger went down on [p] to draw (line mode).
  void dragStart(Position p) {
    if (mode != PlanMode.line) return;
    if (corners.isEmpty || corners.last != p) corners.add(p);
    _dragEnd = p;
    notifyListeners();
  }

  void dragUpdate(Position p) {
    if (mode != PlanMode.line || p == _dragEnd) return;
    _dragEnd = p;
    notifyListeners();
  }

  void dragEnd() {
    final end = _dragEnd;
    _dragEnd = null;
    if (end != null && (corners.isEmpty || corners.last != end)) corners.add(end);
    notifyListeners();
  }

  bool get canUndo => switch (mode) {
        PlanMode.ring => gates.isNotEmpty,
        PlanMode.line => corners.isNotEmpty,
        PlanMode.tap => picked.isNotEmpty,
      };

  /// Takes back the last corner, tile or gate.
  void undo() {
    switch (mode) {
      case PlanMode.ring:
        if (gates.isNotEmpty) gates.remove(gates.last);
      case PlanMode.line:
        if (corners.isNotEmpty) corners.removeLast();
        gates.removeWhere((g) => !tiles.contains(g));
      case PlanMode.tap:
        if (picked.isNotEmpty) picked.removeLast();
    }
    notifyListeners();
  }

  void clear() {
    corners.clear();
    picked.clear();
    gates.clear();
    _dragEnd = null;
    notifyListeners();
  }
}
