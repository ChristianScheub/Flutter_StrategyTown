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
    // Where the id stood when the places were last noted: an upgrade or a new building leaves the others where they were,
    // a building taken out moves the later ones forward.
    final noted = _places[id];
    if (noted != null) {
      final from = noted < buildings.length ? noted : buildings.length - 1;
      for (var i = from; i >= 0 && i > from - _near; i--) {
        if (buildings[i].id == id) return _lastPlace = i;
      }
    }
    for (var i = 0; i < buildings.length; i++) {
      if (buildings[i].id == id) {
        // Noting all places costs as much as a few dozen of these walks.
        if (++_walks >= _walksPerNote) _note(buildings);
        return _lastPlace = i;
      }
    }
    return -1;
  }

  static int _lastPlace = 0;

  /// Ids to places as noted last: only a hint, every answer is checked against the list asked.
  static final Map<String, int> _places = {};
  static const _near = 16, _walksPerNote = 32;
  static int _walks = 0;

  static void _note(List<Building> buildings) {
    _walks = 0;
    _places.clear();
    for (var i = 0; i < buildings.length; i++) {
      _places[buildings[i].id] = i;
    }
  }

  static (Building?, ActionError?) ownedBuilding(
      GameState state, String playerId, String buildingId) {
    final at = placeOfBuilding(state.buildings, buildingId);
    final building = at < 0 ? null : state.buildings[at];
    if (building == null) return (null, ActionError.buildingNotFound);
    if (building.ownerID != playerId) return (null, ActionError.notOwner);
    return (building, null);
  }
}

/// [list] (a state's list, so one of [T] and not of a subtype) with [item]
/// added at its end, made in one piece: a spread of a list of thousands grows
/// the new list entry by entry, which costs far more.
List<T> withAdded<T>(List<T> list, T item) {
  // The VM's `+` copies a list of an odd length with no room to spare and then grows the copy. Past about 16 000 entries
  // the grown list is a large object, and that costs many times the copy: it is then made at its size first.
  final n = list.length;
  if (n.isEven || n < 16000) return list + <T>[item];
  return List<T>.filled(n + 1, item, growable: true)..setRange(0, n, list);
}
