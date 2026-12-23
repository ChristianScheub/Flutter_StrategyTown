import 'dart:math';
import 'dart:typed_data';

import '../../models/buildings/building.dart';
import '../../models/game/diplomacy.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/map/tile_map.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/territory.dart';
import '../../rules/territory_rules.dart';
import 'ai_levels.dart';
import 'ai_memory.dart';
import 'ai_plan.dart';
import 'ai_profile.dart';
import 'ai_threat.dart';
import 'ai_view.dart';

/// Whom an army can get to by land, with the borders as they are (see [IdleArmy.reachOf]). The army is taken apart into
/// the areas its fighters stand in: a part of it may be shut in (a tile of my own enclosed by a neighbour, where the
/// rules put troops moved out of foreign land) while the rest fights.
class LandReach {
  LandReach(this.turn, this.key, this.wars, this.cities, this.borders, this.shutBorders, this.army, this.shut, this.complete, this.opens);

  /// When it was worked out, and for which wars and closed borders.
  final int turn;
  final String key;

  /// Players at war with me whose land some part of the army can walk to.
  final Set<String> wars;

  /// The city tiles of those players that fighters of mine can walk to (by tile key).
  final Set<int> cities;

  /// Players whose closed land (peace or a pact) borders any area of mine.
  final Set<String> borders;

  /// Those bordering an area with fighters and no enemy in it: a war on one of them gives these fighters work.
  final Set<String> shutBorders;

  /// Fighters looked at, and how many of them stand in an area without an enemy.
  final int army, shut;

  /// Whether the whole way was looked at; false on a map too large for it (then nothing is concluded).
  final bool complete;

  /// Per player at peace with me: the fighters shut in now who could walk to an enemy if its land were open.
  final Map<String, int> opens;

  /// Whether at least half of the army has no enemy to walk to.
  bool get mostlyShut => army > 0 && shut * 2 >= army;
}

/// An army with nothing to do. A war only keeps an army busy when its enemy can be reached: with borders closed to
/// players at peace (and the sea), a war against somebody behind a third country left the army standing at the border for
/// good, while the rule of one war at a time kept it from any other. What follows, for the players that play to
/// win (Hard and up, computer countries and the autopilot alike):
///
/// * the target of the attack is an enemy that can be walked to ([preferReachable]),
/// * with no enemy in reach of most of the army, war is declared on a neighbour clearly weaker ([warTarget]; pacts, alliances, treaties and
///   friendship are kept by the caller as before),
/// * an army shut off from its war by a third country asks that country for the right of passage ([passageFrom]) and
///   offers the enemy peace ([shutByPeace]),
/// * with no enemy in reach, no more soldiers are trained than the neighbours justify ([enoughSoldiers]).
///
/// The part 'idleArmy' of [AiExperiment] switches it all off.
class IdleArmy {
  IdleArmy._();

  /// The smallest army that counts as standing idle (as the boredom war asks for).
  static const minArmy = 12;

  /// The army that is kept without an enemy in reach, whatever the neighbours have.
  static const baseArmy = 10, armyPerCity = 4;

  /// The army kept against a neighbour at peace: enough to be clearly the stronger.
  static const keepOverNeighbour = 1.3;

  /// How much stronger I must be than a neighbour to start a war for the idle army, and how much less for every
  /// [waitStep] rounds it has stood idle (never below [boldest]).
  static const edge = 1.2, edgePerWait = 0.1, boldest = 1.0;
  static const waitStep = 30;

  /// Rounds a reach is kept for while the wars and borders stay the same.
  static const reachLasts = 8;

  /// The most tiles one reach looks at.
  static const maxTiles = 120000;

  /// The most tiles looked at to see where one right of passage would lead.
  static const maxPassageTiles = 30000;

  static bool applies(AiProfile profile, String me) =>
      profile.has(AiLevels.playsToWin) && AiExperiment.on('idleArmy') && !AiExperiment.oldWar.contains(me);

  /// Whether most of the army of [v] has no enemy it can walk to and none is at the door. Notes since when in [mem].
  static bool idle(AiView v, AiMemory mem, AiProfile profile) {
    if (!applies(profile, v.me)) return false;
    final reach = v.army.length >= minArmy && v.myCities.isNotEmpty ? reachOf(v, mem) : null;
    final stands = reach != null && reach.complete && reach.mostlyShut && v.threatsNear(radius: 7).isEmpty;
    if (!stands) {
      mem.idleSince = null;
      return false;
    }
    mem.idleSince ??= v.turn;
    return true;
  }

