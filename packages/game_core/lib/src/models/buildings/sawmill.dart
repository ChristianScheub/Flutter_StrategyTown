import '../game_rng.dart';
import '../map/position.dart';
import 'building.dart';

/// A bonus building: its effect is applied by the research rules (see
/// ResearchRules.yieldMultiplier).
class Sawmill extends Building {
  Sawmill({
    required super.id,
    required super.position,
    super.level,
    super.maxHealth,
    super.currentHealth,
    required super.ownerID,
  }) : super(
          type: BuildingType.sawmill,
        );

  factory Sawmill.create(Position position, {required String ownerID}) =>
      Sawmill(id: GameRng.nextId(), position: position, ownerID: ownerID);

  @override
  Sawmill copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return Sawmill(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }
}
