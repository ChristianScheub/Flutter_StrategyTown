import 'package:equatable/equatable.dart';

import '../map/position.dart';
import 'capabilities/building_capability.dart';
import 'capabilities/combat_capability.dart';
import 'capabilities/harvesting_capability.dart';
import 'unit_spec.dart';

enum UnitType {
  settler,
  farmer,
  lumberjack, // Renamed from worker
  miner, // New unit type
  commander, // Previously soldier, now a commander
  knight,
  soldierTroop,
  archer,
  rider,
  mercenary,
  ram,
  musketeer,
  dragoon,
  cannon,
  tank,
  scoutBoat,
  fishingBoat,
  warship,
  cruiser,
  minelayer,
  minesweeper,
  galleon,
  flakCruiser,
  scoutPlane,
  fighter,
  bomber,
  transportPlane,
  patrolBomber,
  paratrooper,
  architect,
  virtualTower, // For tower combat calculations
  // The arsenal concept (docs/concept/arsenal/ConceptArsenal.md): new types are appended in the order of the stages that add them.
  pikeman, // stage 1
  machineGunTeam, // stage 1
  antiTankGun, // stage 1
  tankDestroyer, // stage 1
  mobileFlak, // stage 1
  attackHelicopter, // stage 1
  submarine, // stage 2
  destroyer, // stage 2
  stealthFighter,
  stealthBomber,
  specialForces,
  nuclearSubmarine,
  awacs,
  mobileRadar,
  heavyTank, // stage 12
  rocketLauncher, // stage 12
  lightTank, // stage 12
  mechanizedInfantry, // stage 12
  selfPropelledGun, // stage 12
  marines, // stage 12
  carrier, // stage 12
  legionary,
  warElephant,
  catapult,
  galley,
  partisan,
  motorizedInfantry,
  armouredCar,
  howitzer,
  gasArtillery,
  airship,
  reconDrone,
  combatDrone,
  seaDrone,
  unmannedSubmarine,
  droneSwarm,
  v2Rocket,
  cruiseMissile,
  ballisticMissile,
  jetFighter, // stage 13
  jetBomber, // stage 13
  heavyBomber, // stage 13
  strikeFighter, // stage 13
  aswHelicopter, // stage 13
  transportHelicopter, // stage 13
  spy, // stage 9
  nuclearWarhead,
  icbm,
  missileSubmarine,
  mainBattleTank,
  samLauncher,
}

/// Basisklasse für alle Einheiten im Spiel
abstract class Unit extends Equatable {
  final String id;
  final UnitType type;
  final Position position;
  final int maxActions;
  final int actionsLeft;

  /// Half an action point left beside the [actionsLeft] whole ones: what a move
  /// over own land (half the cost per tile) leaves. Only moving spends it;
  /// everything else needs a whole point.
  final bool halfPoint;
  final bool isSelected;
  
  // Unit capabilities
  final CombatCapability? combatCapability;
  final HarvestingCapability? harvestingCapability;
  final BuildingCapability? buildingCapability;
  
  // Owner information - used to identify which player or AI controls this unit
  final String ownerID;
  
  // Tracking when unit was created (for AI builder logic)
  final int creationTurn;
  final bool hasBuiltSomething;

  bool get isCombatUnit => combatCapability != null;

  UnitSpec get spec => UnitSpecs.of(type);

  /// Whether this unit takes over buildings (siege weapons and ships only
  /// wreck them).
  bool get canCapture => isCombatUnit && spec.captures;

  /// Wrecks buildings instead of capturing them (rams, cannons, ships' guns).
  bool get isSiege => spec.buildingDamage > 0;

  /// Moves on water only.
  bool get isNaval => spec.domain == UnitDomain.water;

  /// Flies: ignores terrain, walls and buildings, and shares a tile with
  /// ground units and ships.
  bool get isAir => spec.domain == UnitDomain.air;

  int get attackValue => combatCapability?.attackValue ?? 0;
  int get defenseValue => combatCapability?.defenseValue ?? spec.defense;
  int get maxHealth => combatCapability?.maxHealth ?? 50;
  int get currentHealth => combatCapability?.currentHealth ?? maxHealth;

  /// Experience earned in fights (0 for a unit that cannot fight).
  int get xp => combatCapability?.xp ?? 0;

  const Unit({
    required this.id,
    required this.type,
    required this.position,
    required this.maxActions,
    required this.actionsLeft,
    this.halfPoint = false,
    this.isSelected = false,
    this.combatCapability,
    this.harvestingCapability,
    this.buildingCapability,
    required this.ownerID,
    this.creationTurn = 0,
    this.hasBuiltSomething = false,
  });


  /// Abstrakte copyWith-Methode, die von allen Unterklassen implementiert werden muss
  Unit copyWith({
    String? id,
    Position? position,
    int? actionsLeft,
    bool? halfPoint,
    bool? isSelected,
    CombatCapability? combatCapability,
    HarvestingCapability? harvestingCapability,
    BuildingCapability? buildingCapability,
    String? ownerID,
    int? creationTurn,
    bool? hasBuiltSomething,
  });
  
