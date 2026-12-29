import 'dart:math';
import 'dart:typed_data';

import '../../rules/movement_rules.dart';
import '../../commands/game_command.dart';
import '../../models/buildings/building.dart';
import '../../models/game/game_state.dart';
import '../../models/game/type_counts.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/map/tile_map.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../models/units/unit_factory.dart';
import '../../models/units/unit_spec.dart';
import '../../rules/city_area.dart';
import '../../rules/build_rules.dart';
import '../../rules/combat_rules.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/fog_of_war.dart';
import '../../rules/naval_rules.dart';
import '../../rules/path_finder.dart';
import '../../rules/research_rules.dart';
import '../../rules/upkeep_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_view.dart';
import 'build_helper.dart';
import 'land_set.dart';
import '../../rules/map_scan.dart';
import 'military_module.dart';
import 'settle_water.dart';
import 'unit_places.dart';
import '../../models/same_sort.dart';

/// The hunt for a rival that can only be reached over water ('overseas';
/// every level plays it, see RuleBasedAgent). A game ends only when the last rival is beaten, and a rival
/// that fled to an island, or behind a long river or a line of its own dams,
/// is out of reach of an army that only walks. While no city of a rival at
/// war can be reached by land, the AI
///
///  * takes the rival's dams that touch its land, one after the other (a dam
///    taken is a bridge of its own);
///  * founds a port city on the coast of the water by the rival's land when
///    none of its cities stands there, and builds a harbour in it;
///  * trains transport boats there, boards an invasion force and lands it
///    next to the rival's city, wave after wave;
///  * builds a bridge of dams where the water between is narrow (a river);
///  * with fog of war and no rival city known for a while, looks at the land
///    that cannot be walked to, nearest first: from my shore when it lies
///    within sight of it, else over a bridge or from a boat;
///  * when my own land is full and settlers wait, takes them (with a small
///    escort) to free land behind water the same way: over a bridge of dams,
///    or in a boat from a harbour (see SettleWater).
class HuntModule {
  final AgentSession s;
  final AiPlan plan;
  final AiMemory mem;

  HuntModule(this.s, this.plan, this.mem);

  static const name = 'overseas';

  /// The land and water searches stop after this many tiles.
  static const int _landLimit = 150000, _waterLimit = 60000;

  /// The land search goes this far from the first city (the search for land
  /// to look at stays well inside it).
  static const int _landReach = 180;

  // Work areas of [landAround] (see there): the coordinates of the tiles found, in the order
  // found, at most the tiles of a diamond of radius [_landReach].
  static Uint32List _landCell = Uint32List(0);
  static final Int32List _landQx = Int32List(2 * _landReach * _landReach + 2 * _landReach + 1);
  static final Int32List _landQy = Int32List(2 * _landReach * _landReach + 2 * _landReach + 1);
  static int _landRuns = 0;

  /// How often the cached land and water are worked out again.
  static const int _refresh = 25;

  /// With fog of war: the rounds without a rival city known before the
  /// search over the water starts.
  static const int searchAfter = 30;

  /// With fog of war: the round from which the search over the water starts
  /// even if no rival city was ever known ([searchFromAlone] for the levels
  /// that do not walk and sail to look at the same time, see [scouts]).
  static const int searchFrom = 60, searchFromAlone = 120;

  /// A place the boat was to look at is given up after this many rounds: a
  /// crossing or a harbour that does not get built must not hold the search.
  static const int searchPatience = 120;

  /// Whether a walker and a boat look at the same time ('seaScout'): from
  /// Hard on; in games of four Easy and Medium did worse with it.
  bool get scouts => plan.playsToWin && AiExperiment.onFor('seaScout', me);

  /// Boats wait this long at the port for a full load (half a load sails
  /// then; three times as long, whatever is aboard).
  static const int maxWait = 8;

  /// The army a player has before it goes over the water.
  static const int minArmy = 20;

  /// The largest invasion force, and the most boats the hunt trains.
  static const int maxForce = 40, maxBoats = 8;

  static const int _foodFloor = 120;

  String get me => s.playerId;

  late final SettleWater _settlers = SettleWater(s, mem, key: _key, room: _room);

  void run() {
    if (!AiExperiment.on(name)) return;
    mem.urgentTechs.clear();
    mem.settleHeld.clear();
    final state = s.state;
    final v = AiView(state, me);
    if (v.myCities.isEmpty) return;
    // Everybody not on my side; of those the rivals at war.
    final side = Vision.sideOf(state, me);
    final others = {
      for (final p in state.activePlayerIds)
        if (!side.contains(p)) p,
    };
    final rivals = {
      for (final p in others)
        if (DiplomacyRules.atWar(state, me, p)) p,
    };
    if (state.fogOfWar) _markSeen(v);
    _refreshLand(v);
    final land = mem.huntLand;
    final owner = plan.targetOwner;
    final labs = owner != null && rivals.contains(owner) && plan.profile.arsenal.watchesResearchRace &&
        v.researchRace[owner]?.running?.techId == ResearchRules.victoryTech
        ? AiPlan.researchSites(v, owner, v.myCities.first.position) : const <Building>[];
    final cities = labs.isNotEmpty ? labs : plan.raceTargets(v, [
      for (final c in v.enemyCities)
        if (rivals.contains(c.ownerID)) c
    ]);
    if (cities.any((c) => _touches(land, c.position))) {
      // A rival city is in walking reach: the army goes there as usual.
      mem.huntQuiet = state.turn;
      _stop();
      return;
    }
    // Only an army that holds home goes over the water (sent early, or while
    // home is threatened, it was missed there: a player lost its realm).
    final ready = plan.phase != AiPhase.defend && v.army.length >= (minArmy * mem.knobs.seaPace).round();
    // The rival's dams on my shore: walk them, taking one after the other.
    if (ready) _takeDams(v, rivals);
    Position? goal;
    var attack = false, settle = false;
    if (cities.isNotEmpty && ready) {
      final home = v.myCities.first.position;
      if (labs.isEmpty) cities.sortSame((a, b) => a.position.manhattanDistance(home).compareTo(b.position.manhattanDistance(home)));
      goal = cities.first.position;
      attack = true;
      mem.huntQuiet = state.turn;
    } else if (_settlers.goal(v, land) case final site?) {
      // My land is full: settlers go over the water (before the search).
      goal = site;
      settle = true;
    } else if (cities.isEmpty &&
        state.fogOfWar &&
        _unfound(state, others) &&
        ((mem.huntQuiet > 0 && state.turn - mem.huntQuiet >= searchAfter * mem.knobs.seaPace) ||
            state.turn >= (scouts ? searchFrom : searchFromAlone) * mem.knobs.seaPace)) {
      // Somebody (at war or not) of whom no city is known: look for them,
      // a game is only won with everybody found.
      if (scouts) {
        // Land within sight from my shore is looked at by a walker, land
        // beyond from a boat, both at once: the walker crosses the whole
        // continent from one place to the next, and while the boat waited
        // for the last of them, a rival on an island was found very late.
        final near = _searchGoal(v, walk: true);
        if (near != null && _peek(v, near) == false) {
          // No way there: the next place (without a free walker it waits).
          mem.huntLooked.add(near);
          mem.huntPeek = null;
        }
        final kept = mem.huntSearch;
        if (kept != null && state.turn - mem.huntSearchSince > searchPatience) {
          mem.huntLooked.add(kept);
          mem.huntSearch = null;
          mem.huntSearchTurn = -1000;
        }
        goal = _searchGoal(v, walk: false);
      } else {
        goal = _searchGoal(v);
        // Land within sight from my shore is looked at by a walker.
        if (goal != null && _peek(v, goal) == true) return;
      }
      // Over narrow water a bridge leads there (and later the army). With a
      // boat to look as well, only a bridge near home: on the long walk of an
      // architect to a far one no harbour was started.
      if (goal != null && _bridge(v, goal, within: scouts ? _builderReach : null)) return;
    }
    if (goal == null) {
      _stop();
      return;
    }
    if (mem.huntGoal != goal) {
      mem.huntGoal = goal;
      mem.huntWater = null;
      mem.huntPortSite = null;
      mem.huntPortTried = false;
    }
    // Narrow water (a river) is crossed on a bridge of dams.
    if ((attack || settle) && _bridge(v, goal)) return;
    final water = _waterOf(goal);
    if (water.isEmpty) {
      _giveUp(goal, attack, settle);
      return;
    }
    final harbour = _port(v, water, goal);
    if (harbour == null) {
      if (mem.huntPortSite == null && mem.huntPortTried) _giveUp(goal, attack, settle);
      return;
    }
    _fleet(v, harbour, goal, water, attack, settle);
  }

