import '../../game_rng.dart';
import '../../map/position.dart';
import '../unit.dart';
import '../unit_spec.dart';
import '../civilian/unit_base_classes.dart';
import '../capabilities/combat_capability.dart';
import '../capabilities/building_capability.dart';
import '../capabilities/harvesting_capability.dart';

/// A fighting unit whose values come from [UnitSpecs]: riders, mercenaries,
/// musketeers, dragoons, tanks, rams, cannons and the armed ships. A new
/// fighter needs a table entry, not a new class.
class SpecUnit extends MilitaryUnit {
  const SpecUnit({
    required super.id,
    required super.type,
    required super.position,
    required super.maxActions,
    int? actionsLeft,
    super.halfPoint,
    super.isSelected,
    required super.combatCapability,
    super.creationTurn,
    super.hasBuiltSomething,
    required super.ownerID,
  }) : super(
          actionsLeft: actionsLeft ?? maxActions,
        );

  factory SpecUnit.create(UnitType type, Position position,
      {int creationTurn = 0, required String ownerID}) {
    final spec = UnitSpecs.of(type);
    return SpecUnit(
      id: GameRng.nextId(),
      type: type,
      position: position,
      maxActions: spec.actions,
      creationTurn: creationTurn,
      ownerID: ownerID,
      combatCapability: CombatCapability(
        attackValue: spec.attack,
        defenseValue: spec.defense,
        maxHealth: spec.health,
        attackRange: spec.range,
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
    return SpecUnit(
      id: id ?? this.id,
      type: type,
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
