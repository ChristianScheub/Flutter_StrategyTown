import '../game_rng.dart';
import '../map/position.dart';
import 'building.dart';

class University extends Building {
  University({
    required super.id,
    required super.position,
    super.level,
    super.maxHealth,
    super.currentHealth,
    required super.ownerID,
  }) : super(
          type: BuildingType.university,
        );

  factory University.create(Position position, {required String ownerID}) =>
      University(id: GameRng.nextId(), position: position, ownerID: ownerID);

  @override
  University copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return University(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }
}
