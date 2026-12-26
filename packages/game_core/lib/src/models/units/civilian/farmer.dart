import '../../game_rng.dart';

import '../../buildings/building.dart';
import '../../map/position.dart';
import '../../map/tile.dart';
import '../../resource/resource.dart';
import '../unit.dart';
import '../unit_abilities.dart';
import 'unit_base_classes.dart';
import '../capabilities/building_capability.dart';
import '../capabilities/harvesting_capability.dart';
import '../capabilities/combat_capability.dart';

/// Farmer - eine spezialisierte Zivileinheit, die Bauernhöfe bauen und 
/// Nahrung sammeln kann
class Farmer extends CivilianUnit implements BuilderUnit, HarvesterUnit {
  @override
  // ignore: overridden_fields
  final BuildingCapability? buildingCapability;
  @override
  // ignore: overridden_fields
  final HarvestingCapability? harvestingCapability;

  const Farmer({
    required super.id,
    required super.position,
    super.actionsLeft = 3,
    super.halfPoint,
    super.isSelected,
    super.maxHealth,
    super.currentHealth,
    super.creationTurn,
    super.hasBuiltSomething,
    required super.ownerID,
    this.buildingCapability,
    this.harvestingCapability,
  }) : super(
          type: UnitType.farmer,
          maxActions: 3,
          buildingCapability: buildingCapability,
          harvestingCapability: harvestingCapability,
        );

  factory Farmer.create(Position position, {int creationTurn = 0, required String ownerID}) {
    return Farmer(
      id: GameRng.nextId(),
      position: position,
      creationTurn: creationTurn,
      ownerID: ownerID,
      buildingCapability: BuildingCapability(
        buildableTypes: [BuildingType.farm],
        actionCosts: {BuildingType.farm: 2},
      ),
      harvestingCapability: HarvestingCapability(
        harvestEfficiency: {ResourceType.food: 15},
        actionCosts: {ResourceType.food: 1},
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
    if (!tile.canBuildFarm()) {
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
  bool canHarvest(ResourceType resourceType, Tile tile) {
    return harvestingCapability?.canHarvest(resourceType, tile) ?? false;
  }

  @override
  int getHarvestAmount(ResourceType resourceType) {
    return harvestingCapability?.getHarvestAmount(resourceType) ?? 0;
  }

  @override
  int getHarvestActionCost(ResourceType resourceType) {
    return harvestingCapability?.getHarvestActionCost(resourceType) ?? 999;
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
    CombatCapability? combatCapability, // für Signatur-Kompatibilität
    String? ownerID,
    int? maxHealth,
    int? currentHealth,
    int? creationTurn,
    bool? hasBuiltSomething,
  }) {
    return Farmer(
      id: id ?? this.id,
      position: position ?? this.position,
      actionsLeft: actionsLeft ?? this.actionsLeft,
      halfPoint: halfPoint ?? this.halfPoint,
      isSelected: isSelected ?? this.isSelected,
      buildingCapability: buildingCapability ?? this.buildingCapability,
      harvestingCapability: harvestingCapability ?? this.harvestingCapability,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
      creationTurn: creationTurn ?? this.creationTurn,
      hasBuiltSomething: hasBuiltSomething ?? this.hasBuiltSomething,
    );
  }

  @override
  Farmer copyWithBase({
    String? id,
    Position? position,
    int? actionsLeft,
    bool? halfPoint,
    bool? isSelected,
    int? maxHealth,
    int? currentHealth,
    BuildingCapability? buildingCapability,
    HarvestingCapability? harvestingCapability,
    String? ownerID,
    int? creationTurn,
    bool? hasBuiltSomething,
  }) {
    return Farmer(
      id: id ?? this.id,
      position: position ?? this.position,
      actionsLeft: actionsLeft ?? this.actionsLeft,
      halfPoint: halfPoint ?? this.halfPoint,
      isSelected: isSelected ?? this.isSelected,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
      buildingCapability: buildingCapability ?? this.buildingCapability,
      harvestingCapability: harvestingCapability ?? this.harvestingCapability,
      creationTurn: creationTurn ?? this.creationTurn,
      hasBuiltSomething: hasBuiltSomething ?? this.hasBuiltSomething,
    );
  }

  /// Spezialisierte Methode für Farmer: Düngen eines Feldes für bessere Erträge
  Farmer fertilizeField() {
    // Verbraucht einen Aktionspunkt
    return copyWith(actionsLeft: actionsLeft - 1) as Farmer;
  }
}