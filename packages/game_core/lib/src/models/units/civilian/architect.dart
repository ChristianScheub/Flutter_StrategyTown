import '../../game_rng.dart';

import '../../buildings/building.dart';
import '../../map/position.dart';
import '../../map/tile.dart';
import '../unit.dart';
import '../unit_abilities.dart';
import 'unit_base_classes.dart';
import '../capabilities/building_capability.dart';
import '../capabilities/combat_capability.dart';
import '../capabilities/harvesting_capability.dart';

class Architect extends CivilianUnit implements BuilderUnit {
  static const int buildRange = 2;
  final BuildingCapability? buildingCapability;

  const Architect({
    required String id,
    required Position position,
    int actionsLeft = 2,
    bool isSelected = false,
    int maxHealth = 50,
    int? currentHealth,
    int creationTurn = 0,
    bool hasBuiltSomething = false,
    this.buildingCapability,
    required String ownerID,
  }) : super(
          id: id,
          type: UnitType.architect,
          position: position,
          maxActions: 2,
          actionsLeft: actionsLeft,
          isSelected: isSelected,
          maxHealth: maxHealth,
          currentHealth: currentHealth,
          creationTurn: creationTurn,
          hasBuiltSomething: hasBuiltSomething,
          buildingCapability: buildingCapability,
          ownerID: ownerID,
        );

  factory Architect.create(Position position, {int creationTurn = 0, required String ownerID}) {
    return Architect(
      id: GameRng.nextId(),
      position: position,
      creationTurn: creationTurn,
      ownerID: ownerID,
      buildingCapability: BuildingCapability(
        buildableTypes: [
          BuildingType.defensiveTower,
          BuildingType.wall,
          BuildingType.library,
          BuildingType.university,
          BuildingType.sawmill,
          BuildingType.mill,
          BuildingType.masonsLodge,
          BuildingType.market,
          BuildingType.fortress,
          BuildingType.harbour,
          BuildingType.airfield,
          BuildingType.flakTower,
          BuildingType.housing,
          BuildingType.greatLibrary,
          BuildingType.arena,
          BuildingType.granary,
          BuildingType.lighthouse,
          BuildingType.spaceCentre,
          BuildingType.dataCentre,
          BuildingType.laserDefence,
          BuildingType.missileSilo,
          BuildingType.missileDefence,
          BuildingType.manhattanProject,
        ],
        actionCosts: {
          BuildingType.defensiveTower: 2,
          BuildingType.wall: 1,
          BuildingType.library: 2,
          BuildingType.university: 2,
          BuildingType.sawmill: 2,
          BuildingType.mill: 2,
          BuildingType.masonsLodge: 2,
          BuildingType.market: 2,
          BuildingType.fortress: 2,
          BuildingType.harbour: 2,
          BuildingType.airfield: 2,
          BuildingType.flakTower: 2,
          BuildingType.housing: 1,
          BuildingType.greatLibrary: 2,
          BuildingType.arena: 2,
          BuildingType.granary: 2,
          BuildingType.lighthouse: 2,
          BuildingType.spaceCentre: 2,
          BuildingType.dataCentre: 2,
          BuildingType.laserDefence: 2,
          BuildingType.missileSilo: 2,
          BuildingType.missileDefence: 2,
          BuildingType.manhattanProject: 2,
        },
      ),
    );
  }

  @override
  bool canBuild(BuildingType buildingType, Tile tile) {
    // Check if we have the capability first
    if (buildingCapability == null || !buildingCapability!.canBuild(buildingType, tile)) {
      return false;
    }
    
    // Prüfe, ob das Feld für den Bau geeignet ist. Mauern und Türme stehen
    // auf jedem begehbaren Land (auch Wald, Weizen, Stein, Eisen); alles
    // andere nur auf freiem Gelände ohne Berg.
    if (Tile.isDefence(buildingType)) {
      if (!tile.canBuildDefenceOn) return false;
    } else if (tile.type == TileType.water ||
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
    bool? isSelected,
    BuildingCapability? buildingCapability,
    CombatCapability? combatCapability,
    HarvestingCapability? harvestingCapability,
    String? ownerID,
    int? maxHealth,
    int? currentHealth,
    int? creationTurn,
    bool? hasBuiltSomething,
  }) {
    return Architect(
      id: id ?? this.id,
      position: position ?? this.position,
      actionsLeft: actionsLeft ?? this.actionsLeft,
      isSelected: isSelected ?? this.isSelected,
      buildingCapability: buildingCapability ?? this.buildingCapability,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
      creationTurn: creationTurn ?? this.creationTurn,
      hasBuiltSomething: hasBuiltSomething ?? this.hasBuiltSomething,
    );
  }

  @override
  Architect copyWithBase({
    String? id,
    Position? position,
    int? actionsLeft,
    bool? isSelected,
    int? maxHealth,
    int? currentHealth,
    BuildingCapability? buildingCapability,
    HarvestingCapability? harvestingCapability,
    String? ownerID,
    int? creationTurn,
    bool? hasBuiltSomething,
  }) {
    return Architect(
      id: id ?? this.id,
      position: position ?? this.position,
      actionsLeft: actionsLeft ?? this.actionsLeft,
      isSelected: isSelected ?? this.isSelected,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      buildingCapability: buildingCapability ?? this.buildingCapability,
      ownerID: ownerID ?? this.ownerID,
      creationTurn: creationTurn ?? this.creationTurn,
      hasBuiltSomething: hasBuiltSomething ?? this.hasBuiltSomething,
    );
  }
}
