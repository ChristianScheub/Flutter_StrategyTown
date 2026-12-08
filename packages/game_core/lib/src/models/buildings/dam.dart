import '../game_rng.dart';
import '../map/position.dart';
import 'building.dart';

/// A dam on a water tile: land units can walk across it (a strait becomes a
/// bridge). Boats cannot pass it.
class Dam extends Building {
  Dam({
    required String id,
    required Position position,
    int level = 1,
    int? maxHealth,
    int? currentHealth,
    required String ownerID,
  }) : super(
          id: id,
          type: BuildingType.dam,
          position: position,
          level: level,
          maxHealth: maxHealth,
          currentHealth: currentHealth,
          ownerID: ownerID,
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
