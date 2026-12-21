import 'dart:typed_data';

import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/list_changes.dart';
import '../models/map/position.dart';
import 'city_area.dart';
import 'territory_source.dart';

/// Whose land a tile is: derived from the buildings and the map alone, never stored (concept ConceptBorder.md, ADR-001).
///
/// Every building is a source with a Manhattan radius (see [TerritorySource]; a wall only claims its own tile). Two layers answer
/// whose a tile is:
///  - the tiles of the buildings: a building's own tile belongs to its owner (an enclave when it lies in foreign land), the older
///    building on a shared tile ([ownerAt] and [sourceAt] look here first);
///  - the claims, the first of these steps that reaches a tile (what [claimSourceAt] answers, whatever stands on the tile):
///    1. the core of a city, as [CityArea] works it out;
///    2. the countryside of a city (its core radius plus [CityArea.countrysideReach]): the nearest city wins, the older on a tie;
///    3. fortresses and towers, oldest first;
///    4. mines, lumber camps, farms and harbours, oldest first;
///    5. otherwise nobody's.
/// The claims are diamonds that ignore terrain (water is claimed as far as land); only the cores depend on the map.
///
/// Kept per list of buildings: asking again for the same list, or for a list in which no source changed (a wall hit, a building
/// trained in), returns the very same instance, so that others can compare territories by identity.
final class Territory {
  Territory._(this.sources, this._tiles, this._claims, this.claimedTiles, this._area, this._basis);

  /// The sources, in the order of the building list (oldest first).
  final List<TerritorySource> sources;

  /// Tile -> index in [sources] of the building that stands on it.
  final _ClaimGrid _tiles;

  /// Tile -> index in [sources] of the source whose claim holds it (what a building on it would be built on).
  final _ClaimGrid _claims;

  /// How many tiles belong to somebody.
  final int claimedTiles;

  /// The land of the cities this territory was worked out with.
  final CityArea _area;

  /// A list of buildings this territory is known to match (the one it was made from, or a later one that matched it): the
  /// list [ListChanges] compares a new list with.
  List<Building> _basis;

  // ---- questions -------------------------------------------------------------

  /// The player whose land [p] is, or null.
  String? ownerAt(Position p) => ownerIdAt(p.x, p.y);

  /// The source whose land [p] is, or null: the building on the tile if there is one, else the source whose claim holds it.
  TerritorySource? sourceAt(Position p) {
    final i = _tiles.get(p.x, p.y);
    return i >= 0 ? sources[i] : claimSourceAt(p);
  }

  /// The source whose claim holds [p], or null, whatever stands on the tile: a wall inside a city core is on the land of the city.
  TerritorySource? claimSourceAt(Position p) {
    final i = _claims.get(p.x, p.y);
    return i < 0 ? null : sources[i];
  }

  /// [ownerAt] for a tile given by its numbers (the path finder asks it for thousands of tiles and allocates no [Position]).
  String? ownerIdAt(int x, int y) {
    final t = _tiles.get(x, y);
    if (t >= 0) return sources[t].ownerId;
    final c = _claims.get(x, y);
    return c < 0 ? null : sources[c].ownerId;
  }

  /// The player whose **building** stands on the tile ([x], [y]), or null when none does: the grid of building tiles that the territory keeps
  /// (what a covert move treats as closed land, 6.2.3 rule 1).
  String? buildingOwnerIdAt(int x, int y) {
    final t = _tiles.get(x, y);
    return t >= 0 ? sources[t].ownerId : null;
  }

  /// Whether [p] is land of [playerId].
  bool isOwn(String playerId, Position p) => ownerAt(p) == playerId;

  /// Calls [visit] with the tile and the owner of every tile that belongs to somebody (the order of the tiles is not specified).
  /// What the map layer draws its borders from.
  void forEachClaimed(void Function(int x, int y, String owner) visit) {
    // A building tile is its owner's whatever claim lies under it.
    _tiles.forEachCell((x, y, i) => visit(x, y, sources[i].ownerId));
    _claims.forEachCell((x, y, i) {
      if (_tiles.get(x, y) < 0) visit(x, y, sources[i].ownerId);
    });
  }

  /// The players that own a building, and so may own land (worked out once per territory).
  late final Set<String> owners = {for (final s in sources) s.ownerId};

  // ---- the territory of a state ---------------------------------------------------

