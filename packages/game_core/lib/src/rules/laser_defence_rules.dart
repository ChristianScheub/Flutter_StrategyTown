import '../models/buildings/building.dart';
import '../models/combat/combat_role.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';

/// Stateless area protection from the laser defence (arsenal concept 6.2.6).
class LaserDefenceRules {
  LaserDefenceRules._();

  static const radius = 3;
  static const cruiseFactor = 0.80;
  static const ballisticFactor = 0.90;
  static const droneFactor = 0.70;

  /// A laser protects its owner's targets within [radius] tiles.
  static bool covers(Building laser, String targetOwner, Position target) =>
      laser.type == BuildingType.laserDefence &&
      laser.ownerID == targetOwner &&
      laser.position.manhattanDistance(target) <= radius;

  /// Any laser coverage reduces drone damage once, including damage from splash.
  static double factorAgainstDrone(
      GameState state, Unit attacker, Unit defender) {
    if (attacker.spec.role != CombatRole.drone) return 1.0;
    return state.buildings
            .any((b) => covers(b, defender.ownerID, defender.position))
        ? droneFactor
        : 1.0;
  }
}
