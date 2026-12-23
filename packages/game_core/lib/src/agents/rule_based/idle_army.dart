import 'dart:math';
import 'dart:typed_data';

import '../../models/buildings/building.dart';
import '../../models/game/diplomacy.dart';
import '../../models/map/position.dart';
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
    return [
      for (final id in v.opponents.toList()..sort())
        if (!reach.wars.contains(id))
          if (v.citiesOf(id).firstOrNull case final city?)
            if (AiPlan.landReachable(v, from, [city.position])[AiPlan.tileKey(city.position)] == true) id,
    ];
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
    final map = state.map;
    final warSet = wars.toSet();
    final dams = <int>{
      for (final b in state.buildings)
        if (b.type == BuildingType.dam) _key(b.position.x, b.position.y),
    };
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
    final seen = <int>{};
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
      if (!seen.add(_key(p.x, p.y))) continue;
      n = 0;
      add(p.x, p.y);
      var here = 0;
      final enemies = <String>{}, edges = <String>{};
      final found = <int>[];
      var i = 0;
      for (; i < n && looked + n <= maxTiles; i++) {
        final x = xs[i], y = ys[i];
        here += fighters[_key(x, y)] ?? 0;
        for (var d = 0; d < 4; d++) {
          final nx = x + (d == 0 ? 1 : d == 1 ? -1 : 0), ny = y + (d == 2 ? 1 : d == 3 ? -1 : 0);
          final k = _key(nx, ny);
          if (seen.contains(k) || !(map.isWalkableAt(nx, ny) || dams.contains(k))) continue;
          if (closed.closedAt(nx, ny)) {
            final owner = land.ownerIdAt(nx, ny);
            if (owner != null) edges.add(owner);
            continue;
          }
          seen.add(k);
          if (warSet.isNotEmpty) {
            final owner = land.ownerIdAt(nx, ny);
            if (owner != null && warSet.contains(owner)) enemies.add(owner);
          }
          if (enemyCities.contains(k)) found.add(k);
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
        final met = <int>{_key(from.x, from.y)};
        final queue = [from];
        var found = false;
        for (var i = 0; i < queue.length && !found && queue.length <= maxPassageTiles; i++) {
          final q = queue[i];
          for (var d = 0; d < 4; d++) {
            final nx = q.x + (d == 0 ? 1 : d == 1 ? -1 : 0), ny = q.y + (d == 2 ? 1 : d == 3 ? -1 : 0);
            final k = _key(nx, ny);
            if (met.contains(k) || !(map.isWalkableAt(nx, ny) || dams.contains(k))) continue;
            final owner = land.ownerIdAt(nx, ny);
            if (owner != id && closed.closedAt(nx, ny)) continue;
            met.add(k);
            if (owner != null && warSet.contains(owner)) found = true;
            queue.add(Position(x: nx, y: ny));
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
