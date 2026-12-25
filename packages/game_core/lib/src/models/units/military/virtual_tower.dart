import '../../map/position.dart';
import '../unit.dart';
import '../civilian/unit_base_classes.dart';
import '../capabilities/combat_capability.dart';
import '../capabilities/building_capability.dart';
import '../capabilities/harvesting_capability.dart';

/// Eine virtuelle Einheit, die den Angriffsbereich eines Turms repräsentiert
class VirtualUnit extends MilitaryUnit {
  const VirtualUnit({
    required super.id,
    required super.position,
    required super.maxActions,
    required super.actionsLeft,
    super.halfPoint,
    required super.isSelected,
    required super.combatCapability,
    super.creationTurn,
    super.hasBuiltSomething,
    required super.ownerID,
  }) : super(
          type: UnitType.virtualTower,
        );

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
    return VirtualUnit(
      id: id ?? this.id,
      position: position ?? this.position,
      maxActions: maxActions,
      actionsLeft: actionsLeft ?? this.actionsLeft,
      halfPoint: halfPoint ?? this.halfPoint,
      isSelected: isSelected ?? this.isSelected,
      combatCapability: (combatCapability ?? this.combatCapability) as CombatCapability,
      ownerID: ownerID ?? this.ownerID,
      creationTurn: creationTurn ?? this.creationTurn,
      hasBuiltSomething: hasBuiltSomething ?? this.hasBuiltSomething,
    );
  }
}
