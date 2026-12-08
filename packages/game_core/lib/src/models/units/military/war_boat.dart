import '../../game_rng.dart';
import '../../map/position.dart';
import '../unit.dart';
import '../civilian/unit_base_classes.dart';
import '../capabilities/combat_capability.dart';
import '../capabilities/building_capability.dart';
import '../capabilities/harvesting_capability.dart';

/// An armed boat: the warship (era II) and the cruiser (era III, lightly
/// armed but able to carry troops).
class WarBoat extends MilitaryUnit {
  const WarBoat({
    required String id,
    required UnitType type,
    required Position position,
    required int maxActions,
    int? actionsLeft,
    bool isSelected = false,
    required CombatCapability combatCapability,
    int creationTurn = 0,
    bool hasBuiltSomething = false,
    required String ownerID,
  }) : super(
          id: id,
          type: type,
          position: position,
          maxActions: maxActions,
          actionsLeft: actionsLeft ?? maxActions,
          isSelected: isSelected,
          combatCapability: combatCapability,
          creationTurn: creationTurn,
          hasBuiltSomething: hasBuiltSomething,
          ownerID: ownerID,
        );

  factory WarBoat.create(UnitType type, Position position,
      {int creationTurn = 0, required String ownerID}) {
    final cruiser = type == UnitType.cruiser;
    return WarBoat(
      id: GameRng.nextId(),
      type: type,
      position: position,
      maxActions: cruiser ? 5 : 4,
      creationTurn: creationTurn,
      ownerID: ownerID,
      combatCapability: cruiser
          ? const CombatCapability(attackValue: 9, defenseValue: 8, maxHealth: 160, attackRange: 2)
          : const CombatCapability(attackValue: 15, defenseValue: 6, maxHealth: 100, attackRange: 3),
    );
  }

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
    int? creationTurn,
    bool? hasBuiltSomething,
  }) {
    return WarBoat(
      id: id ?? this.id,
      type: type,
      position: position ?? this.position,
      maxActions: maxActions,
      actionsLeft: actionsLeft ?? this.actionsLeft,
      isSelected: isSelected ?? this.isSelected,
      combatCapability: (combatCapability ?? this.combatCapability) as CombatCapability,
      ownerID: ownerID ?? this.ownerID,
      creationTurn: creationTurn ?? this.creationTurn,
      hasBuiltSomething: hasBuiltSomething ?? this.hasBuiltSomething,
    );
  }
}
