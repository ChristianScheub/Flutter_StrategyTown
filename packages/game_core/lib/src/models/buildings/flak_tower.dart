import '../combat/combat_system.dart';
import '../game/game_state.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/fog_of_war.dart';
import '../../rules/research_rules.dart';
import '../../rules/stealth_rules.dart';
import '../game_rng.dart';
import '../map/position.dart';
import 'building.dart';

/// Anti-air: fires once per round at enemy aircraft in range and ignores
/// everything on the ground.
class FlakTower extends Building {
  static const int baseRange = 6;
  static const int baseAttack = 18;

  FlakTower({
    required String id,
    required Position position,
    int level = 1,
    int? maxHealth,
    int? currentHealth,
    required String ownerID,
  }) : super(
          id: id,
          type: BuildingType.flakTower,
          position: position,
          level: level,
          maxHealth: maxHealth,
          currentHealth: currentHealth,
          ownerID: ownerID,
        );

  factory FlakTower.create(Position position, {required String ownerID}) =>
      FlakTower(id: GameRng.nextId(), position: position, ownerID: ownerID);

  @override
  FlakTower copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return FlakTower(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }

  int get attackValue => (baseAttack * (1 + (level - 1) * 0.3)).round();

  /// Shoots the nearest enemy aircraft within range.
  GameState performAutoAttack(GameState state, {int rangeBonus = 0}) {
    final range = baseRange + rangeBonus;
    // The flak tower sees what its owner's side sees: a stealth aircraft that no detector of the side found is not a target (6.2.2 rule 8).
    final concealed = StealthRules.anyStealth(state.units)
        ? StealthRules.concealedFrom(state, Vision.sideOf(state, ownerID))
        : const <String>{};
    final targets = state.units
        .where((u) =>
            u.isAir &&
            !u.spec.expendable &&
            (concealed.isEmpty || !concealed.contains(u.id)) &&
            DiplomacyRules.atWar(state, ownerID, u.ownerID) &&
            u.position.manhattanDistance(position) <= range)
        .toList()
      ..sort((a, b) => a.position
          .manhattanDistance(position)
          .compareTo(b.position.manhattanDistance(position)));
    if (targets.isEmpty) return state;
    return CombatSystem.damageUnit(state, targets.first, ResearchRules.towerDamage(state, ownerID, attackValue), ownerID);
  }
}
