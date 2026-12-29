import 'dart:math';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:game_world/game_world.dart';

import '../game_rng.dart';
import '../resource/resource.dart';
import 'position.dart';
import 'tile.dart';

/// A saved map whose terrain was made by a generator that is not part of the game any more (the "Classic" world). Its
/// terrain cannot be made again from the seed, so loading it would put the saved game on a completely different map.
class UnsupportedWorldException implements Exception {
  /// The `style` the saved map names.
  final String style;

  const UnsupportedWorldException(this.style);

  @override
  String toString() => 'UnsupportedWorldException: the saved map uses the "$style" world, which no longer exists';
}

/// Immutable world map.
///
/// Terrain is a pure function of [seed] and position, so the map is infinite
/// and never needs to be stored. Everything that changes during play (a
/// building placed, a resource harvested) is kept as an override, and
/// [withTile] returns a new map instead of mutating this one. Copies of the
/// same game can therefore be changed independently (what-if planning, undo,
/// simulation).
class TileMap extends Equatable {
  /// World seed: the same seed yields the same map.
  final int seed;

  /// Tiles that differ from the generated terrain, by "x,y". A map made by
  /// [withTile] only notes the tile it changed: copying all changed tiles for
  /// every harvest was a large cost, and the full map is rarely asked for.
  final _Overrides _changes;
  Map<String, Tile> get _overrides => _changes.all;

  /// Memoised generated terrain outside the area of [_grid] (inside it the
  /// grid alone holds the tiles). It only caches the pure generator, so
  /// sharing it between copies with the same seed is safe.
  final Map<String, Tile> _generated;

  /// A map of the seed (a random one if none is given). [scenario] names a built-in fixed map
  /// ([europeScenario]) or loaded map instead of a generated world (a name that is not a map gives a
  /// generated one); the seed then only shapes the forests and resources on its land. The shim
  /// of the older code: new code says what it means with [TileMap.generated] or [TileMap.fixed].
  TileMap({int? seed, String? scenario})
      : this._(seed ?? GameRng.nextWorldSeed(), _Overrides(const {}), <String, Tile>{}, null, null, null, null, null, null,
            scenario != null && Maps.has(scenario) ? Maps.worldOf(scenario) : null,
            scenario != null && Maps.has(scenario) ? scenario : null);

  /// A generated world of the seed (a random one if none is given): the free game.
  TileMap.generated({int? seed})
      : this._(seed ?? GameRng.nextWorldSeed(), _Overrides(const {}), <String, Tile>{}, null, null, null, null, null, null);

  /// The fixed map [mapId] (see [Maps]); the seed only shapes the forests and resources on its
  /// land. Throws a [MapNotLoadedError] for a map that is not there.
  TileMap.fixed(String mapId, {int? seed})
      : this._(seed ?? GameRng.nextWorldSeed(), _Overrides(const {}), <String, Tile>{}, null, null, null, null, null, null,
            Maps.worldOf(mapId), mapId);

  /// The map a player made (see [DrawnMap]); the seed only shapes what no tile of the map says. It is saved whole with
  /// the game, so it needs no file and no registry.
  /// With [endless] the world goes on beyond the map as a generated one of the seed (see [DrawnWorld]).
  TileMap.drawn(DrawnMap drawn, {int? seed, bool endless = false}) : this._drawn(drawn, seed ?? GameRng.nextWorldSeed(), endless);

  TileMap._drawn(DrawnMap drawn, int seed, bool endless)
      : this._(seed, _Overrides(const {}), <String, Tile>{}, null, null, null, null, null, null,
            DrawnWorld(drawn, outsideSeed: endless ? seed : null), _drawnId(drawn, endless));

  /// The map id of a drawn map: what is cached by seed and map id must keep the endless world and the closed one apart.
  static String _drawnId(DrawnMap drawn, bool endless) => endless ? '${drawn.id}:endless' : drawn.id;

  /// The drawn map this is, or null for any other world.
  DrawnMap? get drawn => switch (_world) { DrawnWorld w => w.map, _ => null };

  /// The same map as it was made: the same seed and world, none of the changes of play. (What the
  /// terrain events use to work out the land of a game afresh.)
  TileMap pristine() =>
      TileMap._(seed, _Overrides(const {}), <String, Tile>{}, null, null, null, null, null, null, _world, mapId);

  /// The id of the fixed map this is (see [Maps]), or null for a generated world.
  final String? mapId;

  /// The name of the fixed map of Europe (see [mapId]).
  static const String europeScenario = Maps.europe;

  /// The same as [mapId]: the name the older code and the other developer's `ui_scene` know it by
  /// (kept as a contract; the engine and the new code say [mapId]).
  String? get scenario => mapId;

  /// The index in `europeNations` of the country the tile ([x], [y]) belongs to
  /// on the map of Europe, or -1 (sea, free land, or another kind of map). Interim, like the
  /// countries in `europeNations`: no display reads it any more (they ask the region layer and the factions); it goes with
  /// the interim Europe data when the map comes from a file (Phase M).
  int nationIndexAt(int x, int y) => _world.nationIndexAt(x, y);

