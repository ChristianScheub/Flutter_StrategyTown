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
    final unit = state.units.where((u) => u.id == unitId).firstOrNull;
    if (unit == null) return (null, ActionError.unitNotFound);
    if (unit.ownerID != playerId) return (null, ActionError.notOwner);
    return (unit, null);
  }

  static (Building?, ActionError?) ownedBuilding(
      GameState state, String playerId, String buildingId) {
    final building = state.buildings.where((b) => b.id == buildingId).firstOrNull;
    if (building == null) return (null, ActionError.buildingNotFound);
    if (building.ownerID != playerId) return (null, ActionError.notOwner);
    return (building, null);
  }
}
