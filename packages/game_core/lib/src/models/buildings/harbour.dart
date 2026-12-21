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
    // The arsenal concept, stage 2 (6.3, D-50): the submarine costs about a cruiser, the destroyer about a warship x1.3.
    UnitType.submarine: {ResourceType.food: 160, ResourceType.wood: 100, ResourceType.iron: 160},
    UnitType.destroyer: {ResourceType.food: 130, ResourceType.wood: 150, ResourceType.iron: 120},
    UnitType.nuclearSubmarine: {ResourceType.food: 480, ResourceType.wood: 300, ResourceType.iron: 480},
    // Stage 12 (6.3): the aircraft carrier costs about a galleon x1.5 (a galleon is 500 in all).
    UnitType.carrier: {ResourceType.food: 270, ResourceType.wood: 330, ResourceType.iron: 150},
    UnitType.galley: {ResourceType.food: 60, ResourceType.wood: 90, ResourceType.iron: 36},
    UnitType.seaDrone: {ResourceType.food: 120, ResourceType.wood: 180, ResourceType.iron: 60},
    UnitType.unmannedSubmarine: {ResourceType.food: 160, ResourceType.wood: 100, ResourceType.iron: 160},
    UnitType.missileSubmarine: {ResourceType.food: 640, ResourceType.wood: 400, ResourceType.iron: 640},
  };

  @override
  List<UnitType> get trainableUnits => _costs.keys.toList();

  @override
  bool canTrainUnit(UnitType unitType) => _costs.containsKey(unitType);

  /// What each level above 1 takes off the cost of the boats trained here.
  static const double discountPerLevel = 0.05;

  /// The share of the boat costs this harbour's level takes off: 5% per level
  /// above 1, 45% at the highest level (10). Never more, so a boat is never free.
  double get boatDiscount => discountPerLevel * (effectiveLevel - 1);

  @override
  Map<ResourceType, int> getTrainingCost(UnitType unitType) {
    final base = _costs[unitType] ?? const <ResourceType, int>{};
    final discount = boatDiscount;
    if (discount <= 0) return base;
    return base.map((k, v) => MapEntry(k, (v * (1 - discount)).round()));
  }
}