  /// The terrain of the tile ([x], [y]) as the map of the world alone says it (water where it has the sea, a river or a lake,
  /// a mountain where its relief has one, else grass): no generated detail (forests, resources) and none of the changes of the
  /// game. For the picture of a world too large to ask every tile; null for a generated world, which has no map to read.
  TileType? mapTypeAt(int x, int y) {
    final world = _world;
    if (world.frame == null) return null;
    final ground = world.groundAt(x, y);
    if (ground != null) return _groundTile(Position(x: x, y: y), ground).type;
    final kind = world.kindAt(x, y);
    if (kind == WorldKind.sea || kind == WorldKind.river || kind == WorldKind.lake) return TileType.water;
    if (world.relief?.isMountain(x, y) ?? false) return TileType.mountain;
    return TileType.grass;
  }

  /// How many tiles this map has made so far (what asking every tile of a large world would cost in memory).
  int get madeTileCount => _grid.count + _generated.length;

  /// The extent of the world of a fixed map (null: a generated world, which has no end the display could frame).
  WorldFrame? get frame => _world.frame;

  /// Where the water (and on a fixed map the ground) comes from, shared by the copies of the map like the generated
  /// tiles.
  final WorldSource _world;

  /// The same tiles as [_generated] and [_overrides], keyed by one integer:
  /// building a string key for every look-up was the main cost of path
  /// searches. [_generatedByKey] is shared together with [_generated].
  final Map<int, Tile> _generatedByKey;

  TileMap._(this.seed, this._changes, this._generated,
      [Map<int, Tile>? generatedByKey, this._overridesGiven, _TileGrid? grid, _Step? at, this._older,
      this._previous, WorldSource? world, this.mapId])
      : _at = at ?? _Step.first(),
        _generatedByKey = generatedByKey ?? <int, Tile>{},
        _grid = grid ?? _TileGrid(),
        _world = world ?? WorldGen(seed);

  /// The tiles near the centre in arrays, shared together with [_generated].
  final _TileGrid _grid;

  /// [_overrides] keyed by integer, when the creator already had it.
  final _IntTiles? _overridesGiven;

  String _tileKey(Position position) => '${position.x},${position.y}';

  // Plain arithmetic (no bit operations) keeps the key exact on the web too.
  static const _keyLimit = 16384, _keySpan = 32768;
  static int _intKey(int x, int y) => (x + _keyLimit) * _keySpan + (y + _keyLimit);

  static bool _inKeyRange(int x, int y) => x.abs() < _keyLimit && y.abs() < _keyLimit;

  late final _IntTiles _overridesInt = _overridesGiven ?? _IntTiles(_TileTable.of(_overridesKeyed()));

  Map<int, Tile> _overridesKeyed() {
    final byKey = <int, Tile>{};
    for (final e in _overrides.entries) {
      final comma = e.key.indexOf(',');
      final x = int.parse(e.key.substring(0, comma));
      final y = int.parse(e.key.substring(comma + 1));
      if (_inKeyRange(x, y)) byKey[_intKey(x, y)] = e.value;
      _grid.markOverridden(x, y);
    }
    return byKey;
  }

  /// Whether a position is on the map: within 1,000 tiles of the origin, or inside the frame of a
  /// fixed world (which may be wider; the frame widens the area, it never narrows it).
  bool isValidPosition(Position position) {
    const maxSize = 1000;
    if (position.x.abs() <= maxSize && position.y.abs() <= maxSize) return true;
    return _world.frame?.contains(position.x, position.y) ?? false;
  }

  Tile getTile(Position position) => getTileAt(position.x, position.y, position);

  /// The tile at ([x], [y]); [position] may be passed if the caller has one.
  Tile getTileAt(int x, int y, [Position? position]) {
    if (_TileGrid.covers(x, y)) {
      final overrides = _overridesInt;
      final grid = _grid;
      final at = _TileGrid.flagAt(x, y);
      if (grid._flags[at] & _TileGrid.overridden != 0) {
        final over = overrides.at(_intKey(x, y), x, y);
        if (over != null) return over;
      }
      final chunk = _TileGrid.chunkOf(x, y), slot = _TileGrid.slotOf(x, y);
      final tiles = grid._tiles[chunk];
      final known = tiles == null ? null : tiles[slot];
      if (known != null) return known;
      final tile = _withFish(_generateTile(position ?? Position(x: x, y: y)));
      grid.put(chunk, slot, at, tile);
      return tile;
    }
    if (!_inKeyRange(x, y)) {
      return _lookUp(position ?? Position(x: x, y: y));
    }
    final k = _intKey(x, y);
    final over = _overridesInt.at(k, x, y);
    if (over != null) return over;
    final known = _generatedByKey[k];
    if (known != null) return known;
    final p = position ?? Position(x: x, y: y);
    final key = _tileKey(p);
    return _generatedByKey[k] = (_generated[key] ??= _withFish(_generateTile(p)));
  }

