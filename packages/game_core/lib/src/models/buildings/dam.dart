import '../game_rng.dart';
import '../map/position.dart';
import 'building.dart';

/// A dam on a water tile: land units can walk across it (a strait becomes a
/// bridge). Boats cannot pass it.
class Dam extends Building {
  Dam({
    required super.id,
    required super.position,
    super.level,
    super.maxHealth,
    super.currentHealth,
    required super.ownerID,
  }) : super(
          type: BuildingType.dam,
        );

  factory Dam.create(Position position, {required String ownerID}) =>
      Dam(id: GameRng.nextId(), position: position, ownerID: ownerID);

  @override
  Dam copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return Dam(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }
}
