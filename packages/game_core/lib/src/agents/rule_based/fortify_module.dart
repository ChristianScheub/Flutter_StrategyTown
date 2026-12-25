import '../../rules/combat_rules.dart';
import '../../rules/movement_rules.dart';
import '../../models/buildings/building.dart';
import '../../models/map/position.dart';
import '../../models/map/tile.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../rules/build_rules.dart';
import '../../rules/city_area.dart';
import '../../rules/research_rules.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_view.dart';
import 'build_helper.dart';
import '../../rules/path_finder.dart';
import 'fort_memory.dart';
import 'ring_planner.dart';
import 'unit_places.dart';
import '../../models/same_sort.dart';

/// Walls itself in (a turtle): a closed ring of walls round its capital, then
/// round its other cities, and towers behind the wall that cover it.
///
/// The ring is not a circle or a square but follows the land: [RingPlanner]
/// works out the cheapest closed line of walls on the real map, through a
/// forest or a field if it must, round farms and houses (an enemy takes
/// those at once, only a wall has to be broken down), and uses water and
/// mountains as they are. Cities that lie near each other get one ring.
///
/// The work is kept together so that it gets finished: one ring at a time,
/// the capital first; a crew of architects keeps its job from round to round
/// and builds along the line instead of running about; a ring is checked
/// closed on the map, not by counting walls. A city that cannot be walled in
/// (land of another player in the way, a ring of more than
/// [RingPlanner.maxTiles] walls) is left to the towers of the defence.
/// Own walls do not block own units. What is built is held back by
/// [reserve], so the economy is not starved.
class FortifyModule {
  final AgentSession s;
  final AiMemory mem;
  final AiPlan plan;

  FortifyModule(this.s, this.mem, this.plan);

  static const reserve = {
    ResourceType.wood: 100,
    ResourceType.stone: 80,
    ResourceType.iron: 40,
    ResourceType.food: 80,
  };

  /// Architects that work on the walls at once, and how many more a turtle
  /// trains while a ring is still to be built.
  static const crewSize = 3, extraArchitects = 2;

  /// Cities that lie this near each other (tiles) share a ring.
  static const groupGap = 8;

  /// The most cities in one ring.
  static const groupMax = 4;

  /// Rings a turtle keeps at once (closed ones and the one it builds): the
  /// capital and the cities that need it most, not every city. The architects
  /// are needed for the towers and barracks of the front and the siege too.
  static const maxRings = 3;

  /// A city added to a ring may cost at most this many more walls.
  static const groupExtraWalls = 22;

  /// Rounds after which a plan is worked out again (the land and the
  /// buildings change), and how often the rings that stand are looked at.
  static const replanEvery = 30, recheckEvery = 5;

  /// Rounds a city is left alone after no ring was found for it, and a
  /// tile after a builder could not use it.
  static const failedFor = 60, blockedFor = 30;

  /// Rounds in a row an architect may get no nearer to its tile.
  static const patience = 4;

  /// Rings looked for at most per round.
  static const triesPerRound = 3;

  /// Whether one [type] can be paid now and leave the [reserve] (asked again
  /// before each build: the walls of this round are paid already).
  bool _affordable(BuildingType type) {
    if (!ResearchRules.canBuild(s.state, s.playerId, type)) return false;
    final cost = ResearchRules.buildCost(s.state, s.playerId, type);
    final stores = s.state.getPlayerResources(s.playerId);
    return cost.entries.every((e) => stores.getAmount(e.key) - e.value >= (reserve[e.key] ?? 0));
  }

  FortMemory get _fort => mem.fort;

