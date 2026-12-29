import '../game_rng.dart';
import 'building.dart';
import '../map/position.dart';

class Wall extends Building {
  static const int baseHealth = 200;
  
  @override
  // ignore: overridden_fields
  final int currentHealth;
  @override
  // ignore: overridden_fields
  final int maxHealth;

  Wall({
    required super.id,
    required super.position,
    required super.level,
    this.currentHealth = baseHealth,
    this.maxHealth = baseHealth,
    required super.ownerID,
  }) : super(
          type: BuildingType.wall,
        );

  factory Wall.create(Position position, {required String ownerID}) {
    return Wall(
      id: GameRng.nextId(),
      position: position,
      level: 1,
      ownerID: ownerID,
    );
  }

  @override
  Wall copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? currentHealth,
    int? maxHealth,
    String? ownerID,
  }) {
    return Wall(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      currentHealth: currentHealth ?? this.currentHealth,
      maxHealth: maxHealth ?? this.maxHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }

  Wall repair() {
    return copyWith(currentHealth: maxHealth);
  }

  @override
  List<Object?> get props => [...super.props, currentHealth, maxHealth];
}
