import '../../game_rng.dart';
import '../../map/position.dart';
import '../../map/tile.dart';
import '../../resource/resource.dart';
import '../unit.dart';
import '../unit_spec.dart';
import '../unit_abilities.dart';
import 'unit_base_classes.dart';
import '../capabilities/building_capability.dart';
import '../capabilities/combat_capability.dart';
import '../capabilities/harvesting_capability.dart';

/// An unarmed boat: the scout boat (carries land units across the water), the
/// fishing boat (catches fish, which become food), the minelayer (lays mines
/// and builds sea barriers) and the minesweeper (clears mines).
class CivilianBoat extends CivilianUnit implements HarvesterUnit {
  @override
  // ignore: overridden_fields
  final HarvestingCapability? harvestingCapability;

  const CivilianBoat({
    required super.id,
    required super.type,
    required super.position,
    required super.maxActions,
    int? actionsLeft,
    super.halfPoint,
    super.isSelected,
    super.maxHealth = 60,
    super.currentHealth,
    super.creationTurn,
    super.hasBuiltSomething,
    required super.ownerID,
    this.harvestingCapability,
  }) : super(
          actionsLeft: actionsLeft ?? maxActions,
          harvestingCapability: harvestingCapability,
        );

  factory CivilianBoat.create(UnitType type, Position position,
      {int creationTurn = 0, required String ownerID}) {
    final spec = UnitSpecs.of(type);
    return CivilianBoat(
      id: GameRng.nextId(),
      type: type,
      position: position,
      maxActions: spec.actions,
      maxHealth: spec.health,
      creationTurn: creationTurn,
      ownerID: ownerID,
      harvestingCapability: spec.harvestFood > 0
          ? HarvestingCapability(
              harvestEfficiency: {ResourceType.food: spec.harvestFood},
              actionCosts: const {ResourceType.food: 1},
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
    return CivilianBoat(
      id: id ?? this.id,
      type: type,
      position: position ?? this.position,
      maxActions: maxActions,
      actionsLeft: actionsLeft ?? this.actionsLeft,
      halfPoint: halfPoint ?? this.halfPoint,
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
    bool? halfPoint,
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
        halfPoint: halfPoint,
        isSelected: isSelected,
        maxHealth: maxHealth,
        currentHealth: currentHealth,
        harvestingCapability: harvestingCapability,
        ownerID: ownerID,
        creationTurn: creationTurn,
        hasBuiltSomething: hasBuiltSomething,
      ) as CivilianBoat;
}