  /// Whether the tile at ([x], [y]) is walkable: the same as
  /// `getTileAt(x, y).isWalkable`, read from a table of bytes kept per chunk of
  /// the generated tiles instead of the tiles themselves.
  @pragma('vm:prefer-inline')
  bool isWalkableAt(int x, int y) {
    if (_TileGrid.covers(x, y)) {
      // The overrides are set up first (that marks the tiles they change).
      final overrides = _overridesInt;
      final flags = _grid._flags[_TileGrid.flagAt(x, y)];
      if (flags & _TileGrid.overridden != 0) {
        final over = overrides.at(_intKey(x, y), x, y);
        if (over != null) return over.isWalkable;
      }
      final known = flags & _TileGrid.walkState;
      if (known != 0) return known == 1;
    }
    return getTileAt(x, y).isWalkable;
  }

  /// The terrain of the tile ([x], [y]), the same as `getTileAt(x, y).type`, without keeping the tile: for a display that looks at
  /// far more tiles than a game ever touches (the whole of a large world at once). Nothing is added to the map.
  TileType terrainAt(int x, int y) {
    if (!_inKeyRange(x, y)) {
      final key = _tileKey(Position(x: x, y: y));
      return (_overrides[key] ?? _generated[key])?.type ?? _generateTile(Position(x: x, y: y)).type;
    }
    final k = _intKey(x, y);
    final over = _overridesInt.at(k, x, y);
    if (over != null) return over.type;
    Tile? known;
    if (_TileGrid.covers(x, y)) {
      final chunk = _grid._tiles[_TileGrid.chunkOf(x, y)];
      known = chunk == null ? null : chunk[_TileGrid.slotOf(x, y)];
    } else {
      known = _generatedByKey[k];
    }
    return known?.type ?? _generateTile(Position(x: x, y: y)).type;
  }

  Tile _lookUp(Position position) {
    final key = _tileKey(position);
    return _overrides[key] ?? (_generated[key] ??= _withFish(_generateTile(position)));
  }

  /// Returns a new map with [tile] replacing the tile at its position.
  TileMap withTile(Tile tile) {
    final x = tile.position.x, y = tile.position.y;
    final inRange = _inKeyRange(x, y);
    final key = _tileKey(tile.position);
    // What this map has changed there, for the history (null: the generated tile).
    final before = inRange ? _overridesInt.at(_intKey(x, y), x, y) : _overrides[key];
    // A full chunk of the history becomes the older one, and what was older is let go.
    final full = _at.length >= _historyChunk;
    final next = TileMap._(
      seed,
      _changes.withTile(key, tile),
      _generated,
      _generatedByKey,
      inRange ? _overridesInt.withTile(_intKey(x, y), x, y, tile) : _overridesInt,
      _grid,
      _Step(full ? null : _at, x, y, before, tile),
      full ? _at : _older,
      WeakReference(this),
      _world,
      mapId,
    );
    _grid.markOverridden(x, y);
    return next;
  }

  /// Returns a new map with all of [tiles] in place of the tiles at their
  /// positions, made once instead of one [withTile] after the other (a flood
  /// changes hundreds of tiles). Like [withTile] it never changes this map.
  /// The new map does not say where it came from ([madeFrom] is null), so the
  /// path search, which takes a shortcut for a map that differs from an older
  /// one by a single tile, never takes it for this one.
  TileMap withTiles(Iterable<Tile> tiles) {
    final list = tiles.toList();
    if (list.isEmpty) return this;
    final all = Map<String, Tile>.of(_overrides);
    for (final t in list) {
      all[_tileKey(t.position)] = t;
      _grid.markOverridden(t.position.x, t.position.y);
    }
    return TileMap._(
      seed,
      _Overrides(Map.unmodifiable(all)),
      _generated,
      _generatedByKey,
      null,
      _grid,
      null,
      null,
      null,
      _world,
      mapId,
    );
  }

  /// What the water layer of the map says about ([x], [y]): one of the
  /// [WorldKind]s. It is the generated world, whatever has been changed since.
  int waterKindAt(int x, int y) => _world.kindAt(x, y);

  /// The map [map] was made from with [withTile], and the tile it changed
  /// (every other tile is the same), or null: also when nothing else holds that
  /// map any more, so that nobody could compare it with anything.
  static (TileMap, int, int)? madeFrom(TileMap map) {
    final previous = map._previous?.target;
    return previous == null ? null : (previous, map._at.x, map._at.y);
  }

  /// The map this one was made from (see [madeFrom]). Weak: a strong reference
  /// kept every earlier map of a game, with its tables, alive.
  final WeakReference<TileMap>? _previous;

  /// The history of [sameBy] and [sameLand]: the change that made this map,
  /// with those before it in the same chunk of at most [_historyChunk] changes,
  /// and the chunk before that ([_older], whose own predecessor is not kept).
  /// The steps hold no map, so earlier maps can be collected; they are never
  /// changed, so maps made from the same map share them.
  final _Step _at;
  final _Step? _older;

  /// At least as many as the steps [sameBy] and [sameLand] walk, so that two
  /// chunks always reach that far back.
  static const int _historyChunk = maxHistorySteps;

  /// The most changes [sameBy] and [sameLand] can look back over.
  static const int maxHistorySteps = 400;

  /// How many changes [map] still remembers (bounded however long the game
  /// runs; for tests of that bound).
  static int historyLength(TileMap map) => map._at.length + (map._older?.length ?? 0);

