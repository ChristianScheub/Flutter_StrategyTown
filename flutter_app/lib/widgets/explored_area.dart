import 'dart:math' as math;
import 'dart:typed_data';

import 'package:game_core/game_core.dart';

/// The tiles a player has already seen: everything within [radius] of one of
/// its buildings or units, now or earlier. It only exists in the screen (the
/// computer players never read it), and it starts again when a game is started
/// or loaded.
///
/// Without fog of war the display shows the whole world, not only what was
/// explored: see [showWorld]. That is the display only: [contains], [count] and
/// the extents stay what was explored, because the automatic orders of the
/// player (workers, scouts) read them.
class ExploredArea {
  static const int radius = 12;

  /// What has been seen: one bit per tile, a row of 32 tiles in a word, 32 rows to a block (32-bit words, because dart2js has no
  /// 64-bit integers), the blocks by their place. A block is made when a tile in it is first seen.
  final Map<int, Uint32List> _blocks = {};
  int _count = 0;
  final Set<int> _anchors = {};
  int minX = 0, maxX = 0, minY = 0, maxY = 0;

  /// Whether the display shows the whole world (a game without fog of war),
  /// and the box of it that is framed (null until [showWorld] has made one).
  bool showAll = false;
  ({int minX, int minY, int maxX, int maxY})? box;

  List<Building>? _boxedBuildings;
  ({int minX, int minY, int maxX, int maxY})? _buildingBox;

  /// How far the box of a free game reaches beyond the outermost buildings, and
  /// the grid it grows on (so that a new building rarely changes the box).
  static const int boxMargin = 12, boxGrid = 8;

  /// Looking around in a game without fog of war whose world has no end reaches to where the game itself ends ([worldEdge]
  /// tiles from the start, see `TileMap.isValidPosition`); the shown world grows on a grid of [lookStep] tiles.
  static const int worldEdge = 1000, lookStep = 16;

  /// The corners of what the main view showed when it last rested, in tiles (for the overview).
  List<(double, double)> view = const [];

  /// The box round what is there ([_base]), what was looked at beyond it ([_viewed], kept with a save) and how far the
  /// view may go ([limit]; null where looking adds nothing).
  ({int minX, int minY, int maxX, int maxY})? _base, _viewed, _limit;
  ({int minX, int minY, int maxX, int maxY})? get limit => _limit;

  /// What was looked at, to be saved (null: nothing).
  List<int>? get viewedToJson => switch (_viewed) { null => null, final v => [v.minX, v.minY, v.maxX, v.maxY] };

  /// Takes what [viewedToJson] gave; anything else is nothing looked at.
  void restoreViewed(List<int>? v) {
    // Near the world's edge the shown box reaches a little past it (its margin and grid): such a value is cut, not dropped.
    int cut(int n) => n.clamp(-worldEdge - 4 * lookStep, worldEdge + 4 * lookStep);
    _viewed = v != null && v.length == 4 && v[0] <= v[2] && v[1] <= v[3]
        ? (minX: cut(v[0]), minY: cut(v[1]), maxX: cut(v[2]), maxY: cut(v[3]))
        : null;
  }

  /// The tiles [minX] .. [maxY] were on the screen: in an endless world without fog of war they belong to the shown world
  /// from now on, up to [limit]. Whether that grew.
  bool lookAt(int minX, int minY, int maxX, int maxY) {
    final limit = _limit;
    if (limit == null) return false;
    int down(int v) => (v / lookStep).floor() * lookStep;
    int up(int v) => (v / lookStep).ceil() * lookStep;
    final seen = _cut((minX: down(minX), minY: down(minY), maxX: up(maxX), maxY: up(maxY)), limit);
    if (seen == null) return false;
    final before = box;
    _viewed = _union(_viewed, seen);
    _spread();
    return box != before;
  }

  static ({int minX, int minY, int maxX, int maxY})? _union(
          ({int minX, int minY, int maxX, int maxY})? a, ({int minX, int minY, int maxX, int maxY})? b) =>
      a == null
          ? b
          : b == null
              ? a
              : (minX: math.min(a.minX, b.minX), minY: math.min(a.minY, b.minY), maxX: math.max(a.maxX, b.maxX), maxY: math.max(a.maxY, b.maxY));

  static ({int minX, int minY, int maxX, int maxY})? _cut(
      ({int minX, int minY, int maxX, int maxY}) a, ({int minX, int minY, int maxX, int maxY}) to) {
    final cut = (minX: math.max(a.minX, to.minX), minY: math.max(a.minY, to.minY), maxX: math.min(a.maxX, to.maxX), maxY: math.min(a.maxY, to.maxY));
    return cut.minX <= cut.maxX && cut.minY <= cut.maxY ? cut : null;
  }

