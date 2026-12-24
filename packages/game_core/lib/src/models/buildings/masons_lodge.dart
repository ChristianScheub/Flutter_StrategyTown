import '../game_rng.dart';
import '../map/position.dart';
import 'building.dart';

/// A bonus building: its effect is applied by the research rules (see
/// ResearchRules.yieldMultiplier).
class MasonsLodge extends Building {
  MasonsLodge({
    required super.id,
    required super.position,
    super.level,
    super.maxHealth,
    super.currentHealth,
    required super.ownerID,
  }) : super(
          type: BuildingType.masonsLodge,
        );

  factory MasonsLodge.create(Position position, {required String ownerID}) =>
      MasonsLodge(id: GameRng.nextId(), position: position, ownerID: ownerID);

  @override
  MasonsLodge copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return MasonsLodge(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }
}