  /// Whether [now] can be walked on exactly where [old] can: [now] is [old], or
  /// was made from it by [withTile] (at most [maxSteps] times), and none of the
  /// tiles changed on the way differs in [Tile.isWalkable]. False when that
  /// cannot be told (another way of making the map, or too many steps).
  static bool sameLand(TileMap old, TileMap now, {int maxSteps = maxHistorySteps}) =>
      identical(old, now) || _sameChain(old, now, _walkable, maxSteps);

  static bool _walkable(Tile tile) => tile.isWalkable;

  /// Whether [a] and [b] agree on [of] for every tile: one is the other, or was
  /// made from it by [withTile] (at most [maxSteps] times), and none of the
  /// tiles changed on the way differs in [of]. False when that cannot be told
  /// (another way of making the map, or too many steps).
  static bool sameBy(TileMap a, TileMap b, bool Function(Tile) of, {int maxSteps = maxHistorySteps}) =>
      identical(a, b) || _sameChain(a, b, of, maxSteps) || _sameChain(b, a, of, maxSteps);

  static bool _sameChain(TileMap old, TileMap now, bool Function(Tile) of, int maxSteps) {
    assert(maxSteps <= maxHistorySteps);
    final target = old._at;
    var step = now._at;
    var older = now._older;
    for (var steps = 0; !identical(step, target); steps++) {
      // The first step of a map made another way: no earlier one.
      if (step.length == 0 || steps >= maxSteps) return false;
      // Every map of a history shares the generated tiles of [now].
      final was = step.before ?? now._generatedAt(step.x, step.y);
      if (of(step.after!) != of(was)) return false;
      var earlier = step.previous;
      if (earlier == null) {
        earlier = older;
        older = null;
        if (earlier == null) return false;
      }
      step = earlier;
    }
    return true;
  }

  /// The generated tile at ([x], [y]), whatever has been changed since.
  Tile _generatedAt(int x, int y) {
    final position = Position(x: x, y: y);
    if (!_TileGrid.covers(x, y)) return _generated[_tileKey(position)] ??= _withFish(_generateTile(position));
    final chunk = _TileGrid.chunkOf(x, y), slot = _TileGrid.slotOf(x, y);
    final known = _grid._tiles[chunk]?[slot];
    if (known != null) return known;
    final tile = _withFish(_generateTile(position));
    _grid.put(chunk, slot, _TileGrid.flagAt(x, y), tile);
    return tile;
  }

  /// Tiles that differ from the generated terrain.
  Iterable<Tile> get changedTiles => _overrides.values;

  /// Pre-generates an area. Optional: only warms the cache for rendering.
  void ensureAreaExists(int minX, int minY, int maxX, int maxY) {
    for (int y = minY; y <= maxY; y++) {
      for (int x = minX; x <= maxX; x++) {
        getTile(Position(x: x, y: y));
      }
    }
  }

  /// Some water tiles hold fish (food for fishing boats), decided from the
  /// seed and the position like everything else on the map.
  Tile _withFish(Tile tile) {
    // A world that says its ground exactly gets no random fish.
    if (tile.type != TileType.water || tile.resourceType != null || _world.groundAt(tile.position.x, tile.position.y) != null) return tile;
    final r = Random(_cellSeed(tile.position.x, tile.position.y) ^ 0x4F15);
    if (r.nextInt(100) >= 8) return tile;
    // Not in a river or a creek: only where the water is wide (a sea or a lake).
    if (_waterNeighbours(tile.position.x, tile.position.y) < openWaterNeighbours) return tile;
    return tile.copyWith(resourceType: ResourceType.food, resourceAmount: 60 + r.nextInt(60));
  }

  /// A water tile with at least this many of its 8 neighbours water too is open
  /// water (sea or lake), as opposed to a river of one or two tiles.
  static const int openWaterNeighbours = 5;

