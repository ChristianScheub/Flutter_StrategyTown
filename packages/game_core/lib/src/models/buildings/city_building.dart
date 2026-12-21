import '../game_rng.dart';
import '../map/position.dart';
import 'building.dart';

/// The buildings of the city life (housing, the landmarks and the data centre): they only
/// stand on a tile of a city and do nothing on their own; their effects are
/// in the rules (see CityArea, ResearchRules and CyberRules).
class CityBuilding extends Building {
  CityBuilding({
    required String id,
    required BuildingType type,
    required Position position,
    int level = 1,
    int? maxHealth,
    int? currentHealth,
    required String ownerID,
  })  : assert(cityLifeTypes.contains(type)),
        super(
          id: id,
          type: type,
          position: position,
          level: level,
          maxHealth: maxHealth,
          currentHealth: currentHealth,
          ownerID: ownerID,
        );

  /// The building types this class stands for.
  static const cityLifeTypes = {
    BuildingType.housing,
    BuildingType.greatLibrary,
    BuildingType.arena,
    BuildingType.granary,
    BuildingType.lighthouse,
    BuildingType.spaceCentre,
    BuildingType.dataCentre,
    BuildingType.laserDefence,
    BuildingType.missileDefence,
    BuildingType.manhattanProject,

  };

  factory CityBuilding.create(BuildingType type, Position position, {required String ownerID}) =>
      CityBuilding(id: GameRng.nextId(), type: type, position: position, ownerID: ownerID);

  @override
  CityBuilding copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return CityBuilding(
      id: id ?? this.id,
      type: type ?? this.type,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }
}
