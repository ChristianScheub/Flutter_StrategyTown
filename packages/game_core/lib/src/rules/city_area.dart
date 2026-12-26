import 'dart:collection';

import 'city_growth.dart';
import 'combat_rules.dart';
import 'terrain_events.dart';
import '../models/buildings/building.dart';
import '../models/buildings/buildings_by_owner.dart';
import '../models/buildings/city_center.dart';
import '../models/game/game_state.dart';
import 'package:game_world/game_world.dart' show RegionLayer;
import '../models/list_changes.dart';
import '../models/map/position.dart';
import '../models/map/tile_map.dart';
import '../models/map/tile.dart';
import '../models/resource/resource.dart';
import '../models/same_sort.dart';
import 'objectives/objective_library.dart';
import 'objectives/objectives.dart';

/// The land of the cities: every city owns the tiles of its core (its
/// "city tiles"), and around the core lies its countryside.
///
/// * The core is every tile within [radiusFor] of the city centre (counted
///   along the grid), filled up with the nearest grass tiles (within two more
///   steps) until it has [minSitesFor] building sites: grass without a
///   resource, built on or not. So the core of a city by the sea or in the
///   woods is just shaped differently; building never moves it.
/// * A tile both cores want belongs to the nearer city, whoever owns it (the
///   older one on a tie): a big city does not swallow the land around the
///   centre of a neighbour.
/// * The countryside of a city reaches [countrysideReach] steps beyond its
///   base radius.
///
/// Worked out from the cities (position, owner, level, age) and the map
/// alone; nothing is stored in a save. Kept per list of buildings.
class CityArea {
  CityArea._(this.cities, this._owner, this._cores, this._sites, this._names, this._from, this._at);

  /// The cities, oldest first (in the order of the building list).
  final List<CityCenter> cities;

  /// Tile key -> index in [cities] of the city whose core it is.
  final Map<int, int> _owner;
  final List<List<Position>> _cores;
  final List<int> _sites;
  final _CityNames _names;

  /// The list of buildings this area is for, and the places of the [cities] in it: an entry of a later list that is the very
  /// object at its place here need not be asked what it is (see [_reuse]).
  final List<Building> _from;
  final List<int> _at;

  // ---- numbers of the rules ----------------------------------------------------

  /// The radius of the core (see [CityGrowth.radiusFor]).
  static int radiusFor(int level) => CityGrowth.radiusFor(level);

  /// How many building sites a core has at least (see [CityGrowth.minSitesFor]).
  static int minSitesFor(int level) => CityGrowth.minSitesFor(level);

  /// How far beyond the core radius the countryside reaches.
  static const int countrysideReach = 3;

  /// How far the land of a city of [level] reaches in all: the radius of its core plus the countryside.
  static int claimRadiusFor(int level) => radiusFor(level) + countrysideReach;

  /// Yield bonus of farms, camps and mines in a city's countryside per city
  /// level above 1, and its cap.
  static const double countrysideBonusPerLevel = 0.05;
  static const double countrysideBonusCap = 0.20;

  /// The yield bonus a city of [level] gives its countryside.
  static double countrysideBonusFor(int level) {
    final b = countrysideBonusPerLevel * (level - 1);
    return b < 0 ? 0 : (b > countrysideBonusCap ? countrysideBonusCap : b);
  }

  /// The building types that only stand on a tile of an own city.
  static const Set<BuildingType> cityOnly = {
    BuildingType.library,
    BuildingType.university,
    BuildingType.market,
    BuildingType.mill,
    BuildingType.sawmill,
    BuildingType.masonsLodge,
    BuildingType.housing,
    BuildingType.greatLibrary,
    BuildingType.arena,
    BuildingType.granary,
    BuildingType.lighthouse,
    BuildingType.spaceCentre,
    BuildingType.dataCentre,
    BuildingType.laserDefence,
    BuildingType.missileSilo,
    BuildingType.missileDefence,
    BuildingType.manhattanProject,
  };

  /// The building types that never stand on a city tile (they belong to the
  /// land around).
  static const Set<BuildingType> outsideOnly = {
    BuildingType.farm,
    BuildingType.fortress,
    BuildingType.airfield,
  };