  /// How many of the 8 tiles around ([x], [y]) are water in the generated world.
  int _waterNeighbours(int x, int y) {
    final world = _world;
    var n = 0;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        final k = world.kindAt(x + dx, y + dy);
        if (k == WorldKind.sea || k == WorldKind.river || k == WorldKind.lake) n++;
      }
    }
    return n;
  }

  /// Whether ([x], [y]) is water that boats and harbours treat as open water:
  /// a sea or a lake, not a river of one or two tiles (where the water is too
  /// narrow to build a harbour).
  bool isOpenWater(int x, int y) {
    // The overrides are set up first (that marks the tiles they change).
    _overridesInt;
    if (!_isWaterAt(x, y)) return false;
    var n = 0;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if ((dx != 0 || dy != 0) && _isWaterAt(x + dx, y + dy)) n++;
      }
    }
    return n >= openWaterNeighbours;
  }

  /// Whether the tile at ([x], [y]) is water (without making the tile object where that can be told without it).
  bool isWater(int x, int y) {
    // The overrides are set up first (that marks the tiles they change).
    _overridesInt;
    return _isWaterAt(x, y);
  }

  /// `getTileAt(x, y).type == TileType.water`, read from the byte of a generated tile no map changes. The overrides
  /// must be set up.
  bool _isWaterAt(int x, int y) {
    if (_TileGrid.covers(x, y)) {
      final flags = _grid._flags[_TileGrid.flagAt(x, y)];
      if (flags & _TileGrid.overridden == 0 && flags & _TileGrid.walkState != 0) return flags & _TileGrid.water != 0;
    }
    return getTileAt(x, y).type == TileType.water;
  }

  int _cellSeed(int x, int y) =>
      ((x * 73856093) ^ (y * 19349663) ^ ((seed % 65521) * 83492791)) & 0x7fffffff;

  /// The tile of the generator, and on a fixed map with a relief (Europe) the real mountain ranges instead
  /// of its own: a mountain on the real range (a mountain without iron cannot be walked; three in ten hold
  /// iron, which leaves passes), none elsewhere.
  Tile _generateTile(Position position) {
    final ground = _world.groundAt(position.x, position.y);
    if (ground != null) return _groundTile(position, ground);
    final tile = _generateBaseTile(position);
    final relief = _world.relief;
    if (relief == null || tile.type == TileType.water) return tile;
    if (relief.isMountain(position.x, position.y)) {
      final r = Random(_cellSeed(position.x, position.y) ^ 0x5A17);
      return r.nextDouble() < 0.3
          ? Tile(position: position, type: TileType.mountain, resourceType: ResourceType.iron, resourceAmount: r.nextInt(30) + 20)
          : Tile(position: position, type: TileType.mountain);
    }
    if (tile.type == TileType.mountain) return Tile(position: position, type: TileType.grass);
    return tile;
  }

  static Tile _groundTile(Position position, GroundKind ground) {
    Tile of(TileType type, [ResourceType? resource, int amount = 0]) =>
        Tile(position: position, type: type, resourceType: resource, resourceAmount: amount);
    return switch (ground) {
      GroundKind.grass => of(TileType.grass),
      GroundKind.water => of(TileType.water),
      GroundKind.mountain => of(TileType.mountain),
      GroundKind.iron => of(TileType.mountain, ResourceType.iron, 60),
      GroundKind.forest => of(TileType.forest, ResourceType.wood, 60),
      GroundKind.stone => of(TileType.grass, ResourceType.stone, 40),
      GroundKind.food => of(TileType.grass, ResourceType.food, 60),
      GroundKind.fish => of(TileType.water, ResourceType.food, 60),
    };
  }

  Tile _generateBaseTile(Position position) {
    // The water of the world first (seas, rivers, lakes, fords); the rest of the
    // terrain (mountains, forests, grass, resources) has no water of its own.
    final kind = _world.kindAt(position.x, position.y);
    if (kind == WorldKind.sea || kind == WorldKind.river || kind == WorldKind.lake) {
      return Tile(position: position, type: TileType.water);
    }
    if (kind == WorldKind.ford) return Tile(position: position, type: TileType.grass);
    // Per-tile randomness derived from seed + position, so generation is reproducible.
    final rnd = Random(_cellSeed(position.x, position.y));
    // Enhanced procedural generation
    final perlin = _simplifiedNoise(position.x, position.y, rnd);
    
    TileType type;
    ResourceType? resourceType;
    int resourceAmount = 0;
    
    // Generate feature seeds based on position chunks
    // This ensures features appear in specific areas of the map consistently
    final chunkX = (position.x / 15).floor();
    final chunkY = (position.y / 15).floor();
    
    // Use chunk as seed for random features
    final chunkSeed = chunkX * 1000 + chunkY;
    final featureRandom = Random(chunkSeed * 31 + (seed % 65521));
    
    // The two blocks below place nothing: they were the ponds and rivers of the first generator. Their random draws
    // stay, because what follows draws from the same two streams, and a seed must keep giving the same map (a save
    // only holds the seed and the changed tiles).
    if (featureRandom.nextInt(100) < 15) {
      featureRandom.nextInt(15);
      featureRandom.nextInt(15);
      featureRandom.nextInt(5);
    }
    if (position.x * position.y % 100 < 3 && (position.x % 50 == 0 || position.y % 40 == 0)) {
      rnd.nextInt(3);
    }
    
    // Create mountain ranges
    if (featureRandom.nextInt(100) < 10) {  // 10% chance for a mountain range
      final mountainX = chunkX * 15 + featureRandom.nextInt(15);
      final mountainY = chunkY * 15 + featureRandom.nextInt(15);
      final rangeSize = featureRandom.nextInt(4) + 2;  // 2-5 tiles wide
      
      if (_isPartOfFeature(position.x, position.y, mountainX, mountainY, rangeSize)) {
        // Mountain range with potential resources
        if (featureRandom.nextDouble() < 0.4) {
          resourceType = ResourceType.iron;
          resourceAmount = rnd.nextInt(30) + 20;
        }
        return Tile(
          position: position,
          type: TileType.mountain,
          resourceType: resourceType,
          resourceAmount: resourceAmount,
        );
      }
    }
    
    // Create forest clusters
    if (featureRandom.nextInt(100) < 25) {  // 25% chance for a forest cluster
      final forestX = chunkX * 15 + featureRandom.nextInt(15);
      final forestY = chunkY * 15 + featureRandom.nextInt(15);
      final forestSize = featureRandom.nextInt(6) + 4;  // 4-9 tiles wide
      
      if (_isPartOfFeature(position.x, position.y, forestX, forestY, forestSize)) {
        // Dense forest with potential wood resources
        if (featureRandom.nextDouble() < 0.7) {
          resourceType = ResourceType.wood;
          resourceAmount = rnd.nextInt(40) + 10;
        }
        return Tile(
          position: position,
          type: TileType.forest,
          resourceType: resourceType,
          resourceAmount: resourceAmount,
        );
      }
    }
    
    // Base terrain using perlin noise
    if (perlin > 0.85) {
      type = TileType.mountain;
      
      // Mountains have a chance of iron
      if (rnd.nextDouble() < 0.3) {
        resourceType = ResourceType.iron;
        resourceAmount = rnd.nextInt(30) + 20;
      }
    } else if (perlin > 0.65 && perlin <= 0.85) {
      type = TileType.forest;
      
      // Forests have wood resources
      if (rnd.nextDouble() < 0.7) {
        resourceType = ResourceType.wood;
        resourceAmount = rnd.nextInt(40) + 10;
      }
    } else {
      type = TileType.grass;
      
      // Grass has a chance of food or stone
      if (rnd.nextDouble() < 0.15) {
        // Slightly higher chance for stone to ensure mines can be built
        resourceType = rnd.nextDouble() > 0.4
            ? ResourceType.stone 
            : ResourceType.food;
        resourceAmount = rnd.nextInt(20) + 10;
      }
    }
    
    return Tile(
      position: position,
      type: type,
      resourceType: resourceType,
      resourceAmount: resourceAmount,
    );
  }

  // Determine if the position is part of a feature based on a seed point
  bool _isPartOfFeature(int x, int y, int seedX, int seedY, int size) {
    final distance = sqrt(pow(x - seedX, 2) + pow(y - seedY, 2));
    return distance <= size;
  }
  
  double _simplifiedNoise(int x, int y, Random rnd) {
    // More varied noise function combining multiple frequencies
    double value = sin(x * 0.1) * cos(y * 0.1);  // Base frequency
    value += sin(x * 0.05) * cos(y * 0.05) * 0.5;  // Lower frequency
    value += sin(x * 0.2) * cos(y * 0.2) * 0.25;   // Higher frequency
    
    // Add some randomness based on position
    final hash = (x * 13 + y * 7) % 100;
    value += rnd.nextDouble() * 0.2 * (hash / 100);
    
    return (value + 1.2) / 2.4;  // Normalize to 0-1 range
  }

  List<Tile> getVisibleTiles(Position center, int radius) {
    final List<Tile> visibleTiles = [];
    for (int y = center.y - radius; y <= center.y + radius; y++) {
      for (int x = center.x - radius; x <= center.x + radius; x++) {
        visibleTiles.add(getTile(Position(x: x, y: y)));
      }
    }
    return visibleTiles;
  }

  Map<String, dynamic> toJson() => {
        'seed': seed,
        if (mapId != null) 'scenario': mapId,
        if (drawn != null) 'drawn': drawn!.toJson(),
        if (_world case DrawnWorld(endless: true)) 'endless': true,
        'overrides': {
          for (final e in _overrides.entries) e.key: e.value.toJson(),
        },
      };

  /// The id of the fixed map a saved map names (the key is `scenario` in the saves, `mapId` is read too), or null.
  static String? mapIdOfJson(Map<String, dynamic>? json) => (json?['mapId'] ?? json?['scenario']) as String?;

  /// Whether a saved map names a world that cannot be made any more (the removed "Classic" one). A map without a `style`
  /// entry (every map that is written today) is the realistic one.
  static bool isRemovedWorld(Map<String, dynamic> json) => json['style'] != null && json['style'] != 'realistic';

  /// Throws an [UnsupportedWorldException] for a map of the removed "Classic" world (see [isRemovedWorld]).
  factory TileMap.fromJson(Map<String, dynamic> json) {
    if (isRemovedWorld(json)) throw UnsupportedWorldException('${json['style']}');
    final seed = (json['seed'] as int?) ?? 0;
    // Old saves stored every generated tile under 'tiles'; treat them as overrides.
    final raw = (json['overrides'] ?? json['tiles'] ?? const {}) as Map<String, dynamic>;
    // The id of the fixed map (the key is still `scenario`, as in the saves; `mapId` is read too).
    final mapId = mapIdOfJson(json);
    // A drawn map is in the save itself and is never looked up by its id (an id without the map fails in [Maps.worldOf]).
    final drawn = json.containsKey('drawn') ? DrawnMap.fromJson(json['drawn']) : null;
    final endless = json['endless'] == true;
    if (drawn != null && mapId != _drawnId(drawn, endless)) {
      throw MapFormatError('the save names the map $mapId but holds the map ${_drawnId(drawn, endless)}');
    }
    return TileMap._(
      seed,
      _Overrides(Map.unmodifiable({
        for (final e in raw.entries) e.key: Tile.fromJson(e.value as Map<String, dynamic>),
      })),
      <String, Tile>{},
      null,
      null,
      null,
      null,
      null,
      null,
      drawn != null ? DrawnWorld(drawn, outsideSeed: endless ? seed : null) : (mapId == null ? null : Maps.worldOf(mapId)),
      mapId,
    );
  }

  @override
  List<Object?> get props => [seed, mapId, _overrides];
}

