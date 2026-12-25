import '../../game_rng.dart';
import '../../buildings/building.dart';
import '../../map/position.dart';
import '../../resource/resource.dart';
import '../unit.dart';
import '../capabilities/combat_capability.dart';
import '../capabilities/harvesting_capability.dart';
import '../capabilities/building_capability.dart';
import '../../map/tile.dart';
import 'unit_base_classes.dart';
import '../unit_abilities.dart';

/// Holzfäller - eine spezialisierte Zivileinheit, die Holzfällerlager bauen und
/// Holz sammeln kann
class Lumberjack extends CivilianUnit implements BuilderUnit, HarvesterUnit {
  @override
  // ignore: overridden_fields
  final BuildingCapability? buildingCapability;
  @override
  // ignore: overridden_fields
  final HarvestingCapability? harvestingCapability;

  const Lumberjack({
    required super.id,
    required super.position,
    super.actionsLeft = 4,
    super.halfPoint,
    super.isSelected,
    super.maxHealth,
    super.currentHealth,
    super.creationTurn,
    super.hasBuiltSomething,
    required super.ownerID,
    this.harvestingCapability,
    this.buildingCapability,
  }) : super(
          type: UnitType.lumberjack,
          maxActions: 4,
          buildingCapability: buildingCapability,
          harvestingCapability: harvestingCapability,
        );

  factory Lumberjack.create(Position position, {int creationTurn = 0, required String ownerID}) {
    return Lumberjack(
      id: GameRng.nextId(),
      position: position,
      creationTurn: creationTurn,
      ownerID: ownerID,
      buildingCapability: BuildingCapability(
        buildableTypes: [BuildingType.lumberCamp],
        actionCosts: {BuildingType.lumberCamp: 2},
      ),
      harvestingCapability: HarvestingCapability(
        harvestEfficiency: {ResourceType.wood: 5},
        actionCosts: {ResourceType.wood: 1},
      ),
    );
  }

  @override
  bool canBuild(BuildingType buildingType, Tile tile) {
    if (buildingCapability == null || !buildingCapability!.canBuild(buildingType, tile)) {
      return false;
    }
    if (!tile.canBuildLumberCamp()) {
      return false;
    }
    return actionsLeft >= getBuildActionCost(buildingType);
  }

  @override
  int getBuildActionCost(BuildingType buildingType) {
    return buildingCapability?.getBuildActionCost(buildingType) ?? 999;
  }

  @override
  bool canHarvest(ResourceType resourceType, Tile tile) {
    if (harvestingCapability == null || !harvestingCapability!.canHarvest(resourceType, tile)) {
      return false;
    }
    // Only allow harvesting wood on forest tiles
    return tile.type == TileType.forest && resourceType == ResourceType.wood;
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
    CombatCapability? combatCapability,
    String? ownerID,
    int? maxHealth,
    int? currentHealth,
    int? creationTurn,
    bool? hasBuiltSomething,
  }) {
    return Lumberjack(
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
  Lumberjack copyWithBase({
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
    return Lumberjack(
      id: id ?? this.id,
      position: position ?? this.position,
      actionsLeft: actionsLeft ?? this.actionsLeft,
      halfPoint: halfPoint ?? this.halfPoint,
      isSelected: isSelected ?? this.isSelected,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      buildingCapability: buildingCapability ?? this.buildingCapability,
      harvestingCapability: harvestingCapability ?? this.harvestingCapability,
      ownerID: ownerID ?? this.ownerID,
      creationTurn: creationTurn ?? this.creationTurn,
      hasBuiltSomething: hasBuiltSomething ?? this.hasBuiltSomething,
    );
  }

  /// Spezialisierte Methode für Holzfäller: Schärft die Axt für bessere Holzernte
  Lumberjack sharpenAxe() {
    if (harvestingCapability == null || !canAct) return this;
    final currentHarvestAmount = harvestingCapability!.getHarvestAmount(ResourceType.wood);
    final newHarvestAmount = (currentHarvestAmount * 1.5).round();
    return copyWith(
      actionsLeft: actionsLeft - 1,
      harvestingCapability: harvestingCapability!.copyWith(
        harvestEfficiency: {ResourceType.wood: newHarvestAmount},
      ),
    ) as Lumberjack;
  }
}