  /// People a city has from its level (each level 2), before housing.
  static const int peoplePerCityLevel = 2;

  /// People each level of housing gives.
  static const int peoplePerHousingLevel = 3;

  /// The people a city needs to reach [level]: a town (3) needs 10, a city
  /// (5) 18, the capital (8) 26.
  static int peopleNeededFor(int level) => level >= 8 ? 26 : (level >= 5 ? 18 : (level >= 3 ? 10 : 0));

  /// The level only the capital reaches.
  static const int capitalLevel = 8;

  /// What making another city the capital costs, and how many rounds must
  /// pass before the capital can move again.
  static const Map<ResourceType, int> moveCapitalCost = {
    ResourceType.wood: 200,
    ResourceType.stone: 200,
    ResourceType.food: 100,
  };
  static const int moveCapitalPause = 10;

  /// What [city] is called by its rank: Village, Town, City, or Capital
  /// for the player's capital ("City · Capital" while it is not yet level 8).
  static String rankIn(GameState state, CityCenter city) {
    final capital = capitalOf(state, city.ownerID)?.id == city.id;
    if (!capital) return rankOf(city.level >= capitalLevel ? capitalLevel - 1 : city.level);
    return city.level >= capitalLevel ? 'Capital' : '${rankOf(city.level)} · Capital';
  }

  /// The capital of [playerId]: the city it named (while it still holds
  /// it), else its city of level 8 or more (older saves), else none.
  static CityCenter? capitalOf(GameState state, String playerId) {
    final named = state.capitals[playerId];
    CityCenter? high;
    for (final b in state.buildings) {
      if (b is! CityCenter || b.ownerID != playerId) continue;
      if (b.id == named) return b;
      if (b.level >= capitalLevel && (high == null || b.level > high.level)) high = b;
    }
    return high;
  }

  /// What a city of [level] is called.
  static String rankOf(int level) =>
      level >= capitalLevel ? 'Capital' : (level >= 5 ? 'City' : (level >= 3 ? 'Town' : 'Village'));

  /// How many universities a city of [level] may hold (a second from a town).
  static int universitiesFor(int level) => level >= 3 ? 2 : 1;

  /// How many landmarks a city of [level] may hold (one from a city, two in
  /// the capital).
  static int landmarkSlotsFor(int level) => level >= capitalLevel ? 2 : (level >= 5 ? 1 : 0);

  // ---- the area ----------------------------------------------------------------

  static final Expando<CityArea> _kept = Expando();
  static final Expando<Object> _keptMap = Expando();

  /// The area of [state] (kept per list of buildings and map).
  static CityArea of(GameState state) {
    // Asked again and again for the same lists (every look at who owns a tile):
    // the area made last is found by identity, before the weak tables.
    if (identical(state.buildings, _askedBuildings) && identical(state.map, _askedMap)) return _askedArea!;
    final area = _of(state);
    _askedBuildings = state.buildings;
    _askedMap = state.map;
    return _askedArea = area;
  }

  static List<Building>? _askedBuildings;
  static Object? _askedMap;
  static CityArea? _askedArea;

  static CityArea _of(GameState state) {
    final kept = _kept[state.buildings];
    if (kept != null && identical(_keptMap[state.buildings], state.map)) return kept;
    // Most changes of the building list (a wall hit, a building upgraded or
    // trained in) leave the cities themselves as they were: then the area of
    // an earlier list is the area of this one. (With fog of war every player
    // asks about its own list of buildings, so a few earlier areas are kept,
    // the latest first.)
    // The land a city has depends on the sites (grass without a resource) of
    // the map alone: a map made from the earlier one by changes that leave
    // every tile's site status as it was (a building put on a tile, say) has
    // the same land.
    CityArea? made;
    var from = -1;
    for (var n = 0; n < _ringSize && made == null; n++) {
      final slot = (_ringLast - n + _ringSize) % _ringSize;
      final last = _ringAreas[slot], lastMap = _ringMaps[slot];
      if (last == null) break;
      if (identical(lastMap, state.map) || lastMap is TileMap && TileMap.sameBy(lastMap, state.map, _site)) {
        made = _reuse(last, state.buildings);
        if (made != null) from = slot;
      }
    }
    final area = made ?? _make(state);
    // The area replaces the one it was taken over from, else the oldest.
    final slot = from >= 0 ? from : (_ringLast + 1) % _ringSize;
    _ringAreas[slot] = area;
    _ringMaps[slot] = state.map;
    _ringLast = slot;
    _kept[state.buildings] = area;
    _keptMap[state.buildings] = state.map;
    return area;
  }