  /// Hilfsmethode zum Reduzieren von dupliziertem Code in Unterklassen
  Map<String, dynamic> copyWithBaseValues({
    String? id,
    Position? position,
    int? actionsLeft,
    bool? halfPoint,
    bool? isSelected,
    CombatCapability? combatCapability,
    HarvestingCapability? harvestingCapability,
    BuildingCapability? buildingCapability,
    String? ownerID,
    int? creationTurn,
    bool? hasBuiltSomething,
  }) {
    return {
      'id': id ?? this.id,
      'position': position ?? this.position,
      'actionsLeft': actionsLeft ?? this.actionsLeft,
      'halfPoint': halfPoint ?? this.halfPoint,
      'isSelected': isSelected ?? this.isSelected,
      'combatCapability': combatCapability ?? this.combatCapability,
      'harvestingCapability': harvestingCapability ?? this.harvestingCapability,
      'buildingCapability': buildingCapability ?? this.buildingCapability,
      'ownerID': ownerID ?? this.ownerID,
      'creationTurn': creationTurn ?? this.creationTurn,
      'hasBuiltSomething': hasBuiltSomething ?? this.hasBuiltSomething,
    };
  }

  Unit move(Position newPosition) {
    // Berechne die Distanz für die Bewegung (Manhattan-Distanz)
    final distance = position.manhattanDistance(newPosition);
    
    // Verbrauche Aktionspunkte entsprechend der zurückgelegten Entfernung
    return copyWith(
      position: newPosition,
      actionsLeft: actionsLeft - distance,
    );
  }

  Unit resetActions() {
    return copyWith(actionsLeft: maxActions, halfPoint: false);
  }

  Unit spendAction() {
    return copyWith(actionsLeft: actionsLeft - 1);
  }

  Unit select() {
    return copyWith(isSelected: true);
  }

  Unit deselect() {
    return copyWith(isSelected: false);
  }

  bool get canAct => actionsLeft > 0;

  /// What is left to move with, in half action points.
  int get moveHalves => actionsLeft * 2 + (halfPoint ? 1 : 0);

  /// Whether there is anything left to move with: half a point is enough for a
  /// tile of own land (two with the longer stride, or one of other land).
  /// [canAct] asks for a whole one.
  bool get canMove => moveHalves > 0;

  /// The unit with its turn used up.
  Unit spent() => copyWith(actionsLeft: 0, halfPoint: false);

  String get name => type.name;

  String get displayName => '${name[0].toUpperCase()}${name.substring(1)}';

  @override
  List<Object?> get props => [
        id,
        type,
        position,
        maxActions,
        actionsLeft,
        halfPoint,
        isSelected,
        attackValue,
        defenseValue,
        maxHealth,
        currentHealth,
        xp,
        combatCapability?.guardRound ?? 0,
        combatCapability?.exposedRound ?? 0,
        isCombatUnit,
        ownerID,
        creationTurn,
        hasBuiltSomething,
      ];

  String get emoji => spec.emoji;

  // Serialization method for all units. The round checksum
  // (GameRecorder.checksum) hashes these fields in this order without
  // building the map: keep both in step.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'position': position.toJson(),
      'maxActions': maxActions,
      'actionsLeft': actionsLeft,
      'isSelected': isSelected,
      'attackValue': attackValue,
      'defenseValue': defenseValue,
      'maxHealth': maxHealth,
      'currentHealth': currentHealth,
      'isCombatUnit': isCombatUnit,
      'ownerID': ownerID,
      // Only written for a unit that has fought (older saves have neither).
      if (xp > 0) 'xp': xp,
      if ((combatCapability?.guardRound ?? 0) > 0) 'guardRound': combatCapability!.guardRound,
      // Only written for a stealth unit that is or was exposed (arsenal concept 6.2.2 rule 6).
      if ((combatCapability?.exposedRound ?? 0) > 0) 'exposedRound': combatCapability!.exposedRound,
      if (halfPoint) 'halfPoint': true,
    };
  }
  
  // Helper for deserialization in derived classes
  static Map<String, dynamic> baseJsonValues(Map<String, dynamic> json) {
    return {
      'id': json['id'],
      'position': Position.fromJson(json['position']),
      'maxActions': json['maxActions'],
      'actionsLeft': json['actionsLeft'],
      'halfPoint': json['halfPoint'] == true,
      'isSelected': json['isSelected'],
      'attackValue': json['attackValue'],
      'defenseValue': json['defenseValue'],
      'maxHealth': json['maxHealth'],
      'currentHealth': json['currentHealth'],
      'isCombatUnit': json['isCombatUnit'],
      'ownerID': json['ownerID'] ?? 'human_player_1', // Default to first human player if not specified
    };
  }
}