  /// The attack target: [owner], unless I am at war with it, cannot walk to it and can walk to another enemy (then the
  /// one with the weakest defence of those).
  static String? preferReachable(AiView v, AiMemory mem, AiProfile profile, String? owner) {
    if (owner == null || !applies(profile, v.me) || !DiplomacyRules.atWar(v.state, v.me, owner)) return owner;
    final reach = reachOf(v, mem);
    if (!reach.complete || reach.wars.isEmpty || reach.wars.contains(owner)) return owner;
    String? best;
    var bestDefence = double.infinity;
    for (final id in reach.wars.toList()..sort()) {
      final defence = v.defenceOf(id);
      if (defence < bestDefence) {
        best = id;
        bestDefence = defence;
      }
    }
    return best;
  }

  /// The cities of [owner] no fighter of mine can walk to, when it has others that they can: no goal for a campaign.
  static Set<Position> shutCities(AiView v, AiMemory mem, AiProfile profile, String? owner) {
    if (owner == null || !applies(profile, v.me) || !DiplomacyRules.atWar(v.state, v.me, owner)) return const {};
    final reach = reachOf(v, mem);
    if (!reach.complete) return const {};
    final shut = <Position>{}, open = <Position>{};
    for (final c in v.citiesOf(owner)) {
      (reach.cities.contains(_key(c.position.x, c.position.y)) ? open : shut).add(c.position);
    }
    return open.isEmpty ? const {} : shut;
  }

  /// The neighbour to ask for a right of passage: the one behind whose land an enemy waits for the most shut-in
  /// fighters, or null.
  static String? passageFrom(AiView v, AiMemory mem, AiProfile profile) {
    if (!applies(profile, v.me) || !AiExperiment.on('idlePassage') || v.opponents.isEmpty) return null;
    final reach = reachOf(v, mem);
    if (!reach.complete) return null;
    String? best;
    var most = 0;
    for (final id in reach.opens.keys.toList()..sort()) {
      if (reach.opens[id]! > most) {
        best = id;
        most = reach.opens[id]!;
      }
    }
    return best;
  }

  /// The wars no fighter can walk to because the land of a third player lies between (not the sea).
  static List<String> shutByPeace(AiView v, AiMemory mem, AiProfile profile) {
    if (!applies(profile, v.me) || !AiExperiment.on('idlePeace') || v.opponents.isEmpty) return const [];
    final reach = reachOf(v, mem);
    final from = v.army.firstOrNull?.position;
    if (!reach.complete || from == null || v.threatsNear(radius: 7).isNotEmpty) return const [];
    // The dams are the same for every enemy: listed once, when the first one is asked about.
    late final dams = [
      for (final b in v.state.buildings)
        if (b.type == BuildingType.dam) _key(b.position.x, b.position.y),
    ].join(',');
    return [
      for (final id in v.opponents.toList()..sort())
        if (!reach.wars.contains(id))
          if (v.citiesOf(id).firstOrNull case final city?)
            if (_byTerrain(v, mem, from, id, city.position, dams)) id,
    ];
  }

  /// Whether [city] of [id] can be walked to from [from] over the terrain alone ([AiPlan.landReachable], which holds too
  /// few answers for every country to find its own again): kept in [mem] while the start, the goal, the dams and the tiles
  /// that can be walked on stay the same, which is all the answer is made of.
  static bool _byTerrain(AiView v, AiMemory mem, Position from, String id, Position city, String dams) {
    final map = v.state.map;
    final last = mem.terrainReach[id];
    if (last != null && last.$2 == from && last.$3 == city && last.$4 == dams && (identical(last.$1, map) || TileMap.sameLand(last.$1, map))) {
      return last.$5;
    }
    final reaches = AiPlan.landReachable(v, from, [city])[AiPlan.tileKey(city)] == true;
    mem.terrainReach[id] = (map, from, city, dams, reaches);
    return reaches;
  }

  /// The neighbour to declare war on because the army stands idle ([idle] must hold), or null: the one I am clearly
  /// stronger than by the most, by my strength [mine] and [strengthOf] the others.
  static String? warTarget(AiView v, AiMemory mem, double mine, double Function(String) strengthOf) {
    final since = mem.idleSince;
    if (since == null || mine <= 0) return null;
    final needed = max(boldest, edge - edgePerWait * ((v.turn - since) ~/ waitStep));
    final reach = reachOf(v, mem);
    String? best;
    var bestOdds = 0.0;
    for (final id in reach.shutBorders.toList()..sort()) {
      if (v.state.isEliminated(id) || DiplomacyRules.declareWarError(v.state, v.me, id) != null) continue;
      final theirs = strengthOf(id);
      final odds = theirs <= 0 ? double.maxFinite : mine / theirs;
      if (odds >= needed && odds > bestOdds) {
        best = id;
        bestOdds = odds;
      }
    }
    return best;
  }

