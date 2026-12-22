import '../models/buildings/building.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';
import '../models/units/civilian/unit_base_classes.dart';
import '../models/units/unit.dart';
import '../models/units/unit_spec.dart';
import 'diplomacy_rules.dart';
import 'laser_defence_rules.dart';

/// Missile basing, interception and area strikes.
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
      GameState state, Position target, Unit attacker, String targetOwner,
      {bool cityCentre = false}) {
    final missileClass = attacker.spec.missileClass;
    if (missileClass == null) return 1.0;
    final side = {targetOwner, ...state.diplomacy.alliesOf(targetOwner)};
    var batteries = 0;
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
        batteries++;
        factors.add(missileClass == MissileClass.cruise
            ? cruiseFactor
            : ballisticFactor);
      } else if (building.type == BuildingType.flakTower &&
          missileClass == MissileClass.cruise) {
        factors.add(flakFactor);
      }
    }
    factors.sort();
    // D-107: overlapping dedicated batteries shield the city centre.
    // Flak and laser sites intercept normally but cannot supply this bonus.
    var protection = 1.0;
    if (cityCentre) {
      for (var i = 2; i < batteries && i < maxBatteries; i++) {
        protection *= 0.45;
      }
    }
    return factors
        .take(maxBatteries)
        .fold(protection, (total, factor) => total * factor);
  }

  /// Applies the flat area effect of a validated launch to every side.
  static GameState nuclearBlast(GameState state, Unit warhead, Position target) {
    final victims = <String>{};
    final riderPositions = {
      for (final carrier in state.units)
        for (final id in state.cargo[carrier.id] ?? const <String>[])
          id: carrier.position,
    };
    bool hit(Position p) => p.manhattanDistance(target) <= warhead.spec.splash;

    final units = <Unit>[];
    for (final unit in state.units) {
      if (unit.id == warhead.id) continue;
      if (!hit(riderPositions[unit.id] ?? unit.position)) {
        units.add(unit);
        continue;
      }
      victims.add(unit.ownerID);
      final health = unit.currentHealth * 10 ~/ 100;
      if (health == 0) continue;
      final combat = unit.combatCapability;
      units.add(combat != null
          ? unit.copyWith(combatCapability: combat.copyWith(currentHealth: health))
          : (unit as CivilianUnit).copyWithBase(currentHealth: health));
    }
    final buildings = <Building>[];
    for (final building in state.buildings) {
      if (!hit(building.position)) {
        buildings.add(building);
        continue;
      }
      victims.add(building.ownerID);
      final health = building.currentHealth * 20 ~/ 100;
      buildings.add(building.copyWith(currentHealth: health < 1 ? 1 : health));
    }
    final next = state.copyWith(units: units, buildings: buildings).cleanedCargo();
    return DiplomacyRules.recordNuclearStrike(next, warhead.ownerID, victims);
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
