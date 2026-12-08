import '../game_rng.dart';
import '../map/position.dart';
import '../resource/resource.dart';
import '../units/unit.dart';
import 'building.dart';
import 'building_abilities.dart';

/// A harbour: stands on land right next to the water and trains boats, which
/// appear on a free water tile beside it (never on the harbour's land tile).
class Harbour extends Building implements UnitTrainer {
  Harbour({
    required String id,
    required Position position,
    int level = 1,
    int? maxHealth,
    int? currentHealth,
    required String ownerID,
  }) : super(
          id: id,
          type: BuildingType.harbour,
          position: position,
          level: level,
          maxHealth: maxHealth,
          currentHealth: currentHealth,
          ownerID: ownerID,
        );

  factory Harbour.create(Position position, {required String ownerID}) =>
      Harbour(id: GameRng.nextId(), position: position, ownerID: ownerID);

  @override
  Harbour copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return Harbour(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }

  static const _costs = {
    UnitType.scoutBoat: {ResourceType.food: 60, ResourceType.wood: 120},
    UnitType.fishingBoat: {ResourceType.food: 40, ResourceType.wood: 100},
    UnitType.warship: {ResourceType.food: 100, ResourceType.wood: 150, ResourceType.iron: 60},
    UnitType.cruiser: {ResourceType.food: 160, ResourceType.wood: 100, ResourceType.iron: 160},
    UnitType.minelayer: {ResourceType.food: 70, ResourceType.wood: 100, ResourceType.iron: 40},
    UnitType.minesweeper: {ResourceType.food: 70, ResourceType.wood: 100, ResourceType.iron: 30},
    UnitType.galleon: {ResourceType.food: 180, ResourceType.wood: 220, ResourceType.iron: 100},
    UnitType.flakCruiser: {ResourceType.food: 170, ResourceType.wood: 120, ResourceType.iron: 150},
  };

  @override
  List<UnitType> get trainableUnits => _costs.keys.toList();

  @override
  bool canTrainUnit(UnitType unitType) => _costs.containsKey(unitType);

  @override
  Map<ResourceType, int> getTrainingCost(UnitType unitType) => _costs[unitType] ?? const {};
}
