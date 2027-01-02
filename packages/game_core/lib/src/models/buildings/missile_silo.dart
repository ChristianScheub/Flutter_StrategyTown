import '../game_rng.dart';
import '../map/position.dart';
import '../resource/resource.dart';
import '../units/unit.dart';
import 'building.dart';
import 'building_abilities.dart';

/// Trains stationary missiles that launch from this tile.
class MissileSilo extends Building implements UnitTrainer {
  MissileSilo({
    required super.id,
    required super.position,
    super.level,
    super.maxHealth,
    super.currentHealth,
    required super.ownerID,
  }) : super(
          type: BuildingType.missileSilo,
        );

  factory MissileSilo.create(Position position, {required String ownerID}) =>
      MissileSilo(id: GameRng.nextId(), position: position, ownerID: ownerID);

  @override
  MissileSilo copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return MissileSilo(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }

  static const int perCity = 2;
  static const int missileCapacity = 4;
  /// The list prices.
  static const Map<UnitType, Map<ResourceType, int>> costs = {
    UnitType.v2Rocket: {ResourceType.food: 600, ResourceType.iron: 480},
    UnitType.cruiseMissile: {ResourceType.food: 400, ResourceType.iron: 320},
    UnitType.ballisticMissile: {ResourceType.food: 800, ResourceType.iron: 640},
    UnitType.icbm: {ResourceType.food: 1600, ResourceType.iron: 1280},
    UnitType.nuclearWarhead: {ResourceType.food: 4000, ResourceType.iron: 3200},
  };

  @override
  List<UnitType> get trainableUnits => costs.keys.toList();

  @override
  bool canTrainUnit(UnitType unitType) => costs.containsKey(unitType);

  @override
  Map<ResourceType, int> getTrainingCost(UnitType unitType) =>
      costs[unitType] ?? const {};
}