  /// Keeps the area of [whatIf], a copy of [from] with buildings more or less that are no cities and a map with the same
  /// sites (a tile marked as built on), taken over from that of [from] and without a place in the ring: asked the usual way,
  /// every trial copy took the place of the game's own area, which then had to be made again from the cities and the map.
  static void keepForWhatIf(GameState whatIf, GameState from) {
    final area = _reuse(of(from), whatIf.buildings);
    if (area == null) return;
    _kept[whatIf.buildings] = area;
    _keptMap[whatIf.buildings] = whatIf.map;
  }

  static const _ringSize = 8;
  static final List<CityArea?> _ringAreas = List.filled(_ringSize, null);
  static final List<Object?> _ringMaps = List.filled(_ringSize, null);
  static int _ringLast = 0;

  /// The area of [last] for [buildings] when its cities stand where they
  /// stood, with the same owner, level and id, in the same order: the land
  /// depends on nothing else (the cities themselves, with their health and
  /// so on, are the new ones). Null when anything of that differs.
  static CityArea? _reuse(CityArea last, List<Building> buildings) {
    final old = last.cities, was = last._from, at = last._at;
    // A list noted as a copy of the last one differs only where the note says:
    // with no city there, before or after, the cities are the very same.
    if (was.length == buildings.length) {
      final changed = ListChanges.between(was, buildings);
      if (changed != null && !changed.any((i) => was[i] is CityCenter || buildings[i] is CityCenter)) {
        return CityArea._(old, last._owner, last._cores, last._sites, last._names, buildings, at);
      }
    }
    final fresh = <CityCenter>[];
    final freshAt = <int>[];
    var i = 0, next = 0;
    for (var j = 0; j < buildings.length; j++) {
      final b = buildings[j];
      // The object that was at this place: a city now exactly when it was one there.
      if (j < was.length && identical(b, was[j])) {
        while (next < at.length && at[next] < j) {
          next++;
        }
        if (next == at.length || at[next] != j) continue;
      }
      if (b is! CityCenter) continue;
      if (i >= old.length) return null;
      final o = old[i];
      if (!identical(o, b) &&
          (o.id != b.id ||
              o.ownerID != b.ownerID ||
              o.level != b.level ||
              o.position.x != b.position.x ||
              o.position.y != b.position.y)) {
        return null;
      }
      fresh.add(b);
      freshAt.add(j);
      i++;
    }
    if (i != old.length) return null;
    return CityArea._(List.unmodifiable(fresh), last._owner, last._cores, last._sites, last._names, buildings, freshAt);
  }

  /// The same object for as long as the land is the same (see [sameLand]).
  Object get land => _owner;

  /// Whether [a] and [b] hold the same land: the same cores, whoever holds the cities. An area taken over from an earlier one
  /// (see [_reuse]) shares its cores, so this is how a later area is known to leave the land as it was.
  static bool sameLand(CityArea a, CityArea b) => identical(a, b) || identical(a._owner, b._owner);

  static int _key(int x, int y) => (x + 16384) * 32768 + (y + 16384);

  /// The tile at [p] as the city counts it: a flood or a receding water does not
  /// move the land a city has.
  static Tile _tile(GameState state, Position p) =>
      state.events.terrain.isEmpty ? state.map.getTileAt(p.x, p.y, p) : TerrainEvents.baseTile(state, p.x, p.y);

  static bool _site(Tile t) => t.type == TileType.grass && t.resourceType == null;