/// One change in the history of a map: the tile at ([x], [y]) went from
/// [before] (null: the generated one) to [after]. The first step of a map that
/// was not made by [TileMap.withTile] has [length] 0 and changes nothing.
final class _Step {
  /// The step before this one in the same chunk, or null.
  final _Step? previous;
  final int x, y;
  final Tile? before, after;

  /// The number of changes in the chunk up to and including this one.
  final int length;

  _Step(this.previous, this.x, this.y, this.before, Tile this.after) : length = (previous?.length ?? 0) + 1;

  _Step.first()
      : previous = null,
        x = 0,
        y = 0,
        before = null,
        after = null,
        length = 0;
}

/// The changed tiles keyed by integer: a map, and the tiles changed since it
/// was made (the newest last), which are merged into a new map every four
/// changes instead of the map being copied for every change.
final class _IntTiles {
  final _TileTable _base;
  final List<int> _keys;
  final List<Tile> _tiles;

  _IntTiles(this._base, [List<int>? keys, List<Tile>? tiles])
      : _keys = keys ?? <int>[],
        _tiles = tiles ?? <Tile>[];

  /// The tile at key [k] (of ([x], [y])), or null.
  Tile? at(int k, int x, int y) {
    final keys = _keys;
    for (var i = keys.length - 1; i >= 0; i--) {
      if (keys[i] == k) return _tiles[i];
    }
    return _base.at(k, x, y);
  }

