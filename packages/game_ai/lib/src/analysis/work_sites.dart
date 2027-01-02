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

  /// The tiles round the cities of [v] with work for a lumberjack or a miner ([worker]) that it can walk to: a resource
  /// of [harvest] to gather, or a site for its building, of which no more than [sites] are counted. Counts up to [limit].
  static int count(AiView v, UnitType worker, int limit,
      {required Iterable<ResourceType> harvest, required int sites}) {
    if (limit <= 0) return 0;
    final type = worker == UnitType.lumberjack ? BuildingType.lumberCamp : BuildingType.mine;
    final room = ResearchRules.canBuild(v.state, v.me, type) ? sites : 0;
    if (harvest.isEmpty && room <= 0) return 0;
    final scan = MapScan(v.state);
    final seen = <Position>{};
    var built = 0;
    for (final city in v.myCities) {
      final at = city.position;
      bool gather(Tile t) =>
          t.position.manhattanDistance(at) <= harvestRadius &&
          harvest.any((r) => canHarvest(scan, v.me, t, r)) &&
          ownOrFree(v.state, v.me, t);
      scan.eachReachable(
          _probe(worker, at, v.me),
          at,
          siteRadius,
          (t) =>
              (t.resourceType != null || t.type == TileType.forest) &&
              !seen.contains(t.position) &&
              (gather(t) || built < room && canBuild(scan, v.me, type, t)), (p) {
        if (!gather(scan.tile(p))) built++;
        seen.add(p);
        return seen.length < limit;
      });
      if (seen.length >= limit) break;
    }
    return seen.length;
  }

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