  /// The territory of [state] (kept per list of buildings).
  static Territory of(GameState state) {
    final buildings = state.buildings;
    final area = CityArea.of(state);
    final kept = _kept[buildings];
    if (kept != null && CityArea.sameLand(kept._area, area)) return kept;
    // Most changes of the building list leave every source as it was (a wall hit, a building trained in): then the territory of
    // an earlier list is the territory of this one. With fog of war each player has its own list: those with the same sources
    // share a territory; lists with other sources are worked out and found again by identity (the Expando above). A ring of the
    // latest few, as [CityArea] keeps.
    Territory? found;
    var slot = -1;
    for (var n = 0; n < _ringSize && found == null; n++) {
      final s = (_ringLast - n + _ringSize) % _ringSize;
      final last = _ring[s];
      if (last == null) break;
      if (CityArea.sameLand(last._area, area) && last._matches(buildings)) {
        found = last;
        slot = s;
      }
    }
    final territory = found ?? _build(buildings, area);
    _ringLast = found != null ? slot : (_ringLast + 1) % _ringSize;
    _ring[_ringLast] = territory;
    _kept[buildings] = territory;
    return territory;
  }

  static final Expando<Territory> _kept = Expando();
  static const _ringSize = 8;
  static final List<Territory?> _ring = List.filled(_ringSize, null);
  static int _ringLast = 0;

  /// Forgets the territories kept in the ring (for tests that look at identities; [Expando] entries go with their lists).
  static void clearCache() {
    _ring.fillRange(0, _ringSize, null);
    _ringLast = 0;
  }

  /// The territory of [state], worked out afresh (what [of] must always equal).
  static Territory uncached(GameState state) => _build(state.buildings, CityArea.of(state));

  /// Works the territory of [buildings] out, with the cores of [area].
  static Territory _build(List<Building> buildings, CityArea area) {
    final sources = [for (var i = 0; i < buildings.length; i++) TerritorySource.of(buildings[i])];
    final claims = _ClaimGrid.around(sources);
    // 1. The cores of the cities (the k-th city source is the k-th city of the area: both follow the building list).
    var k = 0;
    for (var i = 0; i < sources.length; i++) {
      if (sources[i].tier != SourceTier.city) continue;
      assert(area.cities[k].id == sources[i].id, 'the cities of the area and the city sources are in different order');
      for (final p in area.coreAt(k++)) {
        claims.putIfAbsent(p.x, p.y, i);
      }
    }
    // 2. The countryside of the cities: the nearest city wins, the older (the lower index) on a tie.
    for (var i = 0; i < sources.length; i++) {
      if (sources[i].tier == SourceTier.city) _diamond(sources[i], (x, y, d) => claims.offerCountryside(x, y, d, i));
    }
    claims.settleCountryside();
    // 3. and 4. Fortresses and towers, then outposts and harbours: each claims the tiles of its diamond that are not yet taken.
    for (final tier in const [SourceTier.fortification, SourceTier.outpost]) {
      for (var i = 0; i < sources.length; i++) {
        if (sources[i].tier == tier) _diamond(sources[i], (x, y, _) => claims.putIfAbsent(x, y, i));
      }
    }
    // The tile a building stands on is its owner's whatever the claims say; it adds to the count where no claim holds it.
    final tiles = _ClaimGrid.around(sources);
    var claimed = claims.count;
    for (var i = 0; i < sources.length; i++) {
      final s = sources[i];
      if (tiles.putIfAbsent(s.x, s.y, i) && claims.get(s.x, s.y) < 0) claimed++;
    }
    return Territory._(List.unmodifiable(sources), tiles, claims, claimed, area, buildings);
  }

  /// Calls [visit] with the tile and the Manhattan distance of every tile of the diamond of [s].
  static void _diamond(TerritorySource s, void Function(int x, int y, int distance) visit) {
    final r = s.radius;
    for (var dx = -r; dx <= r; dx++) {
      final left = r - dx.abs();
      for (var dy = -left; dy <= left; dy++) {
        visit(s.x + dx, s.y + dy, dx.abs() + dy.abs());
      }
    }
  }

  /// Whether every source of this territory is the building of [buildings] at its place, as far as claims go. Only the entries
  /// [ListChanges] says may differ from [_basis] are compared; with no such note, all of them.
  bool _matches(List<Building> buildings) {
    if (buildings.length != sources.length) return false;
    final changed = ListChanges.between(_basis, buildings);
    if (changed != null) {
      for (final i in changed) {
        if (!sources[i].describes(buildings[i])) return false;
      }
    } else {
      for (var i = 0; i < sources.length; i++) {
        if (!sources[i].describes(buildings[i])) return false;
      }
    }
    _basis = buildings;
    return true;
  }
}

/// The owners of the tiles as an array (like the chunks of the enter cache of the path finder, with a dense table of chunks over
/// the area of the claims): chunks of 32 x 32 tiles of [Int32List] (the index of the source, -1 for nobody),
/// allocated where a claim reaches, in a dense table of chunks over the area the claims cover. A look-up is two shifts and an
/// array read, no hashing, and the cost of working a territory out is that of writing its tiles.
///
/// While the countryside of the cities is worked out (see [offerCountryside]) a tile may hold a candidate, a value of -2 or
/// below; [settleCountryside] turns them into the winners.
final class _ClaimGrid {
  _ClaimGrid._(this._x0, this._y0, this._w, this._h) : _chunks = List.filled(_w * _h, null);

