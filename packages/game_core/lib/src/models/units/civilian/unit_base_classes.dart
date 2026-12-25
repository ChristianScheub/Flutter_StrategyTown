import '../../map/position.dart';
import '../unit.dart';
import '../capabilities/combat_capability.dart';
import '../capabilities/building_capability.dart';
import '../capabilities/harvesting_capability.dart';

/// Basisklasse für alle zivilen Einheiten im Spiel
abstract class CivilianUnit extends Unit {
  @override
  final int maxHealth;
  @override
  final int currentHealth;

  const CivilianUnit({
    required super.id,
    required super.type,
    required super.position,
    required super.maxActions,
    required super.actionsLeft,
    super.halfPoint,
    this.maxHealth = 50,
    int? currentHealth,
    super.isSelected,
    super.buildingCapability,
    super.harvestingCapability,
    required super.ownerID,
    super.creationTurn,
    super.hasBuiltSomething,
  }) : currentHealth = currentHealth ?? maxHealth;

  CivilianUnit copyWithBase({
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
  });

  @override
  Map<String, dynamic> copyWithBaseValues({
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
    return {
      'id': id ?? this.id,
      'position': position ?? this.position,
      'actionsLeft': actionsLeft ?? this.actionsLeft,
      'halfPoint': halfPoint ?? this.halfPoint,
      'isSelected': isSelected ?? this.isSelected,
      'buildingCapability': buildingCapability ?? this.buildingCapability,
      'harvestingCapability': harvestingCapability ?? this.harvestingCapability,
      'combatCapability': combatCapability ?? this.combatCapability,
      'ownerID': ownerID ?? this.ownerID,
      'creationTurn': creationTurn ?? this.creationTurn,
      'hasBuiltSomething': hasBuiltSomething ?? this.hasBuiltSomething,
    };
  }
}

/// Basisklasse für alle militärischen Einheiten im Spiel
abstract class MilitaryUnit extends Unit {
  const MilitaryUnit({
    required super.id,
    required super.type,
    required super.position,
    required super.maxActions,
    required super.actionsLeft,
    super.halfPoint,
    super.isSelected,
    required CombatCapability super.combatCapability,
    super.buildingCapability,
    super.harvestingCapability,
    required super.ownerID,
    super.creationTurn,
    super.hasBuiltSomething,
  });
  
  @override
  Map<String, dynamic> copyWithBaseValues({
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
    return {
      'id': id ?? this.id,
      'position': position ?? this.position,
      'actionsLeft': actionsLeft ?? this.actionsLeft,
      'halfPoint': halfPoint ?? this.halfPoint,
      'isSelected': isSelected ?? this.isSelected,
      'buildingCapability': buildingCapability ?? this.buildingCapability,
      'harvestingCapability': harvestingCapability ?? this.harvestingCapability,
      'combatCapability': combatCapability ?? this.combatCapability,
      'ownerID': ownerID ?? this.ownerID,
      'creationTurn': creationTurn ?? this.creationTurn,
      'hasBuiltSomething': hasBuiltSomething ?? this.hasBuiltSomething,
    };
  }
}
