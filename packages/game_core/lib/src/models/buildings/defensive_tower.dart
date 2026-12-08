import '../game_rng.dart';
import 'building.dart';
import 'building_abilities.dart';
import '../map/position.dart';
import '../game/game_state.dart';
import '../combat/combat_system.dart';
import '../units/military/virtual_tower.dart';
import '../units/capabilities/combat_capability.dart';

class DefensiveTower extends Building implements DefensiveStructure {
  final int baseAttackValue;
  final String ownerID;
  
  DefensiveTower({
    required String id,
    required Position position,
    int level = 1,
    required this.baseAttackValue,
    int? maxHealth,
    int? currentHealth,
    required this.ownerID,
  }) : super(
          id: id,
          type: BuildingType.defensiveTower,
          position: position,
          level: level,
          maxHealth: maxHealth,
          currentHealth: currentHealth,
          ownerID: ownerID,
        );

  factory DefensiveTower.create(Position position, {int? baseAttackValue, required String ownerID}) {
    return DefensiveTower(
      id: GameRng.nextId(),
      position: position,
      baseAttackValue: baseAttackValue ?? 10,
      ownerID: ownerID,
    );
  }

  @override
  DefensiveTower copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
    int? baseAttackValue,
  }) {
    return DefensiveTower(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
      baseAttackValue: baseAttackValue ?? this.baseAttackValue,
    );
  }

  @override
  DefensiveTower upgrade() {
    return copyWith(
      level: level + 1,
      maxHealth: (maxHealth * 1.2).round(),
      currentHealth: currentHealth + ((maxHealth * 1.2).round() - maxHealth), // keeps damage, adds the gain
      baseAttackValue: (baseAttackValue * 1.3).round(), // 30% mehr Schaden pro Level
    );
  }

  @override
  DefensiveTower applyUpgradeValues() {
    // Beispiel: erhöhe den Angriffswert pro Level
    return copyWith(
      baseAttackValue: (baseAttackValue * 1.3).round(),
    );
  }

  // DefensiveStructure implementation
  @override
  int get defenseBonus => 3 * level; // +3 Verteidigung pro Level

  @override
  int get garrisonCapacity => 2; // Fester Wert für Türme

  @override
  int get attackRange => 5; // Fixed tower range

  @override
  int get attackValue => (baseAttackValue * (1 + (level - 1) * 0.3)).round(); // +30% pro Level

  /// Creates a virtual unit for tower attacks
  VirtualUnit _createVirtualAttackUnit() {
    return VirtualUnit(
      id: '${id}_virtual',
      position: position,
      maxActions: 1,
      actionsLeft: 1,
      isSelected: false,
      combatCapability: CombatCapability(
        attackValue: attackValue,
        defenseValue: 0,
        maxHealth: 999,
        attackRange: attackRange,
      ),
      creationTurn: 0,
      hasBuiltSomething: false,
      ownerID: ownerID, // Pass the tower's owner ID to the virtual unit
    );
  }

  /// Fires at the first unit of another owner within range.
  GameState performAutoAttack(GameState state) {
    final target = state.units
        .where((u) => u.ownerID != ownerID && u.position.manhattanDistance(position) <= attackRange)
        .firstOrNull;
    if (target == null) return state;
    return CombatSystem.performAttack(state, _createVirtualAttackUnit(), target);
  }

  @override
  List<Object?> get props => [...super.props, baseAttackValue, ownerID];
}