  void run() {
    if (!plan.economyGate || s.state.turn < 20) return;
    final v = AiView(s.state, s.playerId);
    if (v.myCities.isEmpty) return;
    final wall = _affordable(BuildingType.wall);
    final tower = _affordable(BuildingType.defensiveTower);
    if (!wall && !tower) return;
    final turn = s.state.turn;
    final mine = {for (final c in v.myCities) c.id: c};
    _recheck(mine, turn);
    if (_fort.job.isNotEmpty) _checkJob(mine);
    if (_fort.job.isEmpty && wall) _chooseJob(v, mine, turn);
    if (_fort.job.isNotEmpty) {
      if (wall) {
        _buildJob(v, mine, turn);
        // The last wall may have closed the ring: note it now.
        if (_fort.job.isNotEmpty) _checkJob(mine);
      }
    } else if (tower) {
      _buildTowers(v, mine, turn);
    }
  }

  // ---- what stands -------------------------------------------------------------------

  List<Building> _cities(Iterable<String> ids, Map<String, Building> mine) =>
      [for (final id in ids) if (mine[id] != null) mine[id]!];

  /// Every few rounds: the rings known to be closed still are, and no city
  /// has outgrown its ring (then it is walled in anew, the old wall is used
  /// as far as it fits).
  void _recheck(Map<String, Building> mine, int turn) {
    if (turn - _fort.checkTurn < recheckEvery) return;
    _fort.checkTurn = turn;
    _fort.blockedUntil.removeWhere((_, until) => until <= turn);
    _fort.failedUntil.removeWhere((_, until) => until <= turn);
    for (final key in _fort.closed.keys.toList()) {
      final ring = _fort.closed[key]!;
      final cities = _cities(ring.cities, mine);
      if (cities.length != ring.cities.length ||
          RingPlanner.outgrown(s.state, cities, ring.interiors) ||
          !RingPlanner.isClosed(s.state, s.playerId, cities)) {
        _fort.closed.remove(key);
      }
    }
  }

  /// The ring of the job: closed now, or lost a city.
  void _checkJob(Map<String, Building> mine) {
    final cities = _cities(_fort.job, mine);
    if (cities.length != _fort.job.length) {
      _clearJob();
      return;
    }
    if (RingPlanner.isClosed(s.state, s.playerId, cities)) {
      _fort.closed[_fort.job.first] = ClosedRing(List.of(_fort.job), Map.of(_fort.interiors));
      _clearJob();
    }
  }

  void _clearJob() {
    _fort.job = const [];
    _fort.plan = const [];
    _fort.interiors = const {};
    _fort.planTurn = -1000;
    _fort.site.clear();
  }

  // ---- choosing a ring -----------------------------------------------------------------

  /// The next city to wall in: the capital first, then the most exposed. A
  /// near city goes into the same ring as long as that stays cheap.
  void _chooseJob(AiView v, Map<String, Building> mine, int turn) {
    if (_fort.closed.length >= maxRings) return;
    final covered = {for (final r in _fort.closed.values) ...r.cities};
    final open = [
      for (final c in v.myCities)
        if (!covered.contains(c.id) && (_fort.failedUntil[c.id] ?? 0) <= turn) c,
    ];
    if (open.isEmpty) return;
    final capital = CityArea.capitalOf(s.state, s.playerId);
    open.sortSame((a, b) {
      if (a.id == capital?.id) return -1;
      if (b.id == capital?.id) return 1;
      return v.citySafety(a).compareTo(v.citySafety(b));
    });
    var tries = 0;
    for (final seed in open) {
      if (tries++ >= triesPerRound) break;
      final found = _grow(seed, open);
      if (found == null) {
        _fort.failedUntil[seed.id] = turn + failedFor;
        continue;
      }
      _fort.job = [for (final c in found.$1) c.id];
      _fort.plan = found.$2.tiles;
      _fort.interiors = found.$2.interiors;
      _fort.planTurn = turn;
      _fort.site.clear();
      return;
    }
  }

  Set<Position> get _avoid => _fort.blockedUntil.keys.toSet();

