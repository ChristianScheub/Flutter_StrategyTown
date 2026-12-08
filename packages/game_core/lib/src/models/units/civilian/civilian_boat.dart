import '../../game_rng.dart';
import '../../map/position.dart';
import '../../map/tile.dart';
import '../../resource/resource.dart';
import '../unit.dart';
import '../unit_abilities.dart';
import 'unit_base_classes.dart';
import '../capabilities/building_capability.dart';
import '../capabilities/combat_capability.dart';
import '../capabilities/harvesting_capability.dart';

/// An unarmed boat: the scout boat (carries land units across the water) and
/// the fishing boat (catches fish, which become food).
class CivilianBoat extends CivilianUnit implements HarvesterUnit {
  final HarvestingCapability? harvestingCapability;

  const CivilianBoat({
    required String id,
    required UnitType type,
    required Position position,
    required int maxActions,
    int? actionsLeft,
    bool isSelected = false,
    int maxHealth = 60,
    int? currentHealth,
    int creationTurn = 0,
    bool hasBuiltSomething = false,
    required String ownerID,
    this.harvestingCapability,
  }) : super(
          id: id,
          type: type,
          position: position,
          maxActions: maxActions,
          actionsLeft: actionsLeft ?? maxActions,
          isSelected: isSelected,
          maxHealth: maxHealth,
          currentHealth: currentHealth,
          creationTurn: creationTurn,
          hasBuiltSomething: hasBuiltSomething,
          ownerID: ownerID,
          harvestingCapability: harvestingCapability,
        );

  factory CivilianBoat.create(UnitType type, Position position,
      {int creationTurn = 0, required String ownerID}) {
    final fishing = type == UnitType.fishingBoat;
    return CivilianBoat(
      id: GameRng.nextId(),
      type: type,
      position: position,
      maxActions: fishing ? 3 : 5,
      maxHealth: fishing ? 50 : 70,
      creationTurn: creationTurn,
      ownerID: ownerID,
      harvestingCapability: fishing
          ? const HarvestingCapability(
              harvestEfficiency: {ResourceType.food: 20},
              actionCosts: {ResourceType.food: 1},
            )
          : null,
    );
  }

  @override
  bool canHarvest(ResourceType resourceType, Tile tile) =>
      harvestingCapability != null &&
      tile.type == TileType.water &&
      tile.resourceType == resourceType &&
      harvestingCapability!.harvestEfficiency.containsKey(resourceType);

  @override
  int getHarvestAmount(ResourceType resourceType) =>
      harvestingCapability?.getHarvestAmount(resourceType) ?? 0;

  @override
  int getHarvestActionCost(ResourceType resourceType) =>
      harvestingCapability?.getHarvestActionCost(resourceType) ?? 999;

  @override
  Unit copyWith({
    String? id,
    Position? position,
    int? actionsLeft,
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
    return CivilianBoat(
      id: id ?? this.id,
      type: type,
      position: position ?? this.position,
      maxActions: maxActions,
      actionsLeft: actionsLeft ?? this.actionsLeft,
      isSelected: isSelected ?? this.isSelected,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
      creationTurn: creationTurn ?? this.creationTurn,
      hasBuiltSomething: hasBuiltSomething ?? this.hasBuiltSomething,
      harvestingCapability: harvestingCapability ?? this.harvestingCapability,
    );
  }

  @override
  CivilianBoat copyWithBase({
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
  }) =>
      copyWith(
        id: id,
        position: position,
        actionsLeft: actionsLeft,
        isSelected: isSelected,
        maxHealth: maxHealth,
        currentHealth: currentHealth,
        harvestingCapability: harvestingCapability,
        ownerID: ownerID,
        creationTurn: creationTurn,
        hasBuiltSomething: hasBuiltSomething,
      ) as CivilianBoat;
}
