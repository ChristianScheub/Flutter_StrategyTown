import '../map/position.dart';
import 'unit.dart';
import 'military/archer.dart';
import 'civilian/farmer.dart';
import 'military/knight.dart';
import 'civilian/civilian_boat.dart';
import 'military/spec_unit.dart';
import 'unit_spec.dart';
import 'civilian/lumberjack.dart';
import 'civilian/miner.dart';
import 'civilian/settler.dart';
import 'military/soldier.dart';
import 'military/soldier_troop.dart';
import 'civilian/architect.dart';
import 'military/virtual_tower.dart';
import 'capabilities/combat_capability.dart';

/// Factory-Klasse für die Erstellung von Einheiten
///
/// Verwendet das Factory-Pattern, um die Erstellung von verschiedenen
/// Einheitentypen zu zentralisieren und zu vereinfachen.
class UnitFactory {
  /// Erstellt eine neue Einheit des angegebenen Typs an der angegebenen Position
  static Unit createUnit(UnitType type, Position position,
      {int currentTurn = 0, required String ownerID}) {
    // Units described only by the table.
    if (UnitSpecs.of(type).builtFromSpec) {
      return SpecUnit.create(type, position,
          creationTurn: currentTurn, ownerID: ownerID);
    }
    switch (type) {
      case UnitType.settler:
        return Settler.create(position,
            creationTurn: currentTurn, ownerID: ownerID);
      case UnitType.farmer:
        return Farmer.create(position,
            creationTurn: currentTurn, ownerID: ownerID);
      case UnitType.lumberjack:
        return Lumberjack.create(position,
            creationTurn: currentTurn, ownerID: ownerID);
      case UnitType.miner:
        return Miner.create(position,
            creationTurn: currentTurn, ownerID: ownerID);
      case UnitType.commander:
        return Commander.create(position,
            creationTurn: currentTurn, ownerID: ownerID);
      case UnitType.knight:
        return Knight.create(position,
            creationTurn: currentTurn, ownerID: ownerID);
      case UnitType.soldierTroop:
        return SoldierTroop.create(position,
            creationTurn: currentTurn, ownerID: ownerID);
      case UnitType.archer:
        return Archer.create(position,
            creationTurn: currentTurn, ownerID: ownerID);
      case UnitType.rider:
        throw StateError('built from the unit table');
      case UnitType.mercenary:
        throw StateError('built from the unit table');
      case UnitType.ram:
        throw StateError('built from the unit table');
      case UnitType.musketeer:
        throw StateError('built from the unit table');
      case UnitType.dragoon:
        throw StateError('built from the unit table');
      case UnitType.cannon:
        throw StateError('built from the unit table');
      case UnitType.tank:
        throw StateError('built from the unit table');
      case UnitType.scoutBoat:
      case UnitType.fishingBoat:
      case UnitType.minelayer:
      case UnitType.minesweeper:
      case UnitType.reconDrone:
      case UnitType.awacs:
      case UnitType.spy:
      case UnitType.mobileRadar:
      case UnitType.scoutPlane:
      case UnitType.transportPlane:
      case UnitType.transportHelicopter:
        return CivilianBoat.create(type, position,
            creationTurn: currentTurn, ownerID: ownerID);
      case UnitType.warship:
      case UnitType.cruiser:
      case UnitType.galleon:
      case UnitType.flakCruiser:
      case UnitType.fighter:
      case UnitType.bomber:
      case UnitType.patrolBomber:
      case UnitType.paratrooper:
      case UnitType.pikeman:
      case UnitType.machineGunTeam:
      case UnitType.antiTankGun:
      case UnitType.tankDestroyer:
      case UnitType.mobileFlak:
      case UnitType.attackHelicopter:
      case UnitType.submarine:
      case UnitType.stealthFighter:
      case UnitType.stealthBomber:
      case UnitType.specialForces:
      case UnitType.nuclearSubmarine:
      case UnitType.legionary:
      case UnitType.warElephant:
      case UnitType.catapult:
      case UnitType.galley:
      case UnitType.partisan:
      case UnitType.destroyer:
      case UnitType.heavyTank:
      case UnitType.rocketLauncher:
      case UnitType.lightTank:
      case UnitType.mechanizedInfantry:
      case UnitType.selfPropelledGun:
      case UnitType.marines:
      case UnitType.motorizedInfantry:
      case UnitType.armouredCar:
      case UnitType.howitzer:
      case UnitType.gasArtillery:
      case UnitType.airship:
      case UnitType.jetFighter:
      case UnitType.jetBomber:
      case UnitType.heavyBomber:
      case UnitType.strikeFighter:
      case UnitType.aswHelicopter:
      case UnitType.transportHelicopter:
      case UnitType.carrier:
      case UnitType.combatDrone:
      case UnitType.seaDrone:
      case UnitType.unmannedSubmarine:
      case UnitType.droneSwarm:
      case UnitType.v2Rocket:
      case UnitType.cruiseMissile:
      case UnitType.ballisticMissile:
        throw StateError('built from the unit table');
      case UnitType.architect:
        return Architect.create(position,
            creationTurn: currentTurn, ownerID: ownerID);
      case UnitType.virtualTower:
        // Virtual tower units should be created through DefensiveTower._createVirtualAttackUnit()
        throw UnsupportedError(
            'Virtual tower units cannot be created directly through UnitFactory');
    }
  }