  (List<Building>, RingPlan)? _grow(Building seed, List<Building> pool) {
    var members = [seed];
    var best = RingPlanner.plan(s.state, s.playerId, members, avoid: _avoid);
    if (best == null) return null;
    while (members.length < groupMax) {
      Building? next;
      var nextDistance = 1 << 30;
      for (final c in pool) {
        if (members.contains(c)) continue;
        for (final m in members) {
          final d = m.position.manhattanDistance(c.position);
          if (d <= groupGap && d < nextDistance) {
            next = c;
            nextDistance = d;
          }
        }
      }
      if (next == null) break;
      final together = [...members, next];
      final ring = RingPlanner.plan(s.state, s.playerId, together, avoid: _avoid);
      if (ring == null || ring.tiles.length > best!.tiles.length + groupExtraWalls) break;
      members = together;
      best = ring;
    }
    return (members, best!);
  }

  // ---- building the ring --------------------------------------------------------------

  bool _placeable(Position p) =>
      s.state.map.getTile(p).canBuildDefenceOn &&
      BuildRules.zoneError(s.state, s.playerId, BuildingType.wall, p) == null;

  bool _stands(Position p) {
    // From the index by tile: asked for every tile of the plan, and a late game has ~17 000 buildings.
    final buildings = s.state.buildings;
    return CombatRules.buildingPlacesWithin(buildings, p, 0)
        .any((i) => buildings[i].ownerID == s.playerId && Tile.isDefence(buildings[i].type));
  }

  /// The plan is worked out again when it is old, when a tile of it cannot
  /// be built on any more, or when all of it stands and the ring is not closed.
  void _replan(Map<String, Building> mine, int turn) {
    final cities = _cities(_fort.job, mine);
    final stale = turn - _fort.planTurn >= replanEvery ||
        _fort.plan.any((p) => _fort.blockedUntil.containsKey(p) || (!_stands(p) && !_placeable(p))) ||
        _fort.plan.every(_stands);
    if (!stale) return;
    final ring = RingPlanner.plan(s.state, s.playerId, cities, avoid: _avoid);
    if (ring == null) {
      // No ring any more: the city is left to the towers for a while.
      for (final id in _fort.job) {
        _fort.failedUntil[id] = turn + failedFor;
      }
      _clearJob();
      return;
    }
    _fort.plan = ring.tiles;
    _fort.interiors = ring.interiors;
    _fort.planTurn = turn;
  }

  void _buildJob(AiView v, Map<String, Building> mine, int turn) {
    _replan(mine, turn);
    if (_fort.job.isEmpty) return;
    final missing = [for (final p in _fort.plan) if (!_stands(p) && _placeable(p)) p];
    if (missing.isEmpty) return;
    final cities = _cities(_fort.job, mine);
    final centre = cities.first.position;
    final taken = <Position>{};
    for (final a in _crewFor(v, centre)) {
      if (missing.isEmpty || !_affordable(BuildingType.wall)) break;
      if (v.visibleEnemyUnits.any((u) => u.isCombatUnit && u.position.manhattanDistance(a.position) <= 6)) continue;
      var site = _fort.site[a.id];
      if (site == null || !missing.contains(site) || taken.contains(site)) {
        final free = [for (final p in missing) if (!taken.contains(p)) p]
          ..sortSame((x, y) => x.manhattanDistance(a.position).compareTo(y.manhattanDistance(a.position)));
        if (free.isEmpty) break;
        site = free.first;
        _fort.lastDistance.remove(a.id);
        _fort.noProgress.remove(a.id);
      }
      _fort.site[a.id] = site;
      taken.add(site);
      mem.homeBusy.add(a.id);
      final built = BuildHelper.goAndBuild(s, a, BuildingType.wall, site);
      if (built) {
        _fort.site.remove(a.id);
        _fort.noProgress.remove(a.id);
        _fort.lastDistance.remove(a.id);
        missing.remove(site);
        _stepOn(a, missing, taken);
        continue;
      }
      _watch(a, site, turn);
    }
  }

  /// A wall costs one of the two action points of an architect: with the other
  /// it walks toward the next tile, so that it can build there at the start of
  /// the next round (a ring tile is two steps from the next one).
  void _stepOn(Unit built, List<Position> missing, Set<Position> taken) {
    final now = UnitPlaces.find(s.state.units, built.id);
    if (now == null || now.actionsLeft <= 0) return;
    final free = [for (final p in missing) if (!taken.contains(p)) p]
      ..sortSame((x, y) => x.manhattanDistance(now.position).compareTo(y.manhattanDistance(now.position)));
    if (free.isEmpty) return;
    final next = free.first;
    final route = PathFinder.path(s.state, now, next);
    if (route == null || route.isEmpty) return;
    final leg = MovementRules.legEnd(s.state, now, route);
    if (leg != null && s.move(now.id, leg)) {
      _fort.site[now.id] = next;
      taken.add(next);
    }
  }

  /// An architect that got no nearer to its tile for [patience] rounds
  /// leaves it: the tile is kept out of the plan for a while.
  void _watch(Unit a, Position site, int turn) {
    final now = UnitPlaces.find(s.state.units, a.id);
    final distance = (now ?? a).position.manhattanDistance(site);
    final before = _fort.lastDistance[a.id];
    _fort.lastDistance[a.id] = distance;
    if (before != null && distance >= before) {
      final stuck = (_fort.noProgress[a.id] ?? 0) + 1;
      _fort.noProgress[a.id] = stuck;
      if (stuck >= patience) {
        _fort.blockedUntil[site] = turn + blockedFor;
        _fort.site.remove(a.id);
        _fort.noProgress.remove(a.id);
        _fort.lastDistance.remove(a.id);
      }
    } else {
      _fort.noProgress.remove(a.id);
    }
  }

  /// The architects for the walls: those that have the job already, then the
  /// nearest free ones, [crewSize] at most.
  List<Unit> _crewFor(AiView v, Position centre) {
    final all = v.unitsOf(UnitType.architect).where((a) => a.canAct && !mem.homeBusy.contains(a.id)).toList();
    final alive = {for (final a in v.unitsOf(UnitType.architect)) a.id};
    _fort.crew.removeWhere((id) => !alive.contains(id));
    // One architect stays free for the front and the siege (unless it is the only one).
    final limit = (alive.length - 1).clamp(1, crewSize);
    final crew = [for (final a in all) if (_fort.crew.contains(a.id)) a].take(limit).toList();
    final spare = [for (final a in all) if (!_fort.crew.contains(a.id)) a]
      ..sortSame((a, b) => a.position.manhattanDistance(centre).compareTo(b.position.manhattanDistance(centre)));
    for (final a in spare) {
      if (crew.length >= limit) break;
      crew.add(a);
      _fort.crew.add(a.id);
    }
    return crew;
  }

  // ---- towers behind the walls ----------------------------------------------------------

  /// With no ring to build: a tower behind a closed wall where one is
  /// lacking (a tower reaches 5 tiles, so one covers a stretch of wall).
  void _buildTowers(AiView v, Map<String, Building> mine, int turn) {
    if (turn - _fort.towerTurn < 2) return;
    _fort.towerTurn = turn;
    for (final ring in _fort.closed.values) {
      final cities = _cities(ring.cities, mine);
      if (cities.length != ring.cities.length) continue;
      final sites = RingPlanner.towerSites(s.state, s.playerId, cities)
          .where((p) => !_fort.blockedUntil.containsKey(p))
          .toList();
      if (sites.isEmpty) continue;
      final site = sites.first;
      final free = v.unitsOf(UnitType.architect).where((a) => a.canAct && !mem.homeBusy.contains(a.id)).toList()
        ..sortSame((a, b) => a.position.manhattanDistance(site).compareTo(b.position.manhattanDistance(site)));
      if (free.isEmpty) return;
      final a = free.first;
      if (!_affordable(BuildingType.defensiveTower)) return;
      if (v.visibleEnemyUnits.any((u) => u.isCombatUnit && u.position.manhattanDistance(a.position) <= 6)) return;
      mem.homeBusy.add(a.id);
      if (!BuildHelper.goAndBuild(s, a, BuildingType.defensiveTower, site)) _watch(a, site, turn);
      return;
    }
  }
}
