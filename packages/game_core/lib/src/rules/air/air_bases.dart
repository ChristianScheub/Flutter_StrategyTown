import '../../models/buildings/building.dart';
import '../../models/game/game_state.dart';
import '../../models/map/position.dart';
import '../../models/units/unit.dart';
import '../air_rules.dart';

/// The home bases of aircraft: an own airfield or an own carrier. An aircraft stands on the tile of its base; the base is
/// derived from that position and never stored.
class AirBases {
  AirBases._();

  /// The seats of an airfield of level 1; every further level adds one.
  static const int airfieldSeats = 8;

  /// Whether [unit] lives on a base: an aircraft that takes orders (a missile starts from a silo and has none).
  static bool isBased(Unit unit) => unit.isAir && unit.spec.airOrders.isNotEmpty;

  /// The airfield of [ownerId] on [position], or null.
  static Building? airfieldAt(GameState state, String ownerId, Position position) {
    for (final b in state.buildings) {
      if (b.type == BuildingType.airfield && b.ownerID == ownerId && b.position == position) return b;
    }
    return null;
  }

  /// The carrier of [ownerId] on [position], or null.
  static Unit? carrierAt(GameState state, String ownerId, Position position) {
    for (final c in AirRules.carriersOf(state, ownerId)) {
      if (c.position == position) return c;
    }
    return null;
  }

  /// Whether [ownerId] has a base on [position].
  static bool hasBaseAt(GameState state, String ownerId, Position position) =>
      airfieldAt(state, ownerId, position) != null || carrierAt(state, ownerId, position) != null;

  /// Where [ownerId] has bases: its airfields, then its carriers.
  static List<Position> positionsOf(GameState state, String ownerId) => [
        for (final b in state.buildings)
          if (b.type == BuildingType.airfield && b.ownerID == ownerId) b.position,
        for (final c in AirRules.carriersOf(state, ownerId)) c.position,
      ];

  /// The seats of the base of [ownerId] on [position] (0: there is none).
  static int seatsAt(GameState state, String ownerId, Position position) {
    final field = airfieldAt(state, ownerId, position);
    if (field != null) return airfieldSeats + field.effectiveLevel - 1;
    final carrier = carrierAt(state, ownerId, position);
    return carrier == null ? 0 : AirRules.seatsOf(state, carrier);
  }

  /// The aircraft of [ownerId] that have their base on [position], in the order of the unit list.
  static List<Unit> aircraftAt(GameState state, String ownerId, Position position) =>
      [for (final u in state.units) if (u.ownerID == ownerId && u.position == position && isBased(u)) u];

  /// [state] with the aircraft [ids] that are on no base of their own moved to one: the nearest with a free seat, else the
  /// nearest (a mission may put more on a base than it has seats). Without any base they stay where they are.
  static GameState station(GameState state, Iterable<String> ids) {
    var s = state;
    for (final id in ids) {
      final unit = GameState.unitById(s.units, id);
      if (unit == null || !isBased(unit) || hasBaseAt(s, unit.ownerID, unit.position)) continue;
      final bases = positionsOf(s, unit.ownerID);
      if (bases.isEmpty) continue;
      final free = [for (final at in bases) if (freeSeatsAt(s, unit.ownerID, at) > 0) at];
      var best = (free.isEmpty ? bases : free).first;
      for (final at in free.isEmpty ? bases : free) {
        if (at.manhattanDistance(unit.position) < best.manhattanDistance(unit.position)) best = at;
      }
      s = s.copyWith(units: [for (final u in s.units) u.id == id ? u.copyWith(position: best) : u]);
    }
    return s;
  }

  /// The free seats of the base of [ownerId] on [position] (0: full, or no base). A base may hold more than its seats (an
  /// announced arrival); it then has no free one.
  static int freeSeatsAt(GameState state, String ownerId, Position position) {
    final free = seatsAt(state, ownerId, position) - aircraftAt(state, ownerId, position).length;
    return free > 0 ? free : 0;
  }
}
