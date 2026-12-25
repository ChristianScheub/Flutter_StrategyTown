import '../../game_rng.dart';

import '../../map/position.dart';
import '../unit.dart';
import '../civilian/unit_base_classes.dart';
import '../capabilities/combat_capability.dart';
import '../capabilities/building_capability.dart';
import '../capabilities/harvesting_capability.dart';

/// Soldatentrupp - eine defensive Kampfeinheit mit hohem Verteidigungswert
class SoldierTroop extends MilitaryUnit {
  const SoldierTroop({
    required super.id,
    required super.position,
    super.actionsLeft = 2,
    super.halfPoint,
    super.isSelected,
    required super.combatCapability,
    super.creationTurn,
    super.hasBuiltSomething,
    required super.ownerID,
  }) : super(
          type: UnitType.soldierTroop,
          maxActions: 2,
        );

  factory SoldierTroop.create(Position position, {int creationTurn = 0, required String ownerID}) {
    return SoldierTroop(
      id: GameRng.nextId(),
      position: position,
      creationTurn: creationTurn,
      ownerID: ownerID,
      combatCapability: const CombatCapability(
        attackValue: 10,
        defenseValue: 5,
        maxHealth: 80,
      ),
    );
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
    return SoldierTroop(
      id: id ?? this.id,
      position: position ?? this.position,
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