  /// These tiles with [tile] at [k] (of ([x], [y])).
  _IntTiles withTile(int k, int x, int y, Tile tile) {
    if (_keys.length < 4) return _IntTiles(_base, [..._keys, k], [..._tiles, tile]);
    final all = _base.copy(_keys.length + 1);
    for (var i = 0; i < _keys.length; i++) {
      all.putKey(_keys[i], _tiles[i]);
    }
    all.put(k, x, y, tile);
    return _IntTiles(all);
  }
}

/// Tiles by integer key in a table with open addressing: the slot comes from
/// the tile's coordinates (plain arithmetic, exact on the web too), and
/// slots are tried one after another from there. At most half the slots are
/// used. A look-up in a hash map was a good part of asking for a changed tile.
///
/// The slots are kept in chunks, which a copy shares until it writes to one:
/// copying two lists of all slots for every few changes was the largest source
/// of garbage in a long game. A key (at most 2^30) fits an [Int32List].
final class _TileTable {
  static const _chunkBits = 8, _chunkSize = 1 << _chunkBits, _chunkMask = _chunkSize - 1;

  /// The number of slots, a power of two; a table of less than a chunk has one
  /// shorter chunk.
  int _cap;
  List<Int32List> _keys;
  List<List<Tile?>> _tiles;

  /// 1 for each chunk this table made and may write to.
  Uint8List _owned;
  int _count;

  _TileTable._(this._cap, this._keys, this._tiles, this._owned, this._count);

  /// An empty table of [cap] slots.
  factory _TileTable._empty(int cap) {
    final size = cap < _chunkSize ? cap : _chunkSize;
    final chunks = cap ~/ size;
    return _TileTable._(
      cap,
      List.generate(chunks, (_) => Int32List(size)..fillRange(0, size, -1), growable: false),
      List.generate(chunks, (_) => List<Tile?>.filled(size, null), growable: false),
      Uint8List(chunks)..fillRange(0, chunks, 1),
      0,
    );
  }

  factory _TileTable.of(Map<int, Tile> byKey) {
    var cap = 16;
    while (cap < 2 * byKey.length + 2) {
      cap *= 2;
    }
    final table = _TileTable._empty(cap);
    for (final e in byKey.entries) {
      table.putKey(e.key, e.value);
    }
    return table;
  }

  static int _slot(int x, int y, int cap) =>
      ((x + TileMap._keyLimit) * 92821 + (y + TileMap._keyLimit)) % cap;

  Tile? at(int k, int x, int y) {
    final keys = _keys, cap = _cap;
    var i = _slot(x, y, cap);
    while (true) {
      final kk = keys[i >> _chunkBits][i & _chunkMask];
      if (kk == k) return _tiles[i >> _chunkBits][i & _chunkMask];
      if (kk == -1) return null;
      i = i + 1 == cap ? 0 : i + 1;
    }
  }

  /// Puts [tile] at [k] (of ([x], [y])), in place: only for a table made
  /// for that (see [copy]).
  void put(int k, int x, int y, Tile tile) {
    if (2 * (_count + 1) > _cap) _grow();
    final cap = _cap;
    var i = _slot(x, y, cap);
    while (true) {
      final chunk = i >> _chunkBits, slot = i & _chunkMask;
      final kk = _keys[chunk][slot];
      if (kk == k || kk == -1) {
        if (_owned[chunk] == 0) _own(chunk);
        _keys[chunk][slot] = k;
        _tiles[chunk][slot] = tile;
        if (kk == -1) _count++;
        return;
      }
      i = i + 1 == cap ? 0 : i + 1;
    }
  }

