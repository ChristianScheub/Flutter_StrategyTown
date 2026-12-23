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
  /// place: the place found last is tried first (a rule looks its building up and then replaces it), then the search goes
  /// outwards from where the id was seen before. A list changes little from command to command (entries are replaced in
  /// their place, a lost building moves the later ones down, a new one is added at the end), so that place is near.
  static int placeOfBuilding(List<Building> buildings, String id) {
    final length = buildings.length;
    final last = _lastPlace;
    if (last < length && buildings[last].id == id) return last;
    // The table is filled once per game; ids of an earlier game only take room.
    if (_places.isEmpty || _places.length > 2 * length + 1000) {
      _places.clear();
      for (var i = 0; i < length; i++) {
        _places[buildings[i].id] = i;
      }
    }
    // An id that is not in the table is newer than it: at the end of the list.
    var from = _places[id] ?? length - 1;
    if (from >= length) from = length - 1;
    for (var down = from, up = from + 1; down >= 0 || up < length; down--, up++) {
      if (down >= 0 && buildings[down].id == id) return _lastPlace = _places[id] = down;
      if (up < length && buildings[up].id == id) return _lastPlace = _places[id] = up;
    }
    return -1;
  }

  static int _lastPlace = 0;
  static final Map<String, int> _places = {};

  static (Building?, ActionError?) ownedBuilding(
      GameState state, String playerId, String buildingId) {
    final at = placeOfBuilding(state.buildings, buildingId);
    final building = at < 0 ? null : state.buildings[at];
    if (building == null) return (null, ActionError.buildingNotFound);
    if (building.ownerID != playerId) return (null, ActionError.notOwner);
    return (building, null);
  }
}
