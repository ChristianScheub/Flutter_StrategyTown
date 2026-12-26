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
/// trained in), returns the very same instance, so that others can compare territories by identity. A list that is close to a
/// kept one (a building added, gone, taken over or grown) gets a new territory made from the kept one (see [_patched]) instead
/// of one worked out from scratch: the two are equal in every answer.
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

  /// Whether the land under [p] is claimed by [playerId], whatever stands on it: a tower somebody else put up on my land is
  /// still on my land, the centre of another city is not.
  bool claimedBy(String playerId, Position p) => claimSourceAt(p)?.ownerId == playerId;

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
  Set<String> get owners => _ownersFound ??= _owners();
  Set<String>? _ownersFound;

  Set<String> _owners() {
    final owners = <String>{};
    // The sources of one owner mostly follow each other.
    String? last;
    for (final s in sources) {
      final owner = s.ownerId;
      if (identical(owner, last)) continue;
      owners.add(last = owner);
    }
    return owners;
  }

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
    final territory = found ?? _fromKept(buildings, area) ?? _build(buildings, area);
    _ringLast = found != null ? slot : (_ringLast + 1) % _ringSize;
    _ring[_ringLast] = territory;
    _kept[buildings] = territory;
    return territory;
  }

  /// Keeps the territory of [whatIf], a copy of [from] as for [CityArea.keepForWhatIf] (a trial wall), patched from that of
  /// [from] and without a place in the ring. Where it cannot be patched, [of] works it out as before.
  static void keepForWhatIf(GameState whatIf, GameState from) {
    final base = of(from);
    CityArea.keepForWhatIf(whatIf, from);
    final area = CityArea.of(whatIf);
    if (!CityArea.sameLand(base._area, area)) return;
    final next = base._patched(whatIf.buildings, area);
    if (next != null) _kept[whatIf.buildings] = next;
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

  /// How many territories [of] made from a kept one (for tests: they show that this way was taken).
  static int patched = 0;

  /// The territory of [buildings] made from a kept one (the latest first), or null when none of them is close enough.
  static Territory? _fromKept(List<Building> buildings, CityArea area) {
    for (var n = 0; n < _ringSize; n++) {
      final last = _ring[(_ringLast - n + _ringSize) % _ringSize];
      if (last == null) break;
      if (!CityArea.sameLand(last._area, area)) continue;
      final next = last._patched(buildings, area);
      if (next != null) {
        patched++;
        return next;
      }
    }
    return null;
  }

  /// The most sources [_patched] takes out (each of them means a pass over all tiles), and the most it enters.
  static const _maxRemoved = 8, _maxEntered = 64;

  /// This territory brought up to [buildings], when they differ from [_basis] only in ways that are cheap to apply: some added
  /// at the end, at most [_maxRemoved] gone and others at their place that claim the same or more (a building taken over, a
  /// grown outpost or tower), none of them a city; [area] holds the same land as [_area]. Null otherwise. Equal to what
  /// [_build] makes of [buildings] in every answer.
  Territory? _patched(List<Building> buildings, CityArea area) {
    final was = sources, basis = _basis;
    if (buildings.length - was.length > _maxEntered || was.length - buildings.length > _maxRemoved) return null;
    // Where the two part: the places in [was] of the sources that are gone, the places in [buildings] of those that changed.
    final removed = <int>[], changed = <int>[];
    final changedInto = <TerritorySource>[];
    var i = 0, j = 0;
    while (i < was.length && j < buildings.length) {
      final b = buildings[j];
      if (identical(b, basis[i]) || was[i].describes(b)) {
        i++;
        j++;
      } else if (was[i].id == b.id) {
        final s = TerritorySource.of(b);
        if (!_onlyGrows(was[i], s) || changed.length == _maxEntered) return null;
        changed.add(j++);
        changedInto.add(s);
        i++;
      } else {
        if (was[i].tier == SourceTier.city || removed.length == _maxRemoved) return null;
        removed.add(i++);
      }
    }
    for (; i < was.length; i++) {
      if (was[i].tier == SourceTier.city || removed.length == _maxRemoved) return null;
      removed.add(i);
    }
    // The first [kept] entries of the new list are those of [was] that stayed; the rest is new.
    final kept = j;
    if (changed.length + buildings.length - kept > _maxEntered) return null;
    final added = [for (var k = kept; k < buildings.length; k++) TerritorySource.of(buildings[k])];
    if (added.any((s) => s.tier == SourceTier.city)) return null;

    // One bulk copy; [next] becomes [sources] as it is, which nothing changes afterwards. The new sources come with the
    // copy: growing a copy of this size afterwards costs more than ten times the copy.
    final next = added.isEmpty ? was.sublist(0) : was + added;
    for (var r = removed.length - 1; r >= 0; r--) {
      next.removeAt(removed[r]);
    }
    for (var c = 0; c < changed.length; c++) {
      next[changed[c]] = changedInto[c];
    }

    final reaching = [...changedInto, ...added];
    final claims = _claims.copy(reaching, removed);
    final tiles = _tiles.copy(reaching, removed);
    var claimed = claimedTiles;
    if (removed.isNotEmpty) claimed -= _release(removed, next, kept, claims, tiles);
    for (final k in changed) {
      claimed += _enter(next, k, claims, tiles);
    }
    for (var k = kept; k < next.length; k++) {
      claimed += _enter(next, k, claims, tiles);
    }
    final territory = Territory._(next, tiles, claims, claimed, area, buildings);
    // No source gone or in other hands and no new owner (an upgrade): the same owners in the same order.
    final owners = _ownersFound;
    if (owners != null &&
        removed.isEmpty &&
        changed.every((k) => next[k].ownerId == was[k].ownerId) &&
        added.every((s) => owners.contains(s.ownerId))) {
      territory._ownersFound = owners;
    }
    return territory;
  }

  /// Whether [now] in the place of [was] only adds claims: no city (its land comes from the [CityArea]), the same tile and
  /// tier and a radius that is no smaller.
  static bool _onlyGrows(TerritorySource was, TerritorySource now) =>
      was.tier != SourceTier.city && now.tier == was.tier && now.x == was.x && now.y == was.y && now.radius >= was.radius;

  /// Gives the tiles that the sources at the places [removed] of [sources] held to those of [next] that stayed (its first
  /// [kept] entries; the new ones are entered after) and returns how many of these tiles nobody holds now. [claims] and
  /// [tiles] are the copies without the removed sources.
  int _release(List<int> removed, List<TerritorySource> next, int kept, _ClaimGrid claims, _ClaimGrid tiles) {
    final freed = <int, (int, int)>{};
    for (final r in removed) {
      final gone = sources[r];
      if (_tiles.get(gone.x, gone.y) == r) freed[Position.hashKey(gone.x, gone.y)] = (gone.x, gone.y);
      _diamond(gone, (x, y, _) {
        if (_claims.get(x, y) == r) freed[Position.hashKey(x, y)] = (x, y);
      });
    }
    // Only a source whose diamond meets that of a removed one can stand on or claim a freed tile.
    final near = <int>[];
    for (var k = 0; k < kept; k++) {
      final s = next[k];
      for (final r in removed) {
        final gone = sources[r];
        if ((s.x - gone.x).abs() + (s.y - gone.y).abs() <= s.radius + gone.radius) {
          near.add(k);
          break;
        }
      }
    }
    var lost = 0;
    for (final (x, y) in freed.values) {
      // No city reaches a freed tile that was claimed (it would have held it): fortifications, then outposts, oldest first.
      var building = -1, claim = -1;
      for (final k in near) {
        final s = next[k];
        if (building < 0 && s.x == x && s.y == y) building = k;
        if ((s.tier == SourceTier.fortification || s.tier == SourceTier.outpost) &&
            (s.x - x).abs() + (s.y - y).abs() <= s.radius &&
            (claim < 0 || s.tier.index < next[claim].tier.index)) {
          claim = k;
        }
      }
      if (tiles.get(x, y) < 0 && building >= 0) tiles.set(x, y, building);
      if (claims.get(x, y) < 0 && claim >= 0) claims.set(x, y, claim);
      if (tiles.get(x, y) < 0 && claims.get(x, y) < 0) lost++;
    }
    return lost;
  }

  /// Enters the claim and the tile of the source at [k] of [next], which is not a city, into grids that hold the others, and
  /// returns how many tiles it takes that nobody held. Who wins is as in [_build]: a city holds what it reaches, then the
  /// higher tier wins, in a tier the older source.
  static int _enter(List<TerritorySource> next, int k, _ClaimGrid claims, _ClaimGrid tiles) {
    final s = next[k];
    var more = 0;
    if (s.tier == SourceTier.fortification || s.tier == SourceTier.outpost) {
      _diamond(s, (x, y, _) {
        final v = claims.get(x, y);
        if (v < 0) {
          claims.set(x, y, k);
          if (tiles.get(x, y) < 0) more++;
        } else if (v != k) {
          final other = next[v].tier.index;
          if (other > s.tier.index || other == s.tier.index && v > k) claims.set(x, y, k);
        }
      });
    }
    if (tiles.get(s.x, s.y) < 0) {
      tiles.set(s.x, s.y, k);
      if (claims.get(s.x, s.y) < 0) more++;
    }
    return more;
  }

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
    // The closures take a copy of the loop variable: capturing the variable
    // itself makes a new context at every turn of the loop, for every building.
    for (var i = 0; i < sources.length; i++) {
      if (sources[i].tier != SourceTier.city) continue;
      final at = i;
      _diamond(sources[i], (x, y, d) => claims.offerCountryside(x, y, d, at));
    }
    claims.settleCountryside();
    // 3. and 4. Fortresses and towers, then outposts and harbours: each claims the tiles of its diamond that are not yet taken.
    for (final tier in const [SourceTier.fortification, SourceTier.outpost]) {
      for (var i = 0; i < sources.length; i++) {
        if (sources[i].tier != tier) continue;
        final at = i;
        _diamond(sources[i], (x, y, _) => claims.putIfAbsent(x, y, at));
      }
    }
    // The tile a building stands on is its owner's whatever the claims say; it adds to the count where no claim holds it.
    final tiles = _ClaimGrid.around(sources);
    var claimed = claims.count;
    for (var i = 0; i < sources.length; i++) {
      final s = sources[i];
      if (tiles.putIfAbsent(s.x, s.y, i) && claims.get(s.x, s.y) < 0) claimed++;
    }
    return Territory._(sources, tiles, claims, claimed, area, buildings);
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
      final basis = _basis;
      for (var i = 0; i < sources.length; i++) {
        final b = buildings[i];
        // The very object of [_basis] is described by its source.
        if (!identical(b, basis[i]) && !sources[i].describes(b)) return false;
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

  /// Of a copy: 1 for the chunks it made itself, 0 for those it shares with the grid it was copied from (which [set] copies
  /// before it writes). Null for a grid that shares nothing.
  Uint8List? _own;

  int _count = 0;

  /// How many tiles [putIfAbsent] and [offerCountryside] gave a value (what [Territory._build] counts with).
  int get count => _count;

  /// A copy that also reaches every tile of the diamonds of [more], without the sources at the places [removed] (ascending):
  /// their tiles are empty and the values above each of them move down. Chunks that stay as they are are shared.
  _ClaimGrid copy(List<TerritorySource> more, List<int> removed) {
    var x0 = _x0, y0 = _y0, x1 = _x0 + _w - 1, y1 = _y0 + _h - 1;
    for (final s in more) {
      final left = Position.floorShift(s.x - s.radius, _shift), right = Position.floorShift(s.x + s.radius, _shift);
      final top = Position.floorShift(s.y - s.radius, _shift), bottom = Position.floorShift(s.y + s.radius, _shift);
      if (left < x0) x0 = left;
      if (right > x1) x1 = right;
      if (top < y0) y0 = top;
      if (bottom > y1) y1 = bottom;
    }
    final out = _ClaimGrid._(x0, y0, x1 - x0 + 1, y1 - y0 + 1);
    final own = out._own = Uint8List(out._w * out._h);
    for (var cy = 0; cy < _h; cy++) {
      for (var cx = 0; cx < _w; cx++) {
        final chunk = _chunks[cy * _w + cx];
        if (chunk == null) continue;
        final at = (cy + _y0 - y0) * out._w + cx + _x0 - x0;
        final renumbered = removed.isEmpty ? null : _renumbered(chunk, removed);
        out._chunks[at] = renumbered ?? chunk;
        if (renumbered != null) own[at] = 1;
      }
    }
    return out;
  }

  /// [chunk] without the places [removed] (ascending), or null when that is [chunk] itself (it holds nothing from the first
  /// of them on).
  static Int32List? _renumbered(Int32List chunk, List<int> removed) {
    final first = removed.first;
    Int32List? out;
    for (var i = 0; i < _cells; i++) {
      final v = chunk[i];
      if (v < first) continue;
      var below = 0;
      while (below < removed.length && removed[below] < v) {
        below++;
      }
      (out ??= Int32List.fromList(chunk))[i] = below < removed.length && removed[below] == v ? -1 : v - below;
    }
    return out;
  }

  /// Gives the tile ([x], [y]), which lies inside the area of the grid, the value [value].
  void set(int x, int y, int value) {
    var chunk = _chunkAt(x, y);
    final own = _own;
    if (own != null) {
      final at = (Position.floorShift(y, _shift) - _y0) * _w + Position.floorShift(x, _shift) - _x0;
      if (own[at] == 0) {
        chunk = _chunks[at] = Int32List.fromList(chunk);
        own[at] = 1;
      }
    }
    chunk[((x & _mask) << _shift) | (y & _mask)] = value;
  }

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
    // Copying the empty chunk costs a fraction of filling a new one.
    return _chunks[cy * _w + cx] ??= Int32List(_cells)..setRange(0, _cells, _emptyChunk);
  }

  static final Int32List _emptyChunk = Int32List(_cells)..fillRange(0, _cells, -1);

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
