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

  static (Building?, ActionError?) ownedBuilding(
      GameState state, String playerId, String buildingId) {
    Building? building;
    final buildings = state.buildings;
    for (var i = 0; i < buildings.length; i++) {
      if (buildings[i].id == buildingId) {
        building = buildings[i];
        break;
      }
    }
    if (building == null) return (null, ActionError.buildingNotFound);
    if (building.ownerID != playerId) return (null, ActionError.notOwner);
    return (building, null);
  }
}