  /// Whether of one of [others] no city is known.
  static bool _unfound(GameState state, Set<String> others) {
    final known = {
      for (final b in state.buildings)
        if (b.type == BuildingType.cityCenter) b.ownerID,
    };
    return others.any((o) => !known.contains(o));
  }

  /// Land that no boat can reach from my land: the next one (for settlers
  /// as well as for the search; an attack goes on).
  void _giveUp(Position goal, bool attack, bool settle) {
    if (attack) return;
    if (settle) {
      mem.settleBad.add(goal);
      mem.settleSite = null;
      return;
    }
    mem.huntLooked.add(goal);
    mem.huntSearch = null;
  }

  void _stop() {
    mem.huntGoal = null;
    mem.huntWater = null;
    for (final id in mem.huntBoats) {
      mem.drafted.remove(id);
    }
  }

  // ---- land and water -----------------------------------------------------------

  static int _key(int x, int y) => (x + 16384) * 32768 + (y + 16384);

  /// Whether [p] or a tile beside it is in [land].
  bool _touches(LandSet land, Position p) {
    if (land.contains(_key(p.x, p.y))) return true;
    for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      if (land.contains(_key(p.x + d.$1, p.y + d.$2))) return true;
    }
    return false;
  }

  /// The land my first city stands on (walking, over my own dams): the home
  /// of the army. Cities taken overseas are not on it, so the boats keep
  /// carrying soldiers there. Worked out again every few rounds and whenever
  /// my cities change.
  void _refreshLand(AiView v) {
    final state = s.state;
    final stamp = v.myCities.length * 100000 + v.buildingCount(BuildingType.dam);
    if (mem.huntLand.isNotEmpty && state.turn - mem.huntLandTurn < _refresh && mem.huntLandStamp == stamp) return;
    mem.huntLandTurn = state.turn;
    mem.huntLandStamp = stamp;
    final map = state.map;
    final dams = {
      for (final b in state.buildings)
        if (b.type == BuildingType.dam && b.ownerID == me) _key(b.position.x, b.position.y),
    };
    final home = v.myCities.first.position;
    // The land only depends on which tiles can be walked on, my dams and the
    // home: a new city or a harvested tile changes none of them, so the fill
    // of 100,000 tiles is not made again.
    final homeKey = _key(home.x, home.y);
    final kept = _kept[homeKey];
    if (kept != null && kept.dams.length == dams.length && kept.dams.containsAll(dams) && TileMap.sameLand(kept.map, map)) {
      _kept[homeKey] = (land: kept.land, map: map, dams: kept.dams);
      mem.huntLand = kept.land;
      return;
    }
    final land = landAround(map, dams, home);
    // Room for every country (a Europe game has 36): with fewer, the fills were thrown out before they were asked again.
    if (_kept.length >= 64) _kept.clear();
    _kept[homeKey] = (land: land, map: map, dams: dams);
    mem.huntLand = land;
  }

  /// The land last filled by [landAround] for each home, with what it was made for.
  static final Map<int, ({LandSet land, TileMap map, Set<int> dams})> _kept = {};


  /// The walkable tiles (and [dams]) connected to [home] within [_landReach] tiles.
  static LandSet landAround(TileMap map, Set<int> dams, Position home) {
    // The same breadth-first fill as ever (east, west, south, north), on
    // arrays that every search reuses: the number of the search in the upper
    // bits of a tile's cell says whether what it holds is current, the lower
    // two bits: 1 found, 2 not walkable. The result holds the same tiles.
    const reach = _landReach, side = 2 * reach + 1;
    if (_landCell.length < side * side) {
      _landCell = Uint32List(side * side);
      _landRuns = 0;
    }
    final cell = _landCell, rx = _landQx, ry = _landQy;
    // The result: a byte per tile of the box (column after column), set as the tile is found.
    final bits = Uint8List(side * side);
    final run = ++_landRuns;
    final tag = run << 2;
    final start = reach * side + reach;
    cell[start] = tag | 1;
    bits[reach * side + reach] = 1;
    rx[0] = 0;
    ry[0] = 0;
    var n = 1;
    for (var i = 0; i < n && n < _landLimit; i++) {
      final px = rx[i], py = ry[i]; // relative to home
      for (var k = 0; k < 4; k++) {
        final ax = k == 0 ? px + 1 : k == 1 ? px - 1 : px;
        final ay = k == 2 ? py + 1 : k == 3 ? py - 1 : py;
        if (ax.abs() + ay.abs() > reach) continue;
        final qi = (ay + reach) * side + (ax + reach);
        if ((cell[qi] >> 2) == run) continue; // found, or known not to be walkable
        final x = home.x + ax, y = home.y + ay;
        if (!map.isWalkableAt(x, y) && !dams.contains(_key(x, y))) {
          cell[qi] = tag | 2;
          continue;
        }
        cell[qi] = tag | 1;
        bits[(ax + reach) * side + (ay + reach)] = 1;
        rx[n] = ax;
        ry[n++] = ay;
      }
    }
    return LandSet.ofBits(home.x - reach, home.y - reach, side, side, bits, n);
  }

  /// The open water by [goal]: the water a boat can sail on (no dams) that
  /// reaches within a few tiles of it.
  Set<int> _waterOf(Position goal) {
    final cached = mem.huntWater;
    if (cached != null) return cached;
    final state = s.state;
    final map = state.map;
    final dams = {
      for (final b in state.buildings)
        if (b.type == BuildingType.dam) _key(b.position.x, b.position.y),
    };
    bool sails(int x, int y) => map.isWater(x, y) && !dams.contains(_key(x, y));
    final seen = <int>{};
    final xs = <int>[], ys = <int>[];
    // A tile is asked about once: a byte per tile of the square round the goal says it was, so that the set is not asked
    // for every neighbour. Outside the square the set answers.
    const reach = 256, side = 2 * reach + 1;
    final asked = Uint8List(side * side);
    void look(int x, int y) {
      final a = x - goal.x + reach, b = y - goal.y + reach;
      if (a >= 0 && a < side && b >= 0 && b < side) {
        if (asked[a * side + b] != 0) return;
        asked[a * side + b] = 1;
      } else if (seen.contains(_key(x, y))) {
        return;
      }
      if (!sails(x, y)) return;
      seen.add(_key(x, y));
      xs.add(x);
      ys.add(y);
    }

    for (var r = 1; r <= 16 && xs.isEmpty; r++) {
      for (var dx = -r; dx <= r; dx++) {
        for (final dy in {r - dx.abs(), -(r - dx.abs())}) {
          look(goal.x + dx, goal.y + dy);
        }
      }
    }
    for (var i = 0; i < xs.length && seen.length < _waterLimit; i++) {
      final x = xs[i], y = ys[i];
      look(x + 1, y);
      look(x - 1, y);
      look(x, y + 1);
      look(x, y - 1);
    }
    return mem.huntWater = seen;
  }

  // ---- the search ---------------------------------------------------------------

  /// With fog of war and no rival city known: the nearest land that cannot be
  /// walked to and has not been looked at yet (sampled every few tiles
  /// within reach of home), or null. With [walk] only land that is (true) or
  /// is not (false) in sight from my own shore.
  Position? _searchGoal(AiView v, {bool? walk}) {
    final state = s.state;
    final home = v.myCities.first.position;
    // What my units see now counts as looked at.
    final eyes = [
      for (final u in v.myUnits) u.position,
    ];
    final kept = walk == true ? mem.huntPeek : mem.huntSearch;
    if (kept != null && !_lookedAt(kept, eyes)) return kept;
    if (kept != null) mem.huntLooked.add(kept);
    // Nothing left to look at: asked again only now and then (land can be
    // changed by the events, and my land grows).
    if (kept == null && state.turn - (walk == true ? mem.huntPeekTurn : mem.huntSearchTurn) < _refresh) return null;
    if (walk == true) {
      mem.huntPeekTurn = state.turn;
    } else {
      mem.huntSearchTurn = state.turn;
    }
    final land = mem.huntLand;
    final map = state.map;
    // The players start on a circle round the middle of the map (as every
    // player knows): land by that circle comes first, then the nearest.
    final circle = sqrt(home.x * home.x + home.y * home.y);
    final candidates = <(double, Position)>[];
    // Samples two tiles apart: a city is never more than two from one, so a
    // sample looked at from [_lookReach] puts the city in sight too.
    const step = 2, reach = 140;
    for (var dx = -reach; dx <= reach; dx += step) {
      for (var dy = -reach; dy <= reach; dy += step) {
        final d = dx.abs() + dy.abs();
        if (d > reach) continue;
        final x = home.x + dx, y = home.y + dy;
        if (!map.isWalkableAt(x, y) || land.contains(_key(x, y))) continue;
        if (mem.huntSeen.contains(_cellOf(x, y))) continue;
        final p = Position(x: x, y: y);
        if (!_byOpenWater(map, x, y)) continue;
        if (mem.huntLooked.any((q) => q.manhattanDistance(p) <= step)) continue;
        if (eyes.any((q) => q.manhattanDistance(p) <= _lookReach)) {
          mem.huntLooked.add(p);
          continue;
        }
        final off = (sqrt(x * x + y * y) - circle).abs();
        candidates.add((d + circleWeight * off, p));
      }
    }
    candidates.sortSame((a, b) => a.$1.compareTo(b.$1));
    // Land with room for a realm before small pockets (a few are measured).
    Position? best, any;
    var sized = 0;
    var nearest = 0.0;
    for (final (score, p) in candidates) {
      if (walk != null && (_shoreSpot(p) != null) != walk) continue;
      // With the two looking apart, room counts only near the nearest place: else the boat left a small island next
      // door for wide land far behind it, and founded its port out there.
      if (walk != null && any != null && score > nearest + roomReach) break;
      if (any == null) nearest = score;
      any ??= p;
      if (_room(p, land) >= roomy) {
        best = p;
        break;
      }
      if (++sized >= _sized) break;
    }
    best ??= any;
    if (walk == true) {
      mem.huntPeek = best;
    } else {
      mem.huntSearch = best;
      mem.huntSearchSince = state.turn;
    }
    return best;
  }

  /// The tile of my land nearest [goal] from which it is in sight, or null.
  Position? _shoreSpot(Position goal) {
    final land = mem.huntLand;
    for (var r = 0; r <= _lookReach; r++) {
      for (var dx = -r; dx <= r; dx++) {
        for (final dy in {r - dx.abs(), -(r - dx.abs())}) {
          final x = goal.x + dx, y = goal.y + dy;
          if (land.contains(_key(x, y)) && s.state.map.isWalkableAt(x, y)) return Position(x: x, y: y);
        }
      }
    }
    return null;
  }

  /// How much a tile off the circle of the starts counts against a sample,
  /// per tile, beside its distance from home.
  static const double circleWeight = 2;

  /// Land of at least this many tiles has room for a realm; of the best
  /// samples this many are measured.
  static const int roomy = 80, _sized = 24;

  /// How much farther than the nearest candidate roomy land may be preferred to it (see [_searchGoal]).
  static const int roomReach = 24;

  /// The land round [p] that is not mine, counted up to [roomy] tiles.
  int _room(Position p, LandSet land) {
    final map = s.state.map;
    final seen = <int>{_key(p.x, p.y)};
    final queue = [p];
    for (var i = 0; i < queue.length && seen.length < roomy; i++) {
      final q = queue[i];
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final x = q.x + d.$1, y = q.y + d.$2;
        final k = _key(x, y);
        if (seen.contains(k) || land.contains(k) || !map.isWalkableAt(x, y)) continue;
        seen.add(k);
        queue.add(Position(x: x, y: y));
      }
    }
    return seen.length;
  }

  /// The side of a cell of [_markSeen]: from anywhere in it the whole cell is in sight.
  static const int _cell = 6;

  static int _cellOf(int x, int y) => _key((x / _cell).floor(), (y / _cell).floor());

  /// Remembers the cells my units stand in: everything in them was in sight
  /// (a rival city there would be known), so the search leaves them out.
  void _markSeen(AiView v) {
    for (final u in v.myUnits) {
      mem.huntSeen.add(_cellOf(u.position.x, u.position.y));
    }
  }

  /// Sends the fastest free land fighter to the tile of my land nearest
  /// [goal] when that lies within sight of it: true while it walks there,
  /// false when it cannot (no such tile, no way), null when no fighter is free.
  bool? _peek(AiView v, Position goal) {
    final land = mem.huntLand;
    final spot = _shoreSpot(goal);
    if (spot == null) return false;
    var walker = mem.huntWalker == null ? null : UnitPlaces.find(s.state.units, mem.huntWalker!);
    if (walker == null || walker.ownerID != me) {
      final free = [
        for (final u in v.army)
          if (!u.isNaval &&
              !u.isAir &&
              !u.isSiege &&
              u.canAct &&
              !mem.drafted.contains(u.id) &&
              mem.scouts.values.every((id) => id != u.id) &&
              land.contains(_key(u.position.x, u.position.y)))
            u,
      ]..sortSame((a, b) => a.maxActions != b.maxActions
          ? b.maxActions.compareTo(a.maxActions)
          : a.position.manhattanDistance(spot).compareTo(b.position.manhattanDistance(spot)));
      walker = free.firstOrNull;
      mem.huntWalker = walker?.id;
    }
    if (walker == null) return null;
    mem.drafted.add(walker.id);
    if (!walker.canAct || walker.position == spot) return true;
    final route = PathFinder.path(s.state, walker, spot, maxNodes: _landLimit ~/ 2);
    if (route == null) {
      mem.huntWalker = null;
      return false;
    }
    final leg = MovementRules.legEnd(s.state, walker, route);
    if (leg != null) s.move(walker.id, leg);
    return true;
  }

  /// Whether open water lies within a few tiles of ([x], [y]) straight in some direction.
  static bool _byOpenWater(TileMap map, int x, int y) {
    for (var r = 1; r <= Vision.sight; r++) {
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        if (map.isOpenWater(x + d.$1 * r, y + d.$2 * r)) return true;
      }
    }
    return false;
  }

  /// A sample of the land counts as looked at when an eye came this close:
  /// everything within half a sample step of it was then in sight.
  static const int _lookReach = Vision.sight - 4;

  bool _lookedAt(Position p, List<Position> eyes) => eyes.any((q) => q.manhattanDistance(p) <= _lookReach);

  // ---- bridges --------------------------------------------------------------------

  /// A bridge of dams is built over water at most this wide.
  static const int bridgeMax = 4;

  /// Builds a line of dams from my land to the land of [goal] where the
  /// water between is narrow: true while there is such a crossing to build
  /// (then no port is needed). With [within] only a crossing that starts that
  /// near a city of mine.
  bool _bridge(AiView v, Position goal, {int? within}) {
    final state = s.state;
    var crossing = mem.huntBridge;
    if (crossing == null || mem.huntBridgeGoal != goal || state.turn - mem.huntBridgeTurn >= _refresh) {
      crossing = _crossing(goal);
      mem.huntBridge = crossing;
      mem.huntBridgeGoal = goal;
      mem.huntBridgeTurn = state.turn;
    }
    if (crossing == null || crossing.isEmpty) return false;
    if (within != null) {
      final shore = crossing.first.$2;
      if (v.myCities.every((c) => c.position.manhattanDistance(shore) > within)) return false;
    }
    if (!state.researchOf(me).completed.contains('hydraulics')) {
      // The dams first: the research side learns them next.
      mem.urgentTechs.addAll(const ['hydraulics', 'masonry', 'mathematics']);
      return false;
    }
    Building? at(Position p) => state.getBuildingAt(p);
    // The next tile without a dam of mine; one with another building blocks the way.
    var stand = crossing.first.$2;
    Position? next;
    for (final (w, _) in crossing) {
      final b = at(w);
      if (b == null) {
        next = w;
        break;
      }
      if (b.ownerID != me || b.type != BuildingType.dam) {
        mem.huntBridge = null;
        return false;
      }
      stand = w;
    }
    if (next == null) return false; // built: the army walks over
    if (BuildRules.zoneError(state, me, BuildingType.dam, next) != null) {
      // The rival's land (or another's) has grown over the crossing: nobody builds there, look again later.
      mem.huntBridge = const [];
      return false;
    }
    var builder = _architect(v, stand);
    if (builder == null) return true;
    mem.homeBusy.add(builder.id);
    if (!builder.canAct) return true;
    if (builder.position != stand) {
      final route = PathFinder.path(state, builder, stand, maxNodes: _landLimit ~/ 2);
      if (route == null) {
        mem.huntBuilder = null;
        return true;
      }
      final leg = MovementRules.legEnd(s.state, builder, route);
      if (leg != null) s.move(builder.id, leg);
      builder = UnitPlaces.find(s.state.units, builder.id);
      if (builder == null || builder.position != stand || !builder.canAct) return true;
    }
    final cost = ResearchRules.buildCost(s.state, me, BuildingType.dam);
    if (cost.entries.every((e) => v.amount(e.key) >= e.value)) {
      s.issue(BuildOnWater(me, builder.id, BuildingType.dam, next));
    }
    return true;
  }

  /// The walkable land connected to [goal] (at most some 20 000 tiles), in the order found: two lists of numbers, read
  /// only. It depends on the goal and on where the map can be walked on, so the last few answers are kept for as long as
  /// that stays so (see [TileMap.sameLand]).
  static (List<int>, List<int>) _landAt(TileMap map, Position goal) {
    var slot = -1; // that of an older fill for this goal, to be replaced
    for (var i = 0; i < _lands.length; i++) {
      final m = _lands[i];
      if (m == null || m.$2 != goal.x || m.$3 != goal.y) continue;
      if (TileMap.sameLand(m.$1, map)) return (m.$4, m.$5);
      slot = i;
    }
    final found = <int>{Position.hashKey(goal.x, goal.y)};
    final xs = <int>[goal.x], ys = <int>[goal.y];
    for (var i = 0; i < xs.length && found.length < 20000; i++) {
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final x = xs[i] + d.$1, y = ys[i] + d.$2;
        final k = Position.hashKey(x, y);
        if (found.contains(k) || !map.isWalkableAt(x, y)) continue;
        found.add(k);
        xs.add(x);
        ys.add(y);
      }
    }
    if (slot < 0) {
      slot = _landsNext;
      _landsNext = (_landsNext + 1) % _lands.length;
    }
    _lands[slot] = (map, goal.x, goal.y, xs, ys);
    return (xs, ys);
  }

  /// Room for the goals that take turns: a late Europe game asks for some fifteen (countries take turns, each with its
  /// goal), and with too few slots every fill was thrown out before it was asked again.
  static final List<(TileMap, int, int, List<int>, List<int>)?> _lands = List.filled(32, null);
  static int _landsNext = 0;

  /// The water tiles beside the land of ([xs], [ys]), each once, in the order a
  /// walk along the land finds them (east, west, south, north of each tile).
  /// Kept for that land for as long as the water of the map stays where it is.
  static List<Position> _waterBeside(TileMap map, List<int> xs, List<int> ys) {
    final kept = _beside[xs];
    if (kept != null && TileMap.sameBy(kept.$1, map, _isWater)) return kept.$2;
    final seen = <int>{};
    final out = <Position>[];
    for (var i = 0; i < xs.length; i++) {
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final x = xs[i] + d.$1, y = ys[i] + d.$2;
        if (map.getTileAt(x, y).type != TileType.water || !seen.add(Position.hashKey(x, y))) continue;
        out.add(Position(x: x, y: y));
      }
    }
    _beside[xs] = (map, out);
    return out;
  }

  static final Expando<(TileMap, List<Position>)> _beside = Expando();
  static bool _isWater(Tile tile) => tile.type == TileType.water;

  /// The narrowest water between my land and the land of [goal] (at most
  /// [bridgeMax] tiles, the nearest to [goal] of those): the water tiles from
  /// my side over, each with the tile a builder stands on to build it (my
  /// shore first, then the dam before). Null when there is none.
  List<(Position, Position)>? _crossing(Position goal) {
    final state = s.state;
    final map = state.map;
    final land = mem.huntLand;
    final goalKey = _key(goal.x, goal.y);
    final dry = _dry[land]?[goalKey];
    if (dry != null && TileMap.sameLand(dry, map) && TileMap.sameBy(dry, map, _isWater)) return null;
    // The rival's land round the goal.
    final (xs, ys) = _landAt(map, goal);
    // The few tiles asked about are looked up in the index of the buildings by tile (a set of all of them was made for
    // every new list).
    bool built(int x, int y) => CombatRules.buildingAt(state, Position(x: x, y: y)) != null;
    // Over the water from their shore, nearest the goal first, until my shore.
    final shore = <Position>[];
    final parent = <int, Position?>{};
    // Whether only the ground decided: no building was in the way over the water and no tile of my land was reached.
    var ground = true;
    for (final p in _waterBeside(map, xs, ys)) {
      final k = Position.hashKey(p.x, p.y);
      if (built(p.x, p.y)) {
        ground = false;
        continue;
      }
      parent[k] = null;
      shore.add(p);
    }
    shore.sortSame((a, b) => a.manhattanDistance(goal).compareTo(b.manhattanDistance(goal)));
    var layer = shore;
    for (var depth = 1; depth <= bridgeMax && layer.isNotEmpty; depth++) {
      final next = <Position>[];
      for (final w in layer) {
        for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final x = w.x + d.$1, y = w.y + d.$2;
          final k = Position.hashKey(x, y);
          final mine = land.contains(_key(x, y)) && map.isWalkableAt(x, y);
          if (mine) ground = false;
          if (mine && !built(x, y)) {
            // Found: from my shore tile over to theirs.
            final out = <(Position, Position)>[];
            var stand = Position(x: x, y: y);
            Position? at = w;
            while (at != null) {
              out.add((at, stand));
              stand = at;
              at = parent[Position.hashKey(at.x, at.y)];
            }
            // A dam goes only where nobody else's land lies: water of the rival or a third player is no way over.
            if (out.every((e) => BuildRules.zoneError(state, me, BuildingType.dam, e.$1) == null)) return out;
            continue;
          }
          if (parent.containsKey(k) || map.getTileAt(x, y).type != TileType.water) continue;
          if (built(x, y)) {
            ground = false;
            continue;
          }
          parent[k] = w;
          next.add(Position(x: x, y: y));
        }
      }
      layer = next;
    }
    // Buildings only take tiles away, so there is no way over as long as the ground stays.
    if (ground) (_dry[land] ??= {})[goalKey] = map;
    return null;
  }

  /// The goals with no water narrow enough between their land and a land of mine, whatever is built, with the map that
  /// was looked at. Without this the same search over the water was made again every turn.
  static final Expando<Map<int, TileMap>> _dry = Expando();

  // ---- dams ---------------------------------------------------------------------

  /// How many soldiers march on the rival's dam line together.
  static const int damColumn = 8;

  /// Soldiers march on the rival's dams that touch my land, a column of
  /// [damColumn] on the nearest (each one taken touches my land, and the
  /// column goes on along the line; a few at a time were picked off).
  void _takeDams(AiView v, Set<String> rivals) {
    // With no rival there is no dam of one: the buildings of all opponents need not be picked out to find none.
    if (rivals.isEmpty) return;
    // Nor when no rival has a dam at all.
    if (!rivals.any((r) => TypeCounts.buildings(s.state.buildings, r, BuildingType.dam) > 0)) return;
    final land = mem.huntLand;
    final dams = [
      for (final b in v.enemyBuildings)
        if (b.type == BuildingType.dam && rivals.contains(b.ownerID) && _touches(land, b.position)) b,
    ];
    if (dams.isEmpty) return;
    final scan = MapScan(s.state);
    final used = <String>{};
    final home = v.myCities.first.position;
    dams.sortSame((a, b) => a.position.manhattanDistance(home).compareTo(b.position.manhattanDistance(home)));
    for (final dam in dams.take(1)) {
      final soldiers = [
        for (final u in v.army)
          if (!u.isNaval && !u.isAir && !u.isSiege && u.canAct && !mem.drafted.contains(u.id) && !used.contains(u.id))
            u,
      ]..sortSame(
          (a, b) => a.position.manhattanDistance(dam.position).compareTo(b.position.manhattanDistance(dam.position)));
      for (final u in soldiers.take(damColumn)) {
        used.add(u.id);
        mem.drafted.add(u.id);
        final step = scan.stepToward(u, dam.position);
        if (step != null && step != u.position) s.move(u.id, step);
      }
    }
  }

  // ---- the port -------------------------------------------------------------------

  /// My harbour on [water], or null while there is none: then an architect
  /// builds one in a city on that water, or a settler founds such a city.
  Building? _port(AiView v, Set<int> water, Position goal) {
    bool onWater(Position p) {
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final x = p.x + d.$1, y = p.y + d.$2;
        if (water.contains(_key(x, y)) && s.state.map.isOpenWater(x, y)) return true;
      }
      return false;
    }

    // A harbour whose boats are put on that water (one between two waters
    // may put them on the other).
    bool launches(Position h) {
      final spawn = NavalRules.spawnTile(s.state, h, me);
      // A full sea is for a moment; water that is closed to me stays closed.
      return spawn == null ? !NavalRules.seaIsClosed(s.state, h, me) : water.contains(_key(spawn.x, spawn.y));
    }

    final harbours = [
      for (final b in v.myBuildings)
        if (b.type == BuildingType.harbour && onWater(b.position) && launches(b.position)) b,
    ]..sortSame((a, b) => a.position.manhattanDistance(goal).compareTo(b.position.manhattanDistance(goal)));
    // A harbour far from the goal is used while a nearer one comes (the way
    // over the sea from it may be long, or beyond the search of a boat).
    final far = harbours.firstOrNull;
    // A transport boat needs more than a harbour: each step to it is urgent as soon as it is open (the last two
    // only from era III, whose era keys are not made urgent), or the boats wait for the ordinary order of research
    // while the rival sits safe behind the water.
    if (plan.playsToWin && AiExperiment.onFor('seaChain', me) && !ResearchRules.canTrain(s.state, me, UnitType.scoutBoat)) {
      mem.urgentTechs.addAll(const ['sawmilling', 'seafaring', 'forestry', 'shipbuilding']);
    }
    final farD = far == null ? 1 << 30 : far.position.manhattanDistance(goal);
    if (farD <= portReach) return far;
    if (!ResearchRules.canBuild(s.state, me, BuildingType.harbour)) {
      // The harbour first: the research side learns it next.
      mem.urgentTechs.add('fishing');
      return far;
    }
    final better = farD - portGain;
    final scan = MapScan(s.state);
    // A site for a harbour in one of my cities on that water.
    Position? site;
    var siteD = 1 << 30;
    for (final c in v.myCities) {
      final r = CityArea.radiusFor(c.level) + 1;
      for (var dx = -r; dx <= r; dx++) {
        for (var dy = -r; dy <= r; dy++) {
          final p = Position(x: c.position.x + dx, y: c.position.y + dy);
          final d = p.manhattanDistance(goal);
          if (d >= siteD || d >= better || !mem.huntLand.contains(_key(p.x, p.y)) || !onWater(p) || !launches(p)) continue;
          if (!scan.canPlace(me, BuildingType.harbour, p)) continue;
          site = p;
          siteD = d;
        }
      }
    }
    if (site != null) {
      _buildHarbour(v, site);
      return far;
    }
    // No city on that water: a settler founds one, as near the goal as my land allows.
    _foundPort(v, water, goal, better);
    return far;
  }

  /// A harbour this close to the goal is near enough.
  static const int portReach = 40;

  /// A new harbour or port city must be this much nearer the goal than the
  /// harbour there is.
  static const int portGain = 15;

  /// An architect builds the harbour at [site]: one close by, else a new one
  /// from the city nearest the site (one from far away walked for ages).
  void _buildHarbour(AiView v, Position site) {
    final cost = ResearchRules.buildCost(s.state, me, BuildingType.harbour);
    var builder = _architect(v, site);
    if (builder == null) return;
    mem.homeBusy.add(builder.id);
    if (!builder.canAct) return;
    final enough = cost.entries.every((e) => v.amount(e.key) >= e.value);
    if (builder.position.manhattanDistance(site) > 1 || !enough) {
      final route = PathFinder.path(s.state, builder, site, maxNodes: _landLimit ~/ 2);
      if (route == null) {
        mem.huntBuilder = null;
        return;
      }
      // Up to the tile before the site (building from beside it is allowed).
      final leg = MovementRules.legEnd(s.state, builder, route, stopBeforeGoal: true);
      if (leg != null) s.move(builder.id, leg);
      if (!enough) return;
      builder = UnitPlaces.find(s.state.units, builder.id);
      if (builder == null || !builder.canAct) return;
    }
    if (BuildHelper.goAndBuild(s, builder, BuildingType.harbour, site)) mem.huntBuilder = null;
  }

  /// An architect farther than this from the site is only sent when no
  /// city of mine is nearer (one is trained there instead).
  static const int _builderReach = 20;

  /// The architect of the hunt (kept from round to round): a free one near
  /// [site], else one trained in a city near it, else the nearest free one
  /// anywhere, else one trained in the nearest city. Null while it comes.
  Unit? _architect(AiView v, Position site) {
    final kept = mem.huntBuilder == null ? null : UnitPlaces.find(s.state.units, mem.huntBuilder!);
    if (kept != null && kept.ownerID == me) return kept;
    final free = [
      for (final a in v.unitsOf(UnitType.architect))
        if (!mem.homeBusy.contains(a.id) && !mem.buildSites.containsKey(a.id) && !mem.siegeArchitects.contains(a.id)) a,
    ]..sortSame((a, b) => a.position.manhattanDistance(site).compareTo(b.position.manhattanDistance(site)));
    final city = v.nearestCity(site);
    final cityNear = city != null && city.position.manhattanDistance(site) <= _builderReach;
    var builder = free.firstOrNull;
    if (builder != null && builder.position.manhattanDistance(site) > _builderReach && cityNear) builder = null;
    mem.huntBuilder = builder?.id;
    if (builder == null && city != null && v.unitCount(UnitType.architect) < v.myCities.length + 4) {
      _train(v, city.id, UnitType.architect);
    }
    return builder;
  }

  /// The open water of [water] beside [land], in the order of [water] (read only). Kept while water, land and ground
  /// stay: a turn without a site for a harbour asked the whole water again.
  static List<Position> _coast(TileMap map, Set<int> water, LandSet land) {
    final kept = _coasts[water];
    if (kept != null && identical(kept.$1, land) && TileMap.sameBy(kept.$2, map, _isWater)) return kept.$3;
    final out = <Position>[];
    for (final k in water) {
      final x = k ~/ 32768 - 16384, y = k % 32768 - 16384;
      // A harbour needs open water beside it.
      if (!map.isOpenWater(x, y)) continue;
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        if (land.contains(_key(x + d.$1, y + d.$2))) {
          out.add(Position(x: x, y: y));
          break;
        }
      }
    }
    _coasts[water] = (land, map, out);
    return out;
  }

  static final Expando<(LandSet, TileMap, List<Position>)> _coasts = Expando();

  void _foundPort(AiView v, Set<int> water, Position goal, int better) {
    final state = s.state;
    final land = mem.huntLand;
    var site = mem.huntPortSite;
    bool ok(Position p) {
      if (BuildRules.citySiteError(state, me, p) != null) return false;
      if (mem.huntPortBad.contains(p)) return false;
      if (v.myCities.any((c) => c.position.manhattanDistance(p) < 6)) return false;
      return v.enemyCities.every((c) => c.position.manhattanDistance(p) >= 8);
    }

    if (site == null || !ok(site)) {
      site = null;
      // The coast of that water within my land, nearest the goal first.
      final shore = [..._coast(state.map, water, land)];
      shore.sortSame((a, b) => a.manhattanDistance(goal).compareTo(b.manhattanDistance(goal)));
      search:
      for (final w in shore.take(400)) {
        for (var r = 1; r <= 2; r++) {
          for (var dx = -r; dx <= r; dx++) {
            for (final dy in {r - dx.abs(), -(r - dx.abs())}) {
              final p = Position(x: w.x + dx, y: w.y + dy);
              if (land.contains(_key(p.x, p.y)) && ok(p)) {
                site = p;
                break search;
              }
            }
          }
        }
      }
      mem.huntPortSite = site;
      mem.huntPortTried = true;
    }
    if (site == null || site.manhattanDistance(goal) >= better) return;
    // A settler of mine goes there (on the long way the search of the
    // settlers would give up); without one the nearest city trains one.
    var settler = mem.huntSettler == null ? null : GameState.unitById(state.units, mem.huntSettler!);
    if (settler == null || settler.ownerID != me) {
      final settlers = v.unitsOf(UnitType.settler).toList()
        ..sortSame((a, b) => a.position.manhattanDistance(site!).compareTo(b.position.manhattanDistance(site)));
      final cities = v.myCities.toList()
        ..sortSame((a, b) => a.position.manhattanDistance(site!).compareTo(b.position.manhattanDistance(site)));
      settler = settlers.firstOrNull;
      // One far away walks for ages: a city nearer the site trains a new one.
      final nearest = cities.firstOrNull?.position.manhattanDistance(site) ?? 0;
      if (settler != null && settler.position.manhattanDistance(site) > nearest + _builderReach) settler = null;
      mem.huntSettler = settler?.id;
    }
    if (settler == null) {
      final cities = v.myCities.toList()
        ..sortSame((a, b) => a.position.manhattanDistance(site!).compareTo(b.position.manhattanDistance(site)));
      for (final c in cities.take(3)) {
        if (_train(v, c.id, UnitType.settler)) return;
      }
      return;
    }
    mem.settleTargets[settler.id] = site;
    if (!settler.canAct) return;
    if (settler.position == site) {
      if (s.foundCity(settler.id)) mem.huntSettler = null;
      return;
    }
    final route = PathFinder.path(state, settler, site, maxNodes: _landLimit ~/ 2);
    if (route == null) {
      // No way there after all: the next site.
      mem.huntPortBad.add(site);
      mem.huntPortSite = null;
      return;
    }
    final leg = MovementRules.legEnd(s.state, settler, route);
    if (leg != null && s.move(settler.id, leg) && leg == site) {
      final arrived = UnitPlaces.find(s.state.units, settler.id);
      if (arrived != null && arrived.canAct && s.foundCity(settler.id)) mem.huntSettler = null;
    }
  }

  bool _train(AiView v, String buildingId, UnitType type) {
    if (!ResearchRules.canTrain(s.state, me, type)) return false;
    if (v.amount(ResourceType.food) - UnitFactory.getUnitFoodCost(type) < _foodFloor) return false;
    final extra = (UnitSpecs.of(type).upkeep * ResearchRules.upkeepFactor(s.state, me)).ceil();
    final net = UpkeepRules.netFood(s.state, me) - extra;
    if (net < 0 && v.amount(ResourceType.food) < -net * 25) return false;
    return s.train(buildingId, type, against: plan.targetOwner);
  }

  // ---- the fleet ------------------------------------------------------------------

  /// The boats of the hunt: a scout boat looks, transports carry the army
  /// ([attack]) or the settlers ([settle]) and put them ashore at [goal].
  void _fleet(AiView v, Building harbour, Position goal, Set<int> water, bool attack, bool settle) {
    final state = s.state;
    final boats = [
      for (final u in v.myUnits)
        if (u.isNaval &&
            NavalRules.capacity(u.type) > 0 &&
            water.contains(_key(u.position.x, u.position.y)) &&
            // Boats far from this port (at an old one) are left alone.
            (u.position.manhattanDistance(harbour.position) <= portReach ||
                u.position.manhattanDistance(goal) <= portReach ||
                NavalRules.cargoOf(s.state, u.id).isNotEmpty))
          u,
    ];
    mem.huntBoats
      ..clear()
      ..addAll(boats.map((b) => b.id));
    mem.drafted.addAll(mem.huntBoats);
    final defenders = v.enemyUnits.where((u) => u.isCombatUnit && u.position.manhattanDistance(goal) <= 6).length;
    // Against a real army a handful landing at a time only feeds it: a third
    // of the army (up to [maxForce]) goes over at once.
    final force = attack ? max((6 + 2 * defenders).clamp(6, 16), min((v.army.length * mem.knobs.seaFactor / 3).floor(), (maxForce * mem.knobs.seaFactor).round())) : 0;
    var room = boats.fold(0, (a, b) => a + NavalRules.capacity(b.type));
    final loaded = boats.fold(0, (a, b) => a + NavalRules.cargoOf(s.state, b.id).length);
    final party = settle ? _settlers.party(v, mem.huntLand, harbour.position) : const <Unit>[];
    final wanted = attack ? force : settle ? loaded + party.length : 1;
    if ((attack ? room < force && boats.length < (maxBoats * mem.knobs.seaFactor).round() : boats.isEmpty) && harbour.ownerID == me) {
      final type =
          attack && ResearchRules.canTrain(state, me, UnitType.cruiser) ? UnitType.cruiser : UnitType.scoutBoat;
      if (_train(v, harbour.id, type)) room += NavalRules.capacity(type);
    }
    final landing = _landing(goal, water);
    if (landing == null) return;
    final scan = MapScan(s.state);
    if (!attack && !settle) {
      // Searching: one boat sails to the land to look at it.
      final boat = boats.firstOrNull;
      if (boat == null || !boat.canAct) return;
      _sail(boat, landing.$1, scan);
      return;
    }
    // The soldiers ashore go for the city first (and make room on the shore).
    if (attack) _strike(v, goal);
    if (boats.isEmpty) return;
    final atPort = boats.where((b) => b.position.manhattanDistance(harbour.position) <= 3).toList();
    final sailing = mem.huntSailing && loaded > 0;
    if (!sailing) {
      mem.huntSailing = false;
      final waited = state.turn - mem.huntLoadStart;
      if (loaded >= min(wanted, room) ||
          (loaded >= 4 && waited >= maxWait && loaded * 2 >= wanted) ||
          (loaded >= 4 && waited >= 3 * maxWait)) {
        mem.huntSailing = true;
      } else {
        if (loaded == 0) mem.huntLoadStart = state.turn;
        // Boats wait at the port; soldiers walk there and board.
        for (final b in boats) {
          if (atPort.contains(b) || !b.canAct) continue;
          _sail(b, harbour.position, scan);
        }
        _board(v, atPort, min(wanted, room) - loaded, harbour.position, settle ? party : null);
        return;
      }
    }
    // Sail to the landing and put the soldiers ashore.
    for (final boat in boats) {
      var b = UnitPlaces.find(s.state.units, boat.id);
      if (b == null) continue;
      final cargo = NavalRules.cargoOf(s.state, b.id);
      if (cargo.isEmpty) {
        // Empty: back to the port for the next wave.
        if (b.canAct && b.position.manhattanDistance(harbour.position) > 3) {
          _sail(b, harbour.position, scan);
        }
        continue;
      }
      final near = b.position.manhattanDistance(landing.$2) <= 6;
      if (b.canAct && (!near || _shore(b.position, goal).isEmpty)) {
        // Far out: to the landing; near it: to a spot with free shore beside it.
        final to = near ? (_dropPoint(v, b, goal, water) ?? landing.$1) : landing.$1;
        _sail(b, to, scan);
        b = UnitPlaces.find(s.state.units, boat.id);
        if (b == null) continue;
      }
      // Ashore only by the rival's land, never back at the port.
      if (b.position.manhattanDistance(goal) > 14) continue;
      for (final passenger in cargo) {
        final spots = _shore(b.position, goal);
        if (spots.isEmpty) break;
        if (s.issue(Disembark(me, passenger.id, spots.first)).ok && settle) _settlers.landed(passenger, goal);
      }
    }
    if (boats.every((b) => NavalRules.cargoOf(s.state, b.id).isEmpty)) mem.huntSailing = false;
  }

  /// Moves [boat] toward [to] as far as it can this round: the whole way
  /// over the sea is searched (a long one is beyond the usual search).
  void _sail(Unit boat, Position to, MapScan scan) {
    if (!boat.canAct) return;
    final route = PathFinder.path(s.state, boat, to, maxNodes: _waterLimit);
    final step = route == null
        ? scan.stepToward(boat, to)
        : route.isEmpty
            ? null
            : MovementRules.legEnd(s.state, boat, route);
    if (step != null && step != boat.position) s.move(boat.id, step);
  }

  /// The water tile nearest [goal] with free land beside it that [boat] can
  /// sail to, out of the reach of the rival's towers if there is such a one.
  Position? _dropPoint(AiView v, Unit boat, Position goal, Set<int> water) {
    final free = NavalRules.landing(s.state, me, alone: true);
    final taken = {
      for (final u in s.state.units)
        if (u.id != boat.id) _key(u.position.x, u.position.y)
    };
    Position? fired;
    for (var r = 1; r <= 10; r++) {
      for (var dx = -r; dx <= r; dx++) {
        for (final dy in {r - dx.abs(), -(r - dx.abs())}) {
          final land = Position(x: goal.x + dx, y: goal.y + dy);
          if (!free(land)) continue;
          for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            final w = Position(x: land.x + d.$1, y: land.y + d.$2);
            final k = _key(w.x, w.y);
            if (!water.contains(k) || taken.contains(k)) continue;
            if (!v.inTowerRange(land) && !v.inTowerRange(w)) return w;
            fired ??= w;
          }
        }
      }
    }
    return fired;
  }

  /// A water tile [water] next to the land by [goal] (to sail to), and the land tile beside it.
  (Position, Position)? _landing(Position goal, Set<int> water) {
    final cached = mem.huntLanding;
    if (cached != null && cached.$3 == goal) return (cached.$1, cached.$2);
    final map = s.state.map;
    for (var r = 1; r <= 16; r++) {
      for (var dx = -r; dx <= r; dx++) {
        for (final dy in {r - dx.abs(), -(r - dx.abs())}) {
          final land = Position(x: goal.x + dx, y: goal.y + dy);
          if (!map.getTile(land).isWalkable) continue;
          for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            final w = Position(x: land.x + d.$1, y: land.y + d.$2);
            if (!water.contains(_key(w.x, w.y))) continue;
            mem.huntLanding = (w, land, goal);
            return (w, land);
          }
        }
      }
    }
    return null;
  }

  /// Free land tiles beside [boat] where a passenger can step off, nearest to [goal] first.
  List<Position> _shore(Position boat, Position goal) {
    final spots = [
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) Position(x: boat.x + d.$1, y: boat.y + d.$2),
    ].where((p) => s.state.map.getTile(p).isWalkable && NavalRules.canLandAlone(s.state, me, p)).toList();
    spots.sortSame((a, b) => a.manhattanDistance(goal).compareTo(b.manhattanDistance(goal)));
    return spots;
  }

  /// The soldiers nearest the port (or the [party] given) walk to the boats
  /// there and climb aboard.
  void _board(AiView v, List<Unit> boats, int wanted, Position port, [List<Unit>? party]) {
    if (wanted <= 0 || boats.isEmpty) return;
    final land = mem.huntLand;
    final soldiers = [
      for (final u in party ?? v.army)
        if (!u.isNaval &&
            !u.isAir &&
            !u.isSiege &&
            u.canAct &&
            !s.state.isEmbarked(u.id) &&
            !mem.drafted.contains(u.id) &&
            mem.scouts.values.every((id) => id != u.id) &&
            land.contains(_key(u.position.x, u.position.y)))
          u,
    ]..sortSame((a, b) => a.position.manhattanDistance(port).compareTo(b.position.manhattanDistance(port)));
    // The crew chosen in earlier rounds walks on (the nearest by the map are
    // not always the nearest by the road; choosing anew each round sent
    // soldiers to and fro); new soldiers fill the places left.
    final ids = {for (final u in soldiers) u.id};
    mem.huntCrew.removeWhere((id) => !ids.contains(id));
    for (final u in soldiers) {
      if (mem.huntCrew.length >= wanted) break;
      mem.huntCrew.add(u.id);
    }
    soldiers.retainWhere((u) => mem.huntCrew.contains(u.id));
    // The land tiles beside the boats with room left (one soldier each at a time).
    final piers = <Position>[];
    for (final b in boats) {
      if (NavalRules.cargoOf(s.state, b.id).length >= NavalRules.capacity(b.type)) continue;
      for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final p = Position(x: b.position.x + d.$1, y: b.position.y + d.$2);
        if (land.contains(_key(p.x, p.y)) && s.state.map.getTile(p).isWalkable) piers.add(p);
      }
    }
    if (piers.isEmpty) return;
    final scan = MapScan(s.state);
    var left = wanted;
    for (final soldier in soldiers) {
      if (left <= 0) break;
      left--;
      mem.drafted.add(soldier.id);
      var u = soldier;
      if (!boats.any((b) => b.position.manhattanDistance(u.position) <= 1)) {
        final pier = piers.reduce((a, b) => a.manhattanDistance(u.position) <= b.manhattanDistance(u.position) ? a : b);
        final step = scan.stepToward(u, pier, reserve: 1) ?? scan.stepToward(u, pier);
        if (step == null || step == u.position || !s.move(u.id, step)) continue;
        final moved = UnitPlaces.find(s.state.units, u.id);
        if (moved == null || !moved.canAct) continue;
        u = moved;
      }
      for (final b in boats) {
        if (u.position.manhattanDistance(b.position) <= 1 && s.issue(Embark(me, u.id, b.id)).ok) break;
      }
    }
  }

  /// Soldiers on the rival's land (off mine) fight their way to [goal].
  void _strike(AiView v, Position goal) {
    final land = mem.huntLand;
    final military = MilitaryModule(s, mem, plan);
    for (final u in v.army) {
      if (u.isNaval || u.isAir || s.state.isEmbarked(u.id)) continue;
      if (land.contains(_key(u.position.x, u.position.y))) continue;
      if (u.position.manhattanDistance(goal) > 20) continue;
      mem.drafted.add(u.id);
      military.strike(u.id, goal);
    }
  }
}
