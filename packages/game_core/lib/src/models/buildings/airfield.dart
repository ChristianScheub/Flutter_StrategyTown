import '../game_rng.dart';
import '../map/position.dart';
import '../resource/resource.dart';
import '../units/unit.dart';
import 'building.dart';
import 'building_abilities.dart';

/// An airfield: trains aircraft and paratroopers, and is where aircraft refuel
/// and heal. Aircraft must end a round within their fuel range of one.
class Airfield extends Building implements UnitTrainer {
  Airfield({
    required String id,
    required Position position,
    int level = 1,
    int? maxHealth,
    int? currentHealth,
    required String ownerID,
  }) : super(
          id: id,
          type: BuildingType.airfield,
          position: position,
          level: level,
          maxHealth: maxHealth,
          currentHealth: currentHealth,
          ownerID: ownerID,
        );

  factory Airfield.create(Position position, {required String ownerID}) =>
      Airfield(id: GameRng.nextId(), position: position, ownerID: ownerID);

  @override
  Airfield copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return Airfield(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }

  static const _costs = {
    UnitType.scoutPlane: {
      ResourceType.food: 80,
      ResourceType.wood: 100,
      ResourceType.iron: 40
    },
    UnitType.fighter: {
      ResourceType.food: 140,
      ResourceType.wood: 120,
      ResourceType.iron: 120
    },
    UnitType.airship: {
      ResourceType.food: 136,
      ResourceType.wood: 112,
      ResourceType.iron: 128
    },
    UnitType.bomber: {
      ResourceType.food: 170,
      ResourceType.wood: 140,
      ResourceType.iron: 160
    },
    UnitType.transportPlane: {
      ResourceType.food: 150,
      ResourceType.wood: 140,
      ResourceType.iron: 100
    },
    UnitType.patrolBomber: {
      ResourceType.food: 160,
      ResourceType.wood: 130,
      ResourceType.iron: 140
    },
    UnitType.paratrooper: {
      ResourceType.food: 130,
      ResourceType.wood: 40,
      ResourceType.iron: 60
    },
    // The arsenal concept (stage 1): about a fighter.
    UnitType.stealthFighter: {
      ResourceType.food: 350,
      ResourceType.wood: 300,
      ResourceType.iron: 300
    },
    UnitType.stealthBomber: {
      ResourceType.food: 425,
      ResourceType.wood: 350,
      ResourceType.iron: 400
    },
    UnitType.awacs: {
      ResourceType.food: 160,
      ResourceType.wood: 130,
      ResourceType.iron: 140
    },
    UnitType.attackHelicopter: {
      ResourceType.food: 140,
      ResourceType.wood: 110,
      ResourceType.iron: 130
    },
    UnitType.jetFighter: {
      ResourceType.food: 224,
      ResourceType.wood: 180,
      ResourceType.iron: 180
    },
    UnitType.jetBomber: {
      ResourceType.food: 255,
      ResourceType.wood: 210,
      ResourceType.iron: 210
    },
    UnitType.heavyBomber: {
      ResourceType.food: 289,
      ResourceType.wood: 240,
      ResourceType.iron: 240
    },
    UnitType.strikeFighter: {
      ResourceType.food: 238,
      ResourceType.wood: 200,
      ResourceType.iron: 200
    },
    UnitType.aswHelicopter: {
      ResourceType.food: 126,
      ResourceType.wood: 100,
      ResourceType.iron: 110
    },
    UnitType.transportHelicopter: {
      ResourceType.food: 180,
      ResourceType.wood: 150,
      ResourceType.iron: 130
    },
  };

  @override
  List<UnitType> get trainableUnits => _costs.keys.toList();

  @override
  bool canTrainUnit(UnitType unitType) => _costs.containsKey(unitType);

  @override
  Map<ResourceType, int> getTrainingCost(UnitType unitType) =>
      _costs[unitType] ?? const {};
}