  /// A grid that reaches every tile of the diamonds of [sources].
  factory _ClaimGrid.around(List<TerritorySource> sources) {
    if (sources.isEmpty) return _ClaimGrid._(0, 0, 1, 1);
    var minX = sources.first.x, maxX = minX, minY = sources.first.y, maxY = minY;
    for (final s in sources) {
      if (s.x - s.radius < minX) minX = s.x - s.radius;
      if (s.x + s.radius > maxX) maxX = s.x + s.radius;
      if (s.y - s.radius < minY) minY = s.y - s.radius;
      if (s.y + s.radius > maxY) maxY = s.y + s.radius;
    }
    final x0 = Position.floorShift(minX, _shift), y0 = Position.floorShift(minY, _shift);
    return _ClaimGrid._(x0, y0, Position.floorShift(maxX, _shift) - x0 + 1, Position.floorShift(maxY, _shift) - y0 + 1);
  }

  static const _shift = 5, _mask = 31, _cells = 1024, _side = 32;

  /// More than the number of buildings in any game: keeps a distance and an index apart in one number.
  static const _indexRange = 1 << 20;

  final int _x0, _y0, _w, _h;
  final List<Int32List?> _chunks;

  int _count = 0;

  /// How many tiles hold a value.
  int get count => _count;

  /// The value of the tile ([x], [y]): an index, or -1.
  int get(int x, int y) {
    final cx = Position.floorShift(x, _shift) - _x0, cy = Position.floorShift(y, _shift) - _y0;
    if (cx < 0 || cx >= _w || cy < 0 || cy >= _h) return -1;
    final chunk = _chunks[cy * _w + cx];
    return chunk == null ? -1 : chunk[((x & _mask) << _shift) | (y & _mask)];
  }

  /// The chunk of the tile ([x], [y]), made when it is not there yet. The tile must lie inside the area the grid was made for
  /// (the diamonds of the sources; the cores of the cities lie inside their diamonds: the core reaches 2 beyond the radius of
  /// its city, the countryside 3).
  Int32List _chunkAt(int x, int y) {
    final cx = Position.floorShift(x, _shift) - _x0, cy = Position.floorShift(y, _shift) - _y0;
    assert(cx >= 0 && cx < _w && cy >= 0 && cy < _h, 'the tile $x,$y lies outside the grid of the territory');
    return _chunks[cy * _w + cx] ??= Int32List(_cells)..fillRange(0, _cells, -1);
  }

  /// Calls [visit] with the tile and the value of every tile that has one.
  void forEachCell(void Function(int x, int y, int value) visit) {
    for (var cy = 0; cy < _h; cy++) {
      for (var cx = 0; cx < _w; cx++) {
        final chunk = _chunks[cy * _w + cx];
        if (chunk == null) continue;
        // A product, not a shift: on the web a shift works on 32 bits unsigned, and the chunk indices are negative left of 0.
        final x0 = (_x0 + cx) * _side, y0 = (_y0 + cy) * _side;
        for (var i = 0; i < _cells; i++) {
          final v = chunk[i];
          if (v >= 0) visit(x0 + (i >> _shift), y0 + (i & _mask), v);
        }
      }
    }
  }

  /// Gives the tile to [index] unless it already has a value; whether it did.
  bool putIfAbsent(int x, int y, int index) {
    final chunk = _chunkAt(x, y);
    final at = ((x & _mask) << _shift) | (y & _mask);
    if (chunk[at] != -1) return false;
    chunk[at] = index;
    _count++;
    return true;
  }

  /// A city at the Manhattan distance [distance] of the tile ([x], [y]) reaches it with its countryside: it holds the tile if no
  /// nearer city, and no older one at the same distance, does.
  void offerCountryside(int x, int y, int distance, int index) {
    final chunk = _chunkAt(x, y);
    final at = ((x & _mask) << _shift) | (y & _mask);
    final value = chunk[at];
    if (value >= 0) return; // taken by a core
    final candidate = distance * _indexRange + index;
    if (value == -1) {
      _count++;
      chunk[at] = -2 - candidate;
    } else if (candidate < -2 - value) {
      chunk[at] = -2 - candidate;
    }
  }

  /// Turns the candidates into the index of the city that won each tile.
  void settleCountryside() {
    for (final chunk in _chunks) {
      if (chunk == null) continue;
      for (var i = 0; i < _cells; i++) {
        final v = chunk[i];
        if (v <= -2) chunk[i] = (-2 - v) % _indexRange;
      }
    }
  }
}