  static CityArea _make(GameState state) {
    final cities = <CityCenter>[];
    final at = <int>[];
    for (var j = 0; j < state.buildings.length; j++) {
      final b = state.buildings[j];
      if (b is CityCenter) {
        cities.add(b);
        at.add(j);
      }
    }
    final wanted = <List<Position>>[];
    final sites = <int>[];
    for (final c in cities) {
      final r = radiusFor(c.level);
      final cx = c.position.x, cy = c.position.y;
      final tiles = <Position>[];
      var count = 0;
      for (var dx = -r; dx <= r; dx++) {
        final left = r - dx.abs();
        for (var dy = -left; dy <= left; dy++) {
          final p = Position(x: cx + dx, y: cy + dy);
          tiles.add(p);
          if (_site(_tile(state, p))) count++;
        }
      }
      final need = minSitesFor(c.level);
      if (count < need) {
        final extra = <Position>[];
        for (var d = r + 1; d <= r + 2; d++) {
          for (var dx = -d; dx <= d; dx++) {
            final dy = d - dx.abs();
            for (final y in dy == 0 ? [cy] : [cy - dy, cy + dy]) {
              final p = Position(x: cx + dx, y: y);
              if (_site(_tile(state, p))) extra.add(p);
            }
          }
        }
        extra.sortSame((a, b) {
          final d = a.manhattanDistance(c.position).compareTo(b.manhattanDistance(c.position));
          if (d != 0) return d;
          return a.y != b.y ? a.y.compareTo(b.y) : a.x.compareTo(b.x);
        });
        for (final p in extra) {
          if (count >= need) break;
          tiles.add(p);
          count++;
        }
      }
      wanted.add(tiles);
    }

    // Who gets each tile: the nearest city wanting it (the oldest on a tie).
    final owner = <int, int>{};
    for (var i = 0; i < cities.length; i++) {
      final c = cities[i];
      for (final p in wanted[i]) {
        final k = _key(p.x, p.y);
        final j = owner[k];
        if (j == null) {
          owner[k] = i;
        } else if (p.manhattanDistance(c.position) < p.manhattanDistance(cities[j].position)) {
          owner[k] = i;
        }
      }
    }
    // A city centre always stands on its own core (old saves may have cities
    // close together).
    for (var i = 0; i < cities.length; i++) {
      owner[_key(cities[i].position.x, cities[i].position.y)] = i;
    }
    final cores = [for (var i = 0; i < cities.length; i++) <Position>[]];
    for (var i = 0; i < cities.length; i++) {
      for (final p in wanted[i]) {
        if (owner[_key(p.x, p.y)] == i) cores[i].add(p);
      }
    }
    for (var i = 0; i < cities.length; i++) {
      var n = 0;
      for (final p in cores[i]) {
        if (_site(_tile(state, p))) n++;
      }
      sites.add(n);
    }
    return CityArea._(List.unmodifiable(cities), owner, cores, sites, _CityNames(cities, state.regionLayer, _ownNames(state)), state.buildings, at);
  }

  /// The names the mission of [state] gives some of its cities (see [Objectives.cityNames]).
  static List<CityName> _ownNames(GameState state) {
    final scenario = state.scenario;
    return scenario?.objectives == null ? const [] : ObjectiveLibrary.find(scenario!.id)?.cityNames ?? const [];
  }

  // ---- questions -------------------------------------------------------------

  int _indexOf(String cityId) {
    for (var i = 0; i < cities.length; i++) {
      if (cities[i].id == cityId) return i;
    }
    return -1;
  }

  /// The city whose core [p] is, or null.
  CityCenter? cityAt(Position p) {
    final i = _owner[_key(p.x, p.y)];
    return i == null ? null : cities[i];
  }

  /// The player whose city tile [p] is, or null.
  String? ownerAt(Position p) => cityAt(p)?.ownerID;

  /// The tiles of the core of the city at [index] in [cities], as a view (no copy): the rules that work out the land of all cities.
  List<Position> coreAt(int index) => UnmodifiableListView(_cores[index]);

  /// The tiles of the core of [cityId] (empty for an unknown id).
  List<Position> coreOf(String cityId) {
    final i = _indexOf(cityId);
    return i < 0 ? const [] : List.unmodifiable(_cores[i]);
  }

  /// How many building sites (grass without a resource, built on or not) the
  /// core of [cityId] has.
  int sitesOf(String cityId) {
    final i = _indexOf(cityId);
    return i < 0 ? 0 : _sites[i];
  }

