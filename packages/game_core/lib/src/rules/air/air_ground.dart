import '../../models/game/game_state.dart';
import '../../models/units/unit.dart';
import 'air_bases.dart';
import 'air_patrols.dart';

/// Aircraft on the ground. One that is parked on its airfield cannot act: every unit that can attack the airfield can
/// hit it, hits it with the highest counter there is and meets no defence of its own. On a carrier it stays an aircraft
/// like any other.
class AirGround {
  AirGround._();

  /// Whether [unit] is parked on an own airfield (a patrolling aircraft is in the air).
  static bool isParked(GameState state, Unit unit) =>
      AirBases.isBased(unit) &&
      AirPatrols.of(state, unit) == null &&
      AirBases.airfieldAt(state, unit.ownerID, unit.position) != null;
}