  /// Whether the idle army is large enough: at least what every neighbour across a closed border justifies (more than
  /// [keepOverNeighbour] times a neighbour at peace, as many as a pact partner).
  static bool enoughSoldiers(AiView v, AiMemory mem, AiProfile profile, Posture posture) {
    if (posture == Posture.defensive || !idle(v, mem, profile)) return false;
    var keep = baseArmy + armyPerCity * v.myCities.length;
    final borders = reachOf(v, mem).borders;
    for (final id in borders) {
      final pact = v.state.diplomacy.status(v.me, id) == DiplomaticStatus.pact;
      final wanted = (_fightersOf(v, mem, id) * (pact ? 1.0 : keepOverNeighbour)).ceil();
      if (wanted > keep) keep = wanted;
    }
    return v.army.length >= keep;
  }

  /// The fighters of [id]: all of them without fog of war; with it those in sight or the most seen before, and one like
  /// mine when none ever was.
  static int _fightersOf(AiView v, AiMemory mem, String id) {
    if (v.state.fogOfWar) {
      final seen = max(v.armySizeOf(id), mem.seenArmies[id]?.$2.round() ?? 0);
      return seen > 0 ? seen : v.army.length;
    }
    var n = 0;
    for (final u in v.state.units) {
      if (u.ownerID == id && u.isCombatUnit) n++;
    }
    return n;
  }

  /// The reach of the army over land: from my fighters and cities over every walkable tile (and dam) that is not closed
  /// to me, one connected area at a time. Kept in [mem] while the wars and closed borders stay the same, for
  /// [reachLasts] rounds at most.
  static LandReach reachOf(AiView v, AiMemory mem) {
    final state = v.state;
    final me = v.me;
    final wars = [
      for (final id in state.playerManager.playerIds)
        if (id != me && !state.isEliminated(id) && DiplomacyRules.atWar(state, me, id)) id,
    ];
    final closed = TerritoryRules.closedLand(state, me);
    final key = '${wars.join(',')}|${(closed.owners.toList()..sort()).join(',')}';
    final last = mem.landReachOfArmy;
    if (last != null && last.key == key && state.turn - last.turn < reachLasts) return last;

    final land = Territory.of(state);
    final warSet = wars.toSet();
    final tiles = _Tiles(state, {
      for (final b in state.buildings)
        if (b.type == BuildingType.dam) _key(b.position.x, b.position.y),
    });
    final enemyCities = <int>{
      for (final b in state.buildings)
        if (b.type == BuildingType.cityCenter && warSet.contains(b.ownerID)) _key(b.position.x, b.position.y),
    };
    final cities = <int>{};
    final fighters = <int, int>{};
    for (final u in v.army) {
      final k = _key(u.position.x, u.position.y);
      fighters[k] = (fighters[k] ?? 0) + 1;
    }
    // The tiles reached from any area, across all of them.
    final seen = _Marks.main..clear();
    var xs = Int32List(4096), ys = Int32List(4096);
    var n = 0;
    void add(int x, int y) {
      if (n == xs.length) {
        xs = Int32List(n * 2)..setRange(0, n, xs);
        ys = Int32List(n * 2)..setRange(0, n, ys);
      }
      xs[n] = x;
      ys[n++] = y;
    }

    final reached = <String>{};
    final borders = <String>{};
    final shutBorders = <String>{};
    var army = 0, shut = 0, looked = 0;
    final shutAreas = <(Position, int, Set<String>)>[];
    var complete = true;
    for (final Position p in [for (final u in v.army) u.position, for (final c in v.myCities) c.position]) {
      if (!seen.add(p.x, p.y)) continue;
      n = 0;
      add(p.x, p.y);
      var here = 0;
      final enemies = <String>{}, edges = <String>{};
      final found = <int>[];
      var i = 0;
      for (; i < n && looked + n <= maxTiles; i++) {
        final x = xs[i], y = ys[i];
        if (fighters.isNotEmpty) here += fighters[_key(x, y)] ?? 0;
        for (var d = 0; d < 4; d++) {
          final nx = x + (d == 0 ? 1 : d == 1 ? -1 : 0), ny = y + (d == 2 ? 1 : d == 3 ? -1 : 0);
          if (seen.has(nx, ny) || !tiles.walkable(nx, ny)) continue;
          final owner = land.ownerIdAt(nx, ny);
          if (owner != null && closed.owners.contains(owner)) {
            edges.add(owner);
            continue;
          }
          seen.add(nx, ny);
          if (owner != null && warSet.contains(owner)) enemies.add(owner);
          if (enemyCities.isNotEmpty && enemyCities.contains(_key(nx, ny))) found.add(_key(nx, ny));
          add(nx, ny);
        }
      }
      looked += n;
      if (i < n) {
        complete = false;
        break;
      }
      army += here;
      if (here > 0) cities.addAll(found);
      reached.addAll(enemies);
      borders.addAll(edges);
      if (here > 0 && enemies.isEmpty) {
        shut += here;
        shutBorders.addAll(edges);
        if (warSet.isNotEmpty && here >= minArmy) shutAreas.add((p, here, edges));
      }
    }
    // Which right of passage would let the shut-in fighters out to an enemy.
    final opens = <String, int>{};
    for (final (from, here, edges) in shutAreas) {
      for (final id in edges) {
        if (state.diplomacy.status(me, id) != DiplomaticStatus.peace) continue;
        final met = _Marks.passage
          ..clear()
          ..add(from.x, from.y);
        n = 0;
        add(from.x, from.y);
        var found = false;
        for (var i = 0; i < n && !found && n <= maxPassageTiles; i++) {
          final x = xs[i], y = ys[i];
          for (var d = 0; d < 4; d++) {
            final nx = x + (d == 0 ? 1 : d == 1 ? -1 : 0), ny = y + (d == 2 ? 1 : d == 3 ? -1 : 0);
            if (met.has(nx, ny) || !tiles.walkable(nx, ny)) continue;
            final owner = land.ownerIdAt(nx, ny);
            if (owner != null && owner != id && closed.owners.contains(owner)) continue;
            met.add(nx, ny);
            if (owner != null && warSet.contains(owner)) found = true;
            add(nx, ny);
          }
        }
        if (found) opens[id] = (opens[id] ?? 0) + here;
      }
    }
    return mem.landReachOfArmy =
        LandReach(state.turn, key, reached, cities, borders, shutBorders, army, shut, complete, opens);
  }

