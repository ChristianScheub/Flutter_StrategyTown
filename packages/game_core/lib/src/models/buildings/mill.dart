import '../game_rng.dart';
import '../map/position.dart';
import 'building.dart';

/// A bonus building: its effect is applied by the research rules (see
/// ResearchRules.yieldMultiplier).
class Mill extends Building {
  Mill({
    required String id,
    required Position position,
    int level = 1,
    int? maxHealth,
    int? currentHealth,
    required String ownerID,
  }) : super(
          id: id,
          type: BuildingType.mill,
          position: position,
          level: level,
          maxHealth: maxHealth,
          currentHealth: currentHealth,
          ownerID: ownerID,
        );

  factory Mill.create(Position position, {required String ownerID}) =>
      Mill(id: GameRng.nextId(), position: position, ownerID: ownerID);

  @override
  Mill copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return Mill(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }
}
