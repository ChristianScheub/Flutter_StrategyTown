import 'package:game_core/ai_support.dart';

import '../perception/ai_view.dart';
import 'event_outlook.dart';

/// The work there is for farmers, lumberjacks and miners. The training asks how much there is, the economy sends the
/// workers to it: both with the tests of this class, so that no worker is trained who finds nothing to do.
abstract final class WorkSites {
  /// How far round a city a field counts, as far as a farm site is looked for.
  static const fieldRadius = 9;

  /// How far a worker looks for a resource to harvest, and round a city for the site of a lumber camp or a mine.
  static const harvestRadius = 12, siteRadius = 14;

  /// A worker of a player that plays to win leaves a resource alone once the buildings bring this many times what it
  /// could harvest in a turn.
  static const handShare = 100;

  /// What a lumberjack or a miner harvests in a turn; its keys are all it harvests.
  static Map<ResourceType, int> harvestPerTurn(UnitType worker) => worker == UnitType.lumberjack
      ? const {ResourceType.wood: 20}
      : const {ResourceType.stone: 20, ResourceType.iron: 10};

  /// Whether [t] holds [resource] that a worker of [me] can harvest now.
  static bool canHarvest(MapScan scan, String me, Tile t, ResourceType resource) =>
      t.resourceType == resource && t.resourceAmount > 0 && t.isWalkable && !scan.hostileUnitAt(t.position, me);

  /// Whether a worker of [me] may put a farm, lumber camp or mine ([type]) on [t].
  static bool canBuild(MapScan scan, String me, BuildingType type, Tile t) =>
      switch (type) {
        BuildingType.farm => t.canBuildFarm(),
        BuildingType.lumberCamp => t.canBuildLumberCamp(),
        _ => t.canBuildMine(),
      } &&
      !scan.hostileUnitAt(t.position, me) &&
      BuildRules.zoneError(scan.state, me, type, t.position) == null &&
      !EventOutlook.floodSite(scan.state, me, t.position);

  /// Whether [t] is free or land of [me]: where a worker is sent from its city.
  static bool ownOrFree(GameState state, String me, Tile t) {
    final owner = Territory.of(state).ownerAt(t.position);
    return owner == null || owner == me;
  }

  /// Where more lumberjacks or miners ([worker]) find work: a city of [cities] for each, in their order, at most as many
  /// as [limit] less the workers there are. Work are the tiles round the cities that a worker standing there can walk to:
  /// a resource of [harvest] to gather, or a site for its building, of which no more than [sites] are counted. The search
  /// asks for one thing at a time, as the worker does. Each worker there is takes one of these tiles, where it can walk
  /// to one: so a tile that two cities reach counts once, and a worker that is cut off takes none.
  static List<Position> openings(AiView v, UnitType worker, int limit,
      {required List<Building> cities, required Iterable<ResourceType> harvest, required int sites}) {
    final type = worker == UnitType.lumberjack ? BuildingType.lumberCamp : BuildingType.mine;
    var room = ResearchRules.canBuild(v.state, v.me, type) ? sites : 0;
    final there = v.unitsOf(worker);
    final wanted = limit - there.length;
    if (wanted <= 0 || harvest.isEmpty && room <= 0) return const [];
    final scan = MapScan(v.state);
    // The tiles found with their cities.
    final work = <Position, Position>{};
    for (final city in cities) {
      if (work.length >= limit) break;
      final at = city.position;
      final probe = _probe(worker, at, v.me);
      for (final resource in harvest) {
        if (work.length >= limit) break;
        scan.eachReachable(
            probe,
            at,
            harvestRadius,
            (t) => !work.containsKey(t.position) && canHarvest(scan, v.me, t, resource) && ownOrFree(v.state, v.me, t), (p) {
          work[p] = at;
          return work.length < limit;
        });
      }
      for (final resource in worker == UnitType.miner ? const [ResourceType.stone, ResourceType.iron] : const [null]) {
        if (work.length >= limit || room <= 0) break;
        scan.eachReachable(
            probe,
            at,
            siteRadius,
            (t) =>
                (resource == null ? t.type == TileType.forest : t.resourceType == resource) &&
                !work.containsKey(t.position) &&
                canBuild(scan, v.me, type, t), (p) {
          work[p] = at;
          return --room > 0 && work.length < limit;
        });
      }
    }
    for (final unit in there) {
      if (work.isEmpty) break;
      final taken = _nearestOf(v.state, unit, work.keys);
      if (taken != null) work.remove(taken);
    }
    return work.values.take(wanted).toList();
  }

  /// The nearest of [tiles] that [unit] can walk to, of the few nearest; null without one.
  static Position? _nearestOf(GameState state, Unit unit, Iterable<Position> tiles) {
    final order = tiles.toList();
    final far = [for (final p in order) unit.position.manhattanDistance(p)];
    for (var tries = 0; tries < 6 && tries < order.length; tries++) {
      var best = 0;
      for (var i = 1; i < order.length; i++) {
        if (far[i] < far[best]) best = i;
      }
      final p = order[best];
      if (p == unit.position || PathFinder.path(state, unit, p, maxNodes: 1500) != null) return p;
      far[best] = 1 << 30;
    }
    return null;
  }

  /// Whether the buildings bring so much of [resource] ([income] a round) that a worker who harvests [perTurn] of it in a
  /// turn leaves it alone (see [handShare]).
  static bool leftToBuildings(ResourcesCollection income, ResourceType resource, int perTurn) =>
      income.getAmount(resource) >= handShare * perTurn;

  /// A worker that stands at [at], to ask for ways. It is not made by the factory, which would draw an id of the game.
  static Unit _probe(UnitType worker, Position at, String me) => worker == UnitType.lumberjack
      ? Lumberjack(id: 'work', position: at, ownerID: me)
      : Miner(id: 'work', position: at, ownerID: me);

  /// The fields within [fieldRadius] of a city of [v] that a farmer can use: free for a farm, or with wheat left to harvest
  /// on land that is not another player's. Counts up to [limit] and stops there, so where there is wheat the search ends at
  /// the first cities.
  static int fields(AiView v, int limit) {
    if (limit <= 0) return 0;
    final seen = <Position>{};
    for (final city in v.myCities) {
      final cx = city.position.x, cy = city.position.y;
      for (var dy = -fieldRadius; dy <= fieldRadius; dy++) {
        final left = fieldRadius - dy.abs();
        for (var dx = -left; dx <= left; dx++) {
          final t = v.state.map.getTileAt(cx + dx, cy + dy);
          if (!t.isFarmland || seen.contains(t.position)) continue;
          final forFarm = !t.hasBuilding && BuildRules.zoneError(v.state, v.me, BuildingType.farm, t.position) == null;
          if (!forFarm) {
            if (t.resourceAmount <= 0 || !ownOrFree(v.state, v.me, t)) continue;
          }
          seen.add(t.position);
          if (seen.length >= limit) return limit;
        }
      }
    }
    return seen.length;
  }
}
