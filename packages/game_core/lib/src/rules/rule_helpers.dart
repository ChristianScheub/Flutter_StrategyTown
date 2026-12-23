import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/units/unit.dart';
import 'action_result.dart';

/// Shared lookups with ownership checks, so every rule validates the same way.
class RuleLookup {
  RuleLookup._();

  /// Returns the unit if it exists and belongs to [playerId], otherwise the
  /// matching [ActionError].
  static (Unit?, ActionError?) ownedUnit(
      GameState state, String playerId, String unitId) {
    final unit = GameState.unitById(state.units, unitId);
    if (unit == null) return (null, ActionError.unitNotFound);
    if (unit.ownerID != playerId) return (null, ActionError.notOwner);
    return (unit, null);
  }

  /// The place of the building [id] in [buildings], or -1. Ids are unique within a list, so wherever the id stands is its
  /// place: the place found last is tried first (a rule looks its building up and then replaces it).
  static int placeOfBuilding(List<Building> buildings, String id) {
    final last = _lastPlace;
    if (last < buildings.length && buildings[last].id == id) return last;
    for (var i = 0; i < buildings.length; i++) {
      if (buildings[i].id == id) return _lastPlace = i;
    }
    return -1;
  }

  static int _lastPlace = 0;

  static (Building?, ActionError?) ownedBuilding(
      GameState state, String playerId, String buildingId) {
    final at = placeOfBuilding(state.buildings, buildingId);
    final building = at < 0 ? null : state.buildings[at];
    if (building == null) return (null, ActionError.buildingNotFound);
    if (building.ownerID != playerId) return (null, ActionError.notOwner);
    return (building, null);
  }
}
