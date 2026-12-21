import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/unit.dart';
import '../models/units/unit_spec.dart';
import 'laser_defence_rules.dart';

/// Conventional missile basing and interception.
class StrikeRules {
  StrikeRules._();

  static const defenceRadius = 6;
  static const maxBatteries = 4;
  static const cruiseFactor = 0.65;
  static const ballisticFactor = 0.85;
  static const flakFactor = 0.85;

  static bool canLaunch(GameState state, Unit attacker) =>
      !attacker.spec.expendable ||
      state.buildings.any((b) =>
          b.type == BuildingType.missileSilo &&
          b.ownerID == attacker.ownerID &&
          b.position == attacker.position);

  /// Returns the damage multiplier from the strongest batteries on the
  /// target's side. The target battery can help defend its own tile.
  static double interceptionFactor(
      GameState state, Position target, Unit attacker, String targetOwner) {
    final missileClass = attacker.spec.missileClass;
    if (missileClass == null) return 1.0;
    final side = {targetOwner, ...state.diplomacy.alliesOf(targetOwner)};
    final factors = <double>[];
    for (final building in state.buildings) {
      if (!side.contains(building.ownerID)) continue;
      final distance = building.position.manhattanDistance(target);
      if (building.type == BuildingType.laserDefence &&
          distance <= LaserDefenceRules.radius) {
        factors.add(missileClass == MissileClass.cruise
            ? LaserDefenceRules.cruiseFactor
            : LaserDefenceRules.ballisticFactor);
        continue;
      }
      if (distance > defenceRadius) continue;
      if (building.type == BuildingType.missileDefence) {
        factors.add(missileClass == MissileClass.cruise
            ? cruiseFactor
            : ballisticFactor);
      } else if (building.type == BuildingType.flakTower &&
          missileClass == MissileClass.cruise) {
        factors.add(flakFactor);
      }
    }
    factors.sort();
    return factors
        .take(maxBatteries)
        .fold(1.0, (total, factor) => total * factor);
  }

  /// Applied before a silo is removed or transferred.
  static GameState withoutMissilesAt(GameState state, Position position) {
    bool cleared(Unit u) => u.spec.expendable && u.position == position;
    if (!state.units.any(cleared)) return state;
    return state.copyWith(
        units: state.units.where((u) => !cleared(u)).toList());
  }

  static GameState onBuildingLost(GameState state, Building building) =>
      building.type == BuildingType.missileSilo
          ? withoutMissilesAt(state, building.position)
          : state;
}