  /// Gibt die Kosten für eine Einheit in Nahrungspunkten zurück
  static int getUnitFoodCost(UnitType type) => UnitSpecs.of(type).foodCost;

  /// Prüft, ob eine Einheit eine Kampfeinheit ist
  static bool isCombatUnit(UnitType type) =>
      UnitSpecs.of(type).builtFromSpec ||
      const [
        UnitType.commander,
        UnitType.knight,
        UnitType.soldierTroop,
        UnitType.archer
      ].contains(type);

  /// Prüft, ob eine Einheit eine Zivileinheit ist
  static bool isCivilianUnit(UnitType type) {
    return [
      UnitType.settler,
      UnitType.farmer,
      UnitType.lumberjack,
      UnitType.miner
    ].contains(type);
  }

  /// Deserializes a unit from JSON
  static Unit fromJson(Map<String, dynamic> json) {
    final typeString = json['type'];
    final position = Position.fromJson(json['position']);

    // Find the proper unit type
    UnitType? unitType;
    for (final type in UnitType.values) {
      if (type.name == typeString) {
        unitType = type;
        break;
      }
    }

    if (unitType == null) {
      throw Exception('Unknown unit type: $typeString');
    }

    // Handle virtual tower units specially
    if (unitType == UnitType.virtualTower) {
      final ownerID = json['ownerID'] as String? ?? 'human_player_1';
      // Import the VirtualUnit class from the proper location
      return VirtualUnit(
        id: json['id'],
        position: position,
        maxActions: json['maxActions'],
        actionsLeft: json['actionsLeft'],
        isSelected: json['isSelected'],
        combatCapability: CombatCapability(
          attackValue: json['attackValue'],
          defenseValue: json['defenseValue'],
          maxHealth: json['maxHealth'],
          currentHealth: json['currentHealth'],
        ),
        creationTurn: json['creationTurn'] ?? 0,
        hasBuiltSomething: json['hasBuiltSomething'] ?? false,
        ownerID: ownerID,
      );
    }

    // Create a new unit of the right type and then update its properties
    final ownerID = json['ownerID'] as String? ??
        'human_player_1'; // Fallback to first human player if missing
    final unit = createUnit(unitType, position, ownerID: ownerID);

    // Identify the correct unit type and update properties
    switch (unitType) {
      case UnitType.settler:
        return (unit as Settler).copyWith(
          id: json['id'],
          position: position,
          actionsLeft: json['actionsLeft'],
          isSelected: json['isSelected'],
        );
      case UnitType.farmer:
        return (unit as Farmer).copyWith(
          id: json['id'],
          position: position,
          actionsLeft: json['actionsLeft'],
          isSelected: json['isSelected'],
        );
      default:
        // For other types, use the base copyWith. A fighter gets its values
        // (health and experience) back; a save without them (older ones) keeps
        // what the type starts with.
        final cap = unit.combatCapability;
        return unit.copyWith(
          id: json['id'],
          position: position,
          actionsLeft: json['actionsLeft'],
          isSelected: json['isSelected'],
          combatCapability: cap == null || json['maxHealth'] == null
              ? null
              : cap.copyWith(
                  attackValue: json['attackValue'] as int?,
                  defenseValue: json['defenseValue'] as int?,
                  maxHealth: json['maxHealth'] as int?,
                  currentHealth: json['currentHealth'] as int?,
                  xp: json['xp'] as int? ?? 0,
                  guardRound: json['guardRound'] as int? ?? 0,
                  exposedRound: json['exposedRound'] as int? ?? 0,
                ),
        );
    }
  }
}
