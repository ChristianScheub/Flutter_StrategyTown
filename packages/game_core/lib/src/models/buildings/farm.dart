import '../game_rng.dart';
import 'building.dart';
import '../map/position.dart';
import '../resource/resource.dart';
import '../../rules/economy_rules.dart';

class Farm extends Building {
  final int foodPerTurn;

  Farm({
    required String id,
    required Position position,
    int level = 1,
    required this.foodPerTurn,
    int? maxHealth,
    int? currentHealth,
    required String ownerID,
  }) : super(
          id: id,
          type: BuildingType.farm,
          position: position,
          level: level,
          maxHealth: maxHealth,
          currentHealth: currentHealth,
          ownerID: ownerID,
        );

  factory Farm.create(Position position, {Map<ResourceType, int>? productionValues, required String ownerID}) {
    final food = productionValues != null && productionValues.containsKey(ResourceType.food)
        ? productionValues[ResourceType.food]!
        : (baseProductionValues[BuildingType.farm]?[ResourceType.food] ?? 10);
    return Farm(
      id: GameRng.nextId(),
      position: position,
      foodPerTurn: food,
      ownerID: ownerID,
    );
  }

  @override
  Farm copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
    int? foodPerTurn,
  }) {
    return Farm(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
      foodPerTurn: foodPerTurn ?? this.foodPerTurn,
    );
  }

  @override
  Farm applyUpgradeValues() {
    return copyWith(foodPerTurn: EconomyRules.nextStoredYield(foodPerTurn, level));
  }

  // ResourceProducer implementation
  @override
  Map<ResourceType, int> getProduction() {
    // What the farm pays out (before research and bonus buildings).
    return {ResourceType.food: foodPerTurn};
  }

  @override
  List<Object?> get props => [...super.props, foodPerTurn];
}