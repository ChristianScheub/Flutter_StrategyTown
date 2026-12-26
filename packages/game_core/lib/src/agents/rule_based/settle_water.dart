import '../../models/map/position.dart';
import '../../models/resource/resource.dart';
import '../../models/units/unit.dart';
import '../../rules/path_finder.dart';
import '../agent_session.dart';
import 'ai_memory.dart';
import 'ai_profile.dart';
import 'ai_view.dart';
import 'expansion_module.dart';
import 'land_set.dart';
import '../../models/same_sort.dart';

/// Settling over water: what the hunt over the water (see HuntModule) does
/// for settlers when my own land is full. A settler that finds no site on
/// the land my cities stand on waits a few rounds; then the free land behind
/// water nearest to my cities is the goal. Narrow water is bridged with dams,
/// wider water is crossed in a boat from a harbour, and the settler goes
/// aboard with a small escort and founds its city on the other shore.
///
/// This class chooses the goal and the passengers; the way over the water
/// is the hunt's.
///
/// The same goes when the land my cities stand on is poor in resources (a
/// small island): the settlers do not found a second city there but go over
/// the water to richer land. (The first settler has to found its city where
/// it stands: a harbour and a boat need one.)
class SettleWater {
  final AgentSession s;
  final AiMemory mem;

  /// The key of a tile in the land set, and the free land round a tile
  /// (up to the size that has room for a realm), both of the hunt.
  final int Function(int x, int y) key;
  final int Function(Position p, LandSet land) room;

  SettleWater(this.s, this.mem, {required this.key, required this.room});

  static const name = 'settleWater';

  /// A settler waits this many rounds for a site on my land before it is
  /// shipped; sites are looked for again at most this often.
  static const int waitRounds = 6, _every = 25;

  /// Sites are looked for this far from my cities, on a grid of this step.
  static const int reach = 40, _step = 3;

  /// Land of at least this many tiles is worth a city; of the nearest sites
  /// this many are measured.
  static const int minRoom = 40, _measured = 24;

  /// Soldiers that go with the settlers, and settlers shipped at once.
  static const int escorts = 2, maxSettlers = 2;

  /// Land of at most this many tiles can be poor; it is when it holds fewer
  /// than [minResources] resource tiles, or no wood or no stone and iron.
  static const int smallLand = 600, minResources = 8;

  /// Whether the land my cities stand on is a small one without resources
  /// to live from (worked out again with the land).
  bool poor(LandSet land) {
    if (mem.homePoorTurn == mem.huntLandTurn) return mem.homePoor;
    mem.homePoorTurn = mem.huntLandTurn;
    if (land.length > smallLand) return mem.homePoor = false;
    var wood = 0, ore = 0, all = 0;
    for (final k in land.keys) {
      final t = s.state.map.getTileAt(k ~/ 32768 - 16384, k % 32768 - 16384);
      switch (t.resourceType) {
        case ResourceType.wood:
          wood++;
        case ResourceType.stone || ResourceType.iron:
          ore++;
        case ResourceType.food:
          break;
        default:
          continue;
      }
      all++;
    }
    return mem.homePoor = all < minResources || wood == 0 || ore == 0;
  }

  /// Settlers of mine on my land that have no site and no way to go (on
  /// poor land: every settler that has not left yet).
  List<Unit> idle(AiView v, LandSet land) {
    final any = poor(land);
    return [
      for (final u in v.unitsOf(UnitType.settler))
        if (u.canAct &&
            !s.state.isEmbarked(u.id) &&
            (any || !mem.settleTargets.containsKey(u.id)) &&
            land.contains(key(u.position.x, u.position.y)))
          u,
    ];
  }

  bool _aboard(AiView v) => v.unitsOf(UnitType.settler).any((u) => s.state.isEmbarked(u.id));

  /// Whether a settler is waiting for a way over the water or is on its way.
  bool _active(AiView v, LandSet land) =>
      AiExperiment.on(name) &&
      ((_waiting(land) && idle(v, land).isNotEmpty) || _aboard(v));

  bool _waiting(LandSet land) => poor(land) || mem.noSiteRounds(s.state.turn) >= waitRounds * mem.knobs.seaPace;

  /// The free land over the water the settlers go to, or null when none
  /// waits or none is known. A site on land that can be walked to (a bridge
  /// was built) is only given to the settlers as their target.
  Position? goal(AiView v, LandSet land) {
    if (!_active(v, land)) return null;
    final expansion = ExpansionModule(s, mem);
    bool ok(Position p) =>
        expansion.siteOk(p, v) &&
        !mem.settleBad.any((q) => q.manhattanDistance(p) <= 2) &&
        !mem.settleTargets.values.any((t) => t.manhattanDistance(p) < ExpansionModule.minDistToOwnCity);
    var site = mem.settleSite;
    if (site == null || !ok(site)) {
      site = null;
      final turn = s.state.turn;
      if (turn - mem.settleSiteTurn < _every) return null;
      mem.settleSiteTurn = turn;
      site = _nearest(v, land, ok);
      mem.settleSite = site;
    }
    if (site == null) return null;
    if (!land.contains(key(site.x, site.y))) {
      // Poor land: the settlers wait for the way over (and found no city on it).
      if (poor(land)) mem.settleHeld.addAll(idle(v, land).map((u) => u.id));
      return site;
    }
    // Land that can be walked to: the settlers walk there.
    for (final u in idle(v, land)) {
      if (PathFinder.path(s.state, u, site, maxNodes: 40000) == null) {
        mem.settleBad.add(site);
        mem.settleSite = null;
        return null;
      }
      mem.settleTargets[u.id] = site;
    }
    return null;
  }

  /// The nearest site to one of my cities with room for a realm (or any on
  /// land that is walked to).
  Position? _nearest(AiView v, LandSet land, bool Function(Position) ok) {
    final found = <int, (int, Position)>{};
    for (final c in v.myCities) {
      for (var dx = -reach; dx <= reach; dx += _step) {
        for (var dy = -reach; dy <= reach; dy += _step) {
          final d = dx.abs() + dy.abs();
          if (d > reach) continue;
          final p = Position(x: c.position.x + dx, y: c.position.y + dy);
          final k = key(p.x, p.y);
          if ((found[k]?.$1 ?? d + 1) <= d || !ok(p)) continue;
          found[k] = (d, p);
        }
      }
    }
    final sorted = found.values.toList()..sortSame((a, b) => a.$1.compareTo(b.$1));
    for (final (_, p) in sorted.take(_measured)) {
      if (land.contains(key(p.x, p.y)) || (room(p, land) >= minRoom && (!poor(land) || _resourcesNear(p) >= 3))) return p;
    }
    return null;
  }

  /// Resource tiles within four tiles of [p].
  int _resourcesNear(Position p) {
    var n = 0;
    for (var dx = -4; dx <= 4; dx++) {
      for (var dy = -4 + dx.abs(); dy <= 4 - dx.abs(); dy++) {
        final r = s.state.map.getTileAt(p.x + dx, p.y + dy).resourceType;
        if (r == ResourceType.wood || r == ResourceType.stone || r == ResourceType.iron || r == ResourceType.food) n++;
      }
    }
    return n;
  }

  /// The settlers that go in the boat from [port] and the soldiers that go
  /// with them: the units that are to board.
  List<Unit> party(AiView v, LandSet land, Position port) {
    int byPort(Unit a, Unit b) => a.position.manhattanDistance(port).compareTo(b.position.manhattanDistance(port));
    final settlers = idle(v, land)..sortSame(byPort);
    if (settlers.isEmpty) return const [];
    final guards = [
      for (final u in v.army)
        if (!u.isNaval &&
            !u.isAir &&
            !u.isSiege &&
            u.canAct &&
            !s.state.isEmbarked(u.id) &&
            !mem.drafted.contains(u.id) &&
            mem.scouts.values.every((id) => id != u.id) &&
            land.contains(key(u.position.x, u.position.y)))
          u,
    ]..sortSame(byPort);
    return [...settlers.take(maxSettlers + mem.knobs.seaBase), ...guards.take(escorts + mem.knobs.seaBase)];
  }

  /// A settler that has landed goes for [site].
  void landed(Unit passenger, Position site) {
    if (passenger.type == UnitType.settler) mem.settleTargets[passenger.id] = site;
  }
}
