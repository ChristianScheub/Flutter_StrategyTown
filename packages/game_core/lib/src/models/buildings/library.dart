import '../game_rng.dart';
import '../map/position.dart';
import 'building.dart';

class Library extends Building {
  Library({
    required super.id,
    required super.position,
    super.level,
    super.maxHealth,
    super.currentHealth,
    required super.ownerID,
  }) : super(
          type: BuildingType.library,
        );

  factory Library.create(Position position, {required String ownerID}) =>
      Library(id: GameRng.nextId(), position: position, ownerID: ownerID);

  @override
  Library copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return Library(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }
}
