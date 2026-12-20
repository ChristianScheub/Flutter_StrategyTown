import 'package:game_core/game_core.dart';

/// The city tiles shown on the map while they matter: an own builder or
/// city is selected, or a city tile is picked for a building.
///
/// * [own]: the tiles of the player's cities (filled, solid edge);
/// * [foreign]: the tiles of other players' cities, with their owner
///   (hatched, dotted edge);
/// * [spots]: free city tiles where something can be built (a hammer).
class CityZoneView {
  final Set<Position> own;
  final Map<Position, String> foreign;
  final List<Position> spots;

  const CityZoneView({
    this.own = const {},
    this.foreign = const {},
    this.spots = const [],
  });

  /// The zones for the selection of [me]: shown for an own builder unit
  /// (architect, farmer, lumberjack, miner, settler) or an own city, and
  /// while a city tile is picked for [pickFor]. Null: nothing to show.
  static CityZoneView? of(GameState state, String me, {Unit? unit, Building? building, BuildingType? pickFor}) {
    final builder = unit != null &&
        unit.ownerID == me &&
        (unit is BuilderUnit || unit is SettlerCapable);
    final city = building is CityCenter && building.ownerID == me;
    if (!builder && !city && pickFor == null) return null;
    final area = CityArea.of(state);
    final own = <Position>{};
    final countryside = <Position>{};
    final foreign = <Position, String>{};
    final spots = <Position>[];
    for (final c in area.cities) {
      if (c.ownerID == me) {
        own.addAll(area.coreOf(c.id));
        if (pickFor == BuildingType.harbour) {
          // A harbour may stand beside the city tiles, in the countryside (the borders show where it lies, this only offers its spots).
          final reach = CityArea.claimRadiusFor(c.level);
          for (var dx = -reach; dx <= reach; dx++) {
            final left = reach - dx.abs();
            for (var dy = -left; dy <= left; dy++) {
              countryside.add(Position(x: c.position.x + dx, y: c.position.y + dy));
            }
          }
        }
        // Hammers where something can go: for the building being placed,
        // else for an architect or the selected city.
        final architect = unit?.type == UnitType.architect;
        if (pickFor != null || architect || (city && building.id == c.id)) {
          for (final p in area.freeSitesOf(state, c.id)) {
            if (pickFor == BuildingType.harbour && !BuildRules.touchesWater(state, p)) continue;
            if (pickFor == null || BuildRules.zoneError(state, me, pickFor, p) == null) spots.add(p);
          }
        }
      } else {
        for (final p in area.coreOf(c.id)) {
          foreign[p] = c.ownerID;
        }
      }
    }
    countryside.removeAll(own);
    // A harbour may stand right next to the city tiles, at the coast.
    if (pickFor == BuildingType.harbour) {
      for (final p in countryside) {
        if (state.map.getTile(p).canBuildOn && BuildRules.zoneError(state, me, pickFor!, p) == null &&
            BuildRules.touchesWater(state, p)) {
          spots.add(p);
        }
      }
    }
    return CityZoneView(own: own, foreign: foreign, spots: spots);
  }
}