  /// Sets what the display shows for the game in [state]: with fog of war what was
  /// explored, without it the whole world. The world of a fixed map (a scenario) is the
  /// whole map; in a free game, whose map has no end, it is the box round every
  /// building of every player and everything explored.
  void showWorld(GameState state) {
    final global = Vision.agiSight(state, state.currentPlayerId);
    if (state.fogOfWar && !global && !Vision.spaceReveal(state, state.currentPlayerId)) {
      showAll = false;
      box = _base = _limit = null;
      return;
    }
    showAll = true;
    final frame = state.map.frame;
    if (frame != null) {
      box = (minX: frame.minX, minY: frame.minY, maxX: frame.maxX, maxY: frame.maxY);
      _base = _limit = null;
      return;
    }
    int? x0, y0, x1, y1;
    void add(int x, int y) {
      x0 = x0 == null || x < x0! ? x : x0;
      y0 = y0 == null || y < y0! ? y : y0;
      x1 = x1 == null || x > x1! ? x : x1;
      y1 = y1 == null || y > y1! ? y : y1;
    }

    // The buildings' box is kept for their list: a move leaves the list as it is, and there are thousands of them.
    if (!identical(state.buildings, _boxedBuildings)) {
      for (final b in state.buildings) {
        add(b.position.x, b.position.y);
      }
      _boxedBuildings = state.buildings;
      _buildingBox = x0 == null ? null : (minX: x0!, minY: y0!, maxX: x1!, maxY: y1!);
    } else if (_buildingBox case final kept?) {
      add(kept.minX, kept.minY);
      add(kept.maxX, kept.maxY);
    }
    if (global) {
      for (final u in state.units) {
        add(u.position.x, u.position.y);
      }
    }
    if (_count > 0) {
      add(minX, minY);
      add(maxX, maxY);
    }
    // An endless world round a map the player made: the whole map is there from the start.
    if (state.map.drawn?.frame case final own?) {
      add(own.minX, own.minY);
      add(own.maxX, own.maxY);
    }
    if (x0 == null) {
      box = _base = _limit = null;
      return;
    }
    int floorTo(int v) => (v / boxGrid).floor() * boxGrid;
    int ceilTo(int v) => (v / boxGrid).ceil() * boxGrid;
    final base = (minX: floorTo(x0! - boxMargin), minY: floorTo(y0! - boxMargin), maxX: ceilTo(x1! + boxMargin), maxY: ceilTo(y1! + boxMargin));
    _base = base;
    _spread();
  }

  /// The box and the limit from what is there and what was looked at: nothing that was shown is taken away again.
  void _spread() {
    const world = (minX: -worldEdge, minY: -worldEdge, maxX: worldEdge, maxY: worldEdge);
    box = _union(_base, _viewed)!;
    _limit = _union(world, box);
  }

  /// Whether the display shows the tile [p]: all of them without fog of war.
  bool shows(Position p) => showAll || contains(p);

  /// The extents the mini map and the overview frame: the box of the world
  /// without fog of war, else what was explored.
  int get frameMinX => showAll && box != null ? box!.minX : minX;
  int get frameMaxX => showAll && box != null ? box!.maxX : maxX;
  int get frameMinY => showAll && box != null ? box!.minY : minY;
  int get frameMaxY => showAll && box != null ? box!.maxY : maxY;

  /// The tiles the mini map and the overview draw: those of the box without fog
  /// of war (when there is one), else the explored ones.
  Iterable<Position> get shownTiles sync* {
    final b = box;
    if (!showAll || b == null) {
      yield* tiles;
      return;
    }
    for (var y = b.minY; y <= b.maxY; y++) {
      for (var x = b.minX; x <= b.maxX; x++) {
        yield Position(x: x, y: y);
      }
    }
  }

  /// The engine holds tiles from -16,383 to 16,383 on each axis (`TileMap`): a key for a tile of that range, and the block of it.
  static const int _offset = 16384, _side = 32768, _blocksPerSide = 1024;
  static int _key(int x, int y) => (x + _offset) * _side + (y + _offset);

  /// The key of the place ([x], [y]) in the saved form of the explored area (see [toJson], [restore]).
  static int keyOf(int x, int y) => _key(x, y);
  static Position _position(int key) => Position(x: key ~/ _side - _offset, y: key % _side - _offset);
  static bool _inRange(int x, int y) => x.abs() < _offset && y.abs() < _offset;

  int get count => _count;

  /// What the borders on the map are masked by: the explored tiles, or nothing when the whole world is shown ([showAll], a game
  /// without fog of war).
  bool Function(int x, int y)? get mask => showAll ? null : containsAt;