  /// The free building sites of [cityId] right now (no building on them).
  List<Position> freeSitesOf(GameState state, String cityId) {
    // The index of the buildings by tile is kept from list to list; a set of
    // all built tiles would be made anew after every change of the list.
    return [
      for (final p in coreOf(cityId))
        if (state.getBuildingAt(p) == null && state.map.getTile(p).canBuildOn) p,
    ];
  }

  /// The name of [cityId] (fixed by its position).
  String nameOf(String cityId) {
    final i = _indexOf(cityId);
    return i < 0 ? 'City' : _names.all[i];
  }

  /// Whether [p] is a city tile at the edge of its core: a tile next to it
  /// (up, down, left, right) is not of the same city.
  bool isEdge(Position p) {
    final i = _owner[_key(p.x, p.y)];
    if (i == null) return false;
    for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      if (_owner[_key(p.x + d.$1, p.y + d.$2)] != i) return true;
    }
    return false;
  }

  /// [cities] by their owner, each in the order of [cities]. Every farm, camp and mine of a game asks for its own city, and a
  /// big game has hundreds of them. Made for this area when first asked, and never handed to another (an area taken over from
  /// an earlier one holds other city objects).
  late final Map<String, List<CityCenter>> _citiesByOwner = () {
    final out = <String, List<CityCenter>>{};
    for (final c in cities) {
      (out[c.ownerID] ??= []).add(c);
    }
    return out;
  }();

  /// The own city of [playerId] whose countryside (or core) holds [p] with
  /// the highest level, or null.
  CityCenter? countrysideCityOf(String playerId, Position p) {
    CityCenter? best;
    for (final c in _citiesByOwner[playerId] ?? const <CityCenter>[]) {
      if (p.manhattanDistance(c.position) > claimRadiusFor(c.level)) continue;
      if (best == null || c.level > best.level) best = c;
    }
    return best;
  }

  /// The yield bonus of a farm, camp or mine of [playerId] at [p].
  double countrysideBonus(String playerId, Position p) {
    final c = countrysideCityOf(playerId, p);
    return c == null ? 0 : countrysideBonusFor(c.level);
  }

  /// The own city a building of [playerId] at [p] belongs to: the city whose
  /// core it stands on, else the nearest own city.
  CityCenter? homeCityOf(String playerId, Position p) {
    final at = cityAt(p);
    if (at != null && at.ownerID == playerId) return at;
    CityCenter? best;
    for (final c in cities) {
      if (c.ownerID != playerId) continue;
      if (best == null || p.manhattanDistance(c.position) < p.manhattanDistance(best.position)) best = c;
    }
    return best;
  }

  /// The buildings standing on the core of [cityId].
  List<Building> buildingsIn(GameState state, String cityId) {
    final i = _indexOf(cityId);
    if (i < 0) return const [];
    final out = <Building>[];
    final all = state.buildings;
    for (var k = 0, n = all.length; k < n; k++) {
      final b = all[k];
      if (_owner[_key(b.position.x, b.position.y)] == i) out.add(b);
    }
    return out;
  }

  /// How many buildings that pass [test] stand on the core of [cityId]: the
  /// same as `buildingsIn(state, cityId).where(test).length`, but a tile is
  /// only looked up for a building that passes.
  int countIn(GameState state, String cityId, bool Function(Building) test) {
    final i = _indexOf(cityId);
    if (i < 0) return 0;
    var n = 0;
    final all = state.buildings;
    for (var k = 0, len = all.length; k < len; k++) {
      final b = all[k];
      if (test(b) && _owner[_key(b.position.x, b.position.y)] == i) n++;
    }
    return n;
  }

  /// [countIn] for the buildings of [type] that [playerId] holds. The last count is kept: a site search asks the same of
  /// one city for every one of its tiles ([BuildRules.zoneError]). Only the player's own buildings are gone through.
  int countOf(GameState state, String cityId, BuildingType type, String playerId) {
    final what = (type, playerId);
    final last = _counted;
    if (last != null && identical(last.$1, state.buildings) && last.$2 == cityId && last.$3 == what) return last.$4;
    final i = _indexOf(cityId);
    var n = 0;
    if (i >= 0) {
      final own = BuildingsByOwner.of(state.buildings, playerId);
      for (var k = 0, len = own.length; k < len; k++) {
        final b = own[k];
        if (b.type == type && _owner[_key(b.position.x, b.position.y)] == i) n++;
      }
    }
    _counted = (state.buildings, cityId, what, n);
    return n;
  }

  /// [countIn] for the landmarks (of any owner), kept like [countOf].
  int landmarksIn(GameState state, String cityId) =>
      _countKept(state, cityId, landmarkTypes, (b) => _isLandmark[b.type.index]);

  /// [landmarkTypes] by the index of the type: asked for every building.
  static final List<bool> _isLandmark = [for (final t in BuildingType.values) landmarkTypes.contains(t)];

  /// The list of buildings, city, question and answer of the last [_countKept] (a list of a state never changes).
  (List<Building>, String, Object, int)? _counted;

  /// [countIn] with [what] naming [test]: the answer of the last call when the list, the city and [what] are the same.
  int _countKept(GameState state, String cityId, Object what, bool Function(Building) test) {
    final last = _counted;
    if (last != null && identical(last.$1, state.buildings) && last.$2 == cityId && last.$3 == what) return last.$4;
    final n = countIn(state, cityId, test);
    _counted = (state.buildings, cityId, what, n);
    return n;
  }

  /// The people of [cityId]: two per city level, three per level of each
  /// housing on its core, and one more for each housing next to another.
  int peopleOf(GameState state, String cityId) {
    final i = _indexOf(cityId);
    if (i < 0) return 0;
    var people = peoplePerCityLevel * cities[i].level;
    final houses = <int>{};
    for (final b in state.buildings) {
      if (b.type == BuildingType.housing &&
          b.ownerID == cities[i].ownerID &&
          _owner[_key(b.position.x, b.position.y)] == i) {
        people += peoplePerHousingLevel * b.effectiveLevel;
        houses.add(_key(b.position.x, b.position.y));
      }
    }
    for (final b in state.buildings) {
      if (!houses.contains(_key(b.position.x, b.position.y)) || b.type != BuildingType.housing) continue;
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        if (houses.contains(_key(b.position.x + d.$1, b.position.y + d.$2))) people++;
      }
    }
    return people;
  }

  /// Whether a building of [type] of [playerId] stands right next to [p] (up,
  /// down, left, right).
  static bool hasNeighbour(GameState state, String playerId, Position p, BuildingType type) {
    // The buildings around [p] from the index by tile, not every building of the game.
    final all = state.buildings;
    for (final i in CombatRules.buildingPlacesWithin(all, p, 1)) {
      final b = all[i];
      if (b.type == type && b.ownerID == playerId && b.position.manhattanDistance(p) == 1) return true;
    }
    return false;
  }

  /// A building that stands where the rules would not put it today: a city
  /// building off its own city tiles, a farm, fortress or airfield on a city
  /// tile, or anything in a foreign city. It keeps working and can be
  /// upgraded, but is not built again like this.
  bool isLegacy(Building b) {
    if (b.type == BuildingType.cityCenter) return false;
    final owner = ownerAt(b.position);
    if (owner != null && owner != b.ownerID) return true;
    if (cityOnly.contains(b.type)) {
      if (owner == b.ownerID) return false;
      return true;
    }
    if (outsideOnly.contains(b.type)) return owner == b.ownerID;
    return false;
  }

  // ---- names ---------------------------------------------------------------------

  static const _cityNames = [
    'Riverford', 'Eastmarsh', 'Northwatch', 'Stonebridge', 'Oakham', 'Ashford', 'Highgate', 'Westmere',
    'Brightwater', 'Coldharbour', 'Elmstead', 'Fairhaven', 'Greywood', 'Hollowell', 'Ironvale', 'Kingsbury',
    'Lakeshire', 'Millbrook', 'Newhaven', 'Oldcastle', 'Pinecrest', 'Queensport', 'Redcliff', 'Silverton',
    'Thornbury', 'Underhill', 'Valemont', 'Whitby', 'Yarrow', 'Amberley', 'Blackmoor', 'Cresthill',
    'Dunmore', 'Everdale', 'Foxley', 'Glenrock', 'Harrowgate', 'Kestrel', 'Larkspur', 'Moorfield',
  ];

  /// How far (in steps along the grid) a city may stand from the site of a real city to carry its name
  /// (a capital of the Europe scenario is founded up to 24 tiles off its site).
  static const int _siteReach = 26;

  /// The real name of each city that stands at a site of the region layer (index in [cities] -> name). The
  /// nearest pairs of city and site come first, so each site names one city at most; a city that was founded
  /// elsewhere (by a player, later) has none and is named as in every game.
  static Map<int, String> _realNames(List<CityCenter> cities, RegionLayer layer) {
    final sites = <(int, int, String)>[
      for (final region in layer.regions)
        for (final s in region.sites) (s.x, s.y, layer.nameOfSite(s)),
    ];
    final pairs = <(int, int, int)>[]; // distance, city, site
    for (var i = 0; i < cities.length; i++) {
      final p = cities[i].position;
      for (var j = 0; j < sites.length; j++) {
        final d = (p.x - sites[j].$1).abs() + (p.y - sites[j].$2).abs();
        if (d <= _siteReach) pairs.add((d, i, j));
      }
    }
    pairs.sortSame((a, b) {
      if (a.$1 != b.$1) return a.$1.compareTo(b.$1);
      return a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3);
    });
    final named = <int, String>{};
    final taken = <int>{};
    for (final (_, city, site) in pairs) {
      if (named.containsKey(city) || !taken.add(site)) continue;
      named[city] = sites[site].$3;
    }
    return named;
  }

  /// The names of [cities], oldest first: picked by the position (so a
  /// replay names them alike), the next free one when taken. In a game with a region layer the
  /// cities at its sites carry the real names (see [_realNames]).
  static List<String> _nameAll(List<CityCenter> cities, RegionLayer? layer) {
    // The names follow from the region layer and where the cities stand: the last ones are
    // taken over while both are the same (most new areas only have a city of another level).
    final last = _namedLast;
    if (last != null && identical(last.$2, layer) && _sameSpots(last.$1, cities)) return last.$3;
    final out = _newNames(cities, layer);
    _namedLast = (cities, layer, out);
    return out;
  }

  static (List<CityCenter>, RegionLayer?, List<String>)? _namedLast;

  static bool _sameSpots(List<CityCenter> a, List<CityCenter> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final p = a[i].position, q = b[i].position;
      if (p.x != q.x || p.y != q.y) return false;
    }
    return true;
  }

  static List<String> _newNames(List<CityCenter> cities, RegionLayer? layer) {
    final real = layer == null ? const <int, String>{} : _realNames(cities, layer);
    final used = <int>{};
    final out = <String>[];
    for (var k = 0; k < cities.length; k++) {
      final name = real[k];
      if (name != null) {
        out.add(name);
        continue;
      }
      final c = cities[k];
      // Plain arithmetic: the same on the web as on the device.
      var i = ((c.position.x * 31 + c.position.y * 17) % _cityNames.length + _cityNames.length) % _cityNames.length;
      var round = 0;
      while (used.contains(i + round * _cityNames.length)) {
        i++;
        if (i >= _cityNames.length) {
          i = 0;
          round++;
        }
      }
      used.add(i + round * _cityNames.length);
      out.add(round == 0 ? _cityNames[i] : '${_cityNames[i]} ${round + 1}');
    }
    return List.unmodifiable(out);
  }
}

/// The names of the cities of one land, worked out when the first of them is asked: a game being set up founds hundreds
/// of cities, each making a new area, and nobody asks for names in between. Areas taken over from one another share it.
class _CityNames {
  _CityNames(this.cities, this.layer, this.own);

  final List<CityCenter> cities;
  final RegionLayer? layer;

  final List<CityName> own;

  late final List<String> all = () {
    final names = CityArea._nameAll(cities, layer);
    if (own.isEmpty) return names;
    return List<String>.unmodifiable([
      for (var i = 0; i < cities.length; i++)
        own.where((n) => n.x == cities[i].position.x && n.y == cities[i].position.y).firstOrNull?.name ?? names[i],
    ]);
  }();
}
