import 'package:game_core/game_core.dart';

/// Where the autopilot puts a building when the player did not choose a
/// place. Fortifications can extend the city claim onto linked neutral land.
class ArchitectSites {
  ArchitectSites._();

  /// Whether [type] may be placed at [p] now for [me] (the rules of the
  /// architect build command, including a linked tower on neutral land).
  static bool allowed(GameState state, String me, BuildingType type, Position p) {
    if (!state.map.isValidPosition(p)) return false;
    final tile = state.map.getTile(p);
    if (!tile.canBuildOn || tile.hasBuilding || state.getBuildingAt(p) != null) return false;
    if (type == BuildingType.harbour && !BuildRules.touchesWater(state, p)) return false;
    // The architect travels to the tile. BuildAt would incorrectly require
    // ownership even on the first neutral tile adjoining a friendly claim.
    if (TerritorySource.claimFor(type).$1 == SourceTier.fortification) {
      return BuildRules.zoneError(state, me, type, p) == null;
    }
    return BuildRules.buildAtError(state, me, type, p) == null;
  }

  /// The free sites of [cityId] for [type], best first: towers and walls
  /// towards the nearest enemy city, everything else near the city centre;
  /// ties by y then x. [taken] are tiles other jobs already plan for.
  static List<Position> candidates(GameState state, String me, String cityId, BuildingType type,
      {Set<Position> taken = const {}}) {
    final area = CityArea.of(state);
    final city = area.cities.where((c) => c.id == cityId).firstOrNull;
    if (city == null || city.ownerID != me) return const [];
    final enemy = [
      for (final c in area.cities)
        if (c.ownerID != me && state.diplomacy.status(me, c.ownerID) == DiplomaticStatus.war) c.position,
    ];
    final defence = type == BuildingType.fortress || type == BuildingType.defensiveTower || type == BuildingType.wall || type == BuildingType.flakTower;
    Position? front;
    if (defence && enemy.isNotEmpty) {
      front = enemy.reduce((a, b) => a.manhattanDistance(city.position) <= b.manhattanDistance(city.position) ? a : b);
    }
    // The city tiles and the countryside round them: what the rules allow
    // decides (towers and walls stand outside the city tiles, most others in).
    final fort = TerritorySource.claimFor(type).$1 == SourceTier.fortification;
    final reach = CityArea.claimRadiusFor(city.level) + (fort ? 1 : 0);
    final core = {...area.coreOf(cityId)};
    final spots = <Position>{
      for (var dx = -reach; dx <= reach; dx++)
        for (var dy = -(reach - dx.abs()); dy <= reach - dx.abs(); dy++)
          Position(x: city.position.x + dx, y: city.position.y + dy),
    };
    final outsideType = fort || CityArea.outsideOnly.contains(type) || type == BuildingType.harbour;
    final out = [
      for (final p in spots)
        if (!taken.contains(p) && allowed(state, me, type, p)) p,
    ];
    int key(Position p) =>
        (front != null ? p.manhattanDistance(front) : p.manhattanDistance(city.position)) +
        (!outsideType && !core.contains(p) ? 1000 : 0);
    final gains = {if (fort) for (final p in out) p: TerritoryRules.neutralGain(state, type, p)};
    out.sortSame((a, b) {
      final c = key(a).compareTo(key(b));
      if (fort && (front == null || c == 0)) {
        final gain = gains[b]!.compareTo(gains[a]!);
        if (gain != 0) return gain;
      }
      if (c != 0) return c;
      final y = a.y.compareTo(b.y);
      return y != 0 ? y : a.x.compareTo(b.x);
    });
    return out;
  }

  static Position? pick(GameState state, String me, String cityId, BuildingType type, {Set<Position> taken = const {}}) =>
      candidates(state, me, cityId, type, taken: taken).firstOrNull;
}