  /// Changes whenever the answer of [mask] does.
  Object get maskStamp => (showAll, _count);

  bool contains(Position p) => containsAt(p.x, p.y);

  /// [contains] for a tile given by its numbers (the picture of the world asks for every pixel and allocates no [Position]).
  bool containsAt(int x, int y) {
    if (!_inRange(x, y)) return false;
    final block = _blocks[((x + _offset) >> 5) * _blocksPerSide + ((y + _offset) >> 5)];
    return block != null && (block[(y + _offset) & 31] & (1 << ((x + _offset) & 31))) != 0;
  }

  /// The tiles seen, block by block (not in the order they were seen).
  Iterable<Position> get tiles sync* {
    for (final entry in _blocks.entries) {
      final x0 = (entry.key ~/ _blocksPerSide) * 32 - _offset, y0 = (entry.key % _blocksPerSide) * 32 - _offset;
      final words = entry.value;
      for (var row = 0; row < 32; row++) {
        final word = words[row];
        if (word == 0) continue;
        for (var bit = 0; bit < 32; bit++) {
          if ((word & (1 << bit)) != 0) yield Position(x: x0 + bit, y: y0 + row);
        }
      }
    }
  }

  /// Marks the tile as seen; whether it was new.
  bool _mark(int x, int y) {
    if (!_inRange(x, y)) return false;
    final block = _blocks[((x + _offset) >> 5) * _blocksPerSide + ((y + _offset) >> 5)] ??=
        Uint32List(32);
    final row = (y + _offset) & 31, bit = 1 << ((x + _offset) & 31);
    if ((block[row] & bit) != 0) return false;
    block[row] |= bit;
    _count++;
    return true;
  }

  /// The lists [see] has looked through, and for whom. A state's lists are replaced, never changed, so the same list again
  /// holds nothing new.
  List<Building>? _buildingsSeen;
  List<Unit>? _unitsSeen;
  String? _seenFor;

  void clear() {
    _buildingsSeen = null;
    _unitsSeen = null;
    _seenFor = null;
    _blocks.clear();
    _count = 0;
    _anchors.clear();
    minX = maxX = minY = maxY = 0;
    box = _base = _viewed = _limit = null;
    view = const [];
  }

  /// A place seen with a reach of its own (what a scouting flight uncovered) is kept as its key plus [_reach] times
  /// that reach; the keys themselves are all below it.
  static const int _reach = _side * _side;

  void _from(Position p, [int? within]) {
    final reach = within ?? radius;
    if (!_anchors.add(_key(p.x, p.y) + (within == null ? 0 : within * _reach))) return;
    for (var dx = -reach; dx <= reach; dx++) {
      final room = reach - dx.abs();
      for (var dy = -room; dy <= room; dy++) {
        final x = p.x + dx, y = p.y + dy;
        if (!_inRange(x, y)) continue;
        if (_count == 0) {
          minX = maxX = x;
          minY = maxY = y;
        }
        _mark(x, y);
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }

  /// Adds what [player] sees from where its buildings and units stand now. It is asked after every order, so the
  /// thousands of buildings are not looked through again while only units have moved.
  void see(GameState state, String player) {
    final samePlayer = player == _seenFor;
    // What stands at the same place of the list as last time, the very same object, was seen from then: after a move
    // that is all but one of thousands.
    if (!samePlayer || !identical(state.buildings, _buildingsSeen)) {
      final all = state.buildings, before = samePlayer ? _buildingsSeen : null;
      final same = before?.length ?? 0;
      for (var i = 0; i < all.length; i++) {
        final b = all[i];
        if (i < same && identical(before![i], b)) continue;
        if (b.ownerID == player) _from(b.position);
      }
    }
    // (patrolling aircraft see from the centre of their patrol)
    final units = AirPatrols.deployed(state).units;
    if (!samePlayer || !identical(units, _unitsSeen)) {
      final all = units, before = samePlayer ? _unitsSeen : null;
      final same = before?.length ?? 0;
      for (var i = 0; i < all.length; i++) {
        final u = all[i];
        if (i < same && identical(before![i], u)) continue;
        if (u.ownerID == player) _from(u.position);
      }
    }
    for (final r in state.reveals) {
      if (r.playerId == player) _from(r.centre, r.radius);
    }
    _buildingsSeen = state.buildings;
    _unitsSeen = units;
    _seenFor = player;
  }

  /// What has been seen, as the places it was seen from (small enough to save).
  List<int> toJson() => _anchors.toList();

  /// Takes the places saved by [toJson] and sees from them again.
  void restore(List<int> anchors) {
    for (final key in anchors) {
      final reach = key ~/ _reach;
      _from(_position(key % _reach), reach == 0 ? null : reach);
    }
  }
}