  static int _key(int x, int y) => (x + 16384) * 32768 + (y + 16384);
}

/// The square of tiles around the origin that the marks of a reach are kept in as numbers; the maps of the game lie in it.
/// A tile outside it is kept in a set.
const _half = 512, _side = 2 * _half;

/// A set of tiles that is emptied at once, used again from one reach to the next.
final class _Marks {
  static final main = _Marks(), passage = _Marks();

  final _at = Uint32List(_side * _side);
  final _outside = <int>{};
  var _run = 0;

  void clear() {
    _outside.clear();
    // Stays where bit operations are exact on the web too.
    if (++_run >= 0x3fffffff) {
      _at.fillRange(0, _at.length, 0);
      _run = 1;
    }
  }

  bool has(int x, int y) {
    final a = x + _half, b = y + _half;
    if (a >= 0 && a < _side && b >= 0 && b < _side) return _at[a * _side + b] == _run;
    return _outside.contains(IdleArmy._key(x, y));
  }

  /// False when the tile was in the set already.
  bool add(int x, int y) {
    final a = x + _half, b = y + _half;
    if (a >= 0 && a < _side && b >= 0 && b < _side) {
      final i = a * _side + b;
      if (_at[i] == _run) return false;
      _at[i] = _run;
      return true;
    }
    return _outside.add(IdleArmy._key(x, y));
  }
}

/// Whether tiles can be walked on (dams count), each asked of the map once for one reach.
final class _Tiles {
  _Tiles(this._state, this._dams) {
    if (++_runs >= 0x1fffffff) {
      _at.fillRange(0, _at.length, 0);
      _runs = 1;
    }
  }

  final GameState _state;
  final Set<int> _dams;

  /// Per tile the run it was asked in, and in the lowest bit the answer.
  static final _at = Uint32List(_side * _side);
  static var _runs = 0;

  bool _ask(int x, int y) => _state.map.isWalkableAt(x, y) || _dams.isNotEmpty && _dams.contains(IdleArmy._key(x, y));

  bool walkable(int x, int y) {
    final a = x + _half, b = y + _half;
    if (a < 0 || a >= _side || b < 0 || b >= _side) return _ask(x, y);
    final i = a * _side + b, kept = _at[i];
    if (kept >> 1 == _runs) return kept & 1 == 1;
    final walk = _ask(x, y);
    _at[i] = _runs << 1 | (walk ? 1 : 0);
    return walk;
  }
}