  /// Takes a copy of a chunk shared with the table this one was copied from.
  void _own(int chunk) {
    _keys[chunk] = Int32List.fromList(_keys[chunk]);
    _tiles[chunk] = List<Tile?>.of(_tiles[chunk], growable: false);
    _owned[chunk] = 1;
  }

  void _grow() => _become(_rebuilt(_cap * 2));

  /// A new table of [cap] slots with the same tiles.
  _TileTable _rebuilt(int cap) {
    final out = _TileTable._empty(cap);
    for (var c = 0; c < _keys.length; c++) {
      final keys = _keys[c];
      for (var i = 0; i < keys.length; i++) {
        if (keys[i] != -1) out.putKey(keys[i], _tiles[c][i]!);
      }
    }
    return out;
  }

  void _become(_TileTable other) {
    _cap = other._cap;
    _keys = other._keys;
    _tiles = other._tiles;
    _owned = other._owned;
    _count = other._count;
  }

  /// [put] with the coordinates worked out from the key.
  void putKey(int k, Tile tile) =>
      put(k, k ~/ TileMap._keySpan - TileMap._keyLimit, k % TileMap._keySpan - TileMap._keyLimit, tile);

  /// A copy with room for [more] tiles.
  _TileTable copy(int more) {
    if (2 * (_count + more) > _cap) return _rebuilt(_cap);
    return _TileTable._(_cap, List<Int32List>.of(_keys, growable: false), List<List<Tile?>>.of(_tiles, growable: false),
        Uint8List(_keys.length), _count);
  }
}

/// Generated tiles of the area around the centre, in arrays of 64 x 64 tiles
/// created when first needed, and which of those tiles any map sharing it has
/// changed: a map only looks for a change of its own where one was ever made.
/// Hash look-ups for every tile asked were a large part of path searches.
class _TileGrid {
  static const _half = 1024, _side = 64, _chunks = 2 * _half ~/ _side;

  final List<List<Tile?>?> _tiles = List.filled(_chunks * _chunks, null);

  /// One byte per tile of the covered area, in one array (a read from a list
  /// of arrays costs a call each). The two lowest bits ([walkState]) tell for
  /// a generated tile whether it is walkable (1), not (2), or not known yet
  /// (0), and [water] is set for a known one that is water; [overridden] is set
  /// for each tile some map changes.
  final Uint8List _flags = Uint8List(2 * _half * 2 * _half);

  static const walkState = 3, overridden = 4, water = 8;

  static bool covers(int x, int y) => x >= -_half && x < _half && y >= -_half && y < _half;

  // Only asked for tiles it [covers]: x + _half and y + _half are then
  // between 0 and 2047, where shifts and masks give the same as ~/ and %
  // (on the web too).
  static int chunkOf(int x, int y) => ((x + _half) >> 6) * _chunks + ((y + _half) >> 6);

  static int slotOf(int x, int y) => (((x + _half) & 63) << 6) + ((y + _half) & 63);

  /// The place of a tile in [_flags].
  static int flagAt(int x, int y) => ((x + _half) << 11) + (y + _half);

  /// How many tiles have been put into the grid.
  int count = 0;

  void put(int chunk, int slot, int flagAt, Tile tile) {
    count++;
    (_tiles[chunk] ??= List<Tile?>.filled(_side * _side, null))[slot] = tile;
    _flags[flagAt] =
        (_flags[flagAt] & overridden) | (tile.isWalkable ? 1 : 2) | (tile.type == TileType.water ? water : 0);
  }

  void markOverridden(int x, int y) {
    if (!covers(x, y)) return;
    _flags[flagAt(x, y)] |= overridden;
  }
}

/// The changed tiles of a map: either all of them, or those of an earlier map
/// plus the tiles changed since, worked out into one map when first asked.
class _Overrides {
  Map<String, Tile>? _all;
  Map<String, Tile>? _base;
  _Change? _since;

  _Overrides(Map<String, Tile> all) : _all = all;

  _Overrides._(this._base, this._since);

  _Overrides withTile(String key, Tile tile) {
    final all = _all;
    return all != null
        ? _Overrides._(all, _Change(key, tile, null))
        : _Overrides._(_base, _Change(key, tile, _since));
  }

  Map<String, Tile> get all {
    final known = _all;
    if (known != null) return known;
    final changes = <_Change>[];
    for (var c = _since; c != null; c = c.before) {
      changes.add(c);
    }
    // The same as copying the map with one tile more for every change in turn.
    final all = Map<String, Tile>.of(_base!);
    for (var i = changes.length - 1; i >= 0; i--) {
      all[changes[i].key] = changes[i].tile;
    }
    _base = null;
    _since = null;
    return _all = Map.unmodifiable(all);
  }
}

class _Change {
  final String key;
  final Tile tile;
  final _Change? before;

  const _Change(this.key, this.tile, this.before);
}
