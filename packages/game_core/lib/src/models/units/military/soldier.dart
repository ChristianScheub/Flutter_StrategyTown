import '../../game_rng.dart';

import '../../buildings/building.dart';
import '../../map/position.dart';
import '../../map/tile.dart';
import '../unit.dart';
import '../unit_abilities.dart';
import '../civilian/unit_base_classes.dart';
import '../capabilities/combat_capability.dart';
import '../capabilities/building_capability.dart';
import '../capabilities/harvesting_capability.dart';

/// Der Commander ist eine Hybrid-Einheit mit Kampffähigkeiten und Baufertigkeiten
class Commander extends MilitaryUnit implements BuilderUnit {
  static const int meleeAttackRange = 1;
  @override
  // ignore: overridden_fields
  final BuildingCapability? buildingCapability;

  const Commander({
    required super.id,
    required super.position,
    super.actionsLeft = 3,
    super.halfPoint,
    super.isSelected,
    required super.combatCapability,
    this.buildingCapability,
    super.creationTurn,
    super.hasBuiltSomething,
    required super.ownerID,
  }) : super(
          type: UnitType.commander,
          maxActions: 3,
          buildingCapability: buildingCapability,
        );

  factory Commander.create(Position position, {int creationTurn = 0, required String ownerID}) {
    return Commander(
      id: GameRng.nextId(),
      position: position,
      creationTurn: creationTurn,
      ownerID: ownerID,
      combatCapability: const CombatCapability(
        attackValue: 5,
        defenseValue: 5,
        maxHealth: 50,
      ),
      buildingCapability: const BuildingCapability(
        buildableTypes: [BuildingType.barracks],
        actionCosts: {BuildingType.barracks: 2},
      ),
    );
  }

  @override
  bool canBuild(BuildingType buildingType, Tile tile) {
    // Check if we have the capability first
    if (buildingCapability == null || !buildingCapability!.canBuild(buildingType, tile)) {
      return false;
    }
    
    // Prüfe, ob das Feld für den Bau geeignet ist
    if (tile.type == TileType.water ||
        tile.type == TileType.mountain || 
        tile.hasBuilding) {
      return false;
    }
    
    // Prüfe, ob genug Aktionspunkte vorhanden sind
    return actionsLeft >= getBuildActionCost(buildingType);
  }

  @override
  int getBuildActionCost(BuildingType buildingType) {
    return buildingCapability?.getBuildActionCost(buildingType) ?? 999;
  }

  @override
  Unit copyWith({
    String? id,
    Position? position,
    int? actionsLeft,
    bool? halfPoint,
    bool? isSelected,
    BuildingCapability? buildingCapability,
    HarvestingCapability? harvestingCapability,
    CombatCapability? combatCapability,
    String? ownerID,
    int? creationTurn,
    bool? hasBuiltSomething,
  }) {
    return Commander(
      id: id ?? this.id,
      position: position ?? this.position,
      actionsLeft: actionsLeft ?? this.actionsLeft,
      halfPoint: halfPoint ?? this.halfPoint,
      isSelected: isSelected ?? this.isSelected,
      combatCapability: (combatCapability ?? this.combatCapability) as CombatCapability,
      buildingCapability: buildingCapability ?? this.buildingCapability,
      ownerID: ownerID ?? this.ownerID,
      creationTurn: creationTurn ?? this.creationTurn,
      hasBuiltSomething: hasBuiltSomething ?? this.hasBuiltSomething,
    );
  }
}