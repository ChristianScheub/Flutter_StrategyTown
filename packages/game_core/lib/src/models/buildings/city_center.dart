import '../game_rng.dart';
import 'barracks.dart';
import 'building.dart';
import 'building_abilities.dart';
import '../map/position.dart';
import '../resource/resource.dart';
import '../units/unit.dart';

class CityCenter extends Building implements UnitTrainer {
  final Map<UnitType, int> unitCosts;

  /// The infantry a city hires without a barracks, oldest first. All of it needs the technology of the mercenary
  /// (`ResearchRules.canTrainAt`), and only the newest researched kind is offered (`UnitUpgradeRules.offeredIn`).
  static const List<UnitType> hired = [
    UnitType.mercenary,
    UnitType.musketeer,
    UnitType.motorizedInfantry,
    UnitType.mechanizedInfantry,
  ];

  static const Map<ResourceType, int> mercenaryCost = {ResourceType.food: 60, ResourceType.iron: 80};

  /// The name the city got and keeps (see `CityNames`); null while a game is being set up.
  final String? cityName;

  CityCenter({
    required super.id,
    required super.position,
    super.level,
    required this.unitCosts,
    super.maxHealth,
    super.currentHealth,
    required super.ownerID,
    this.cityName,
  }) : super(
          type: BuildingType.cityCenter,
        );

  factory CityCenter.create(Position position, {required String ownerID}) {
    return CityCenter(
      id: GameRng.nextId(),
      position: position,
      unitCosts: const {
        UnitType.settler: 100,
        UnitType.farmer: 50,
        UnitType.lumberjack: 40,
        UnitType.miner: 60,
        UnitType.commander: 70,
        UnitType.architect: 55,
        UnitType.spy: 60,
      },
      ownerID: ownerID,
    );
  }

  @override
  CityCenter copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
    Map<UnitType, int>? unitCosts,
    String? cityName,
  }) {
    return CityCenter(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
      unitCosts: unitCosts ?? this.unitCosts,
      cityName: cityName ?? this.cityName,
    );
  }

  @override
  Map<String, dynamic> toJson() => {...super.toJson(), if (cityName != null) 'cityName': cityName};

  // UnitTrainer implementation
  @override
  bool canTrainUnit(UnitType unitType) {
    return trainableUnits.contains(unitType);
  }

  @override
  Map<ResourceType, int> getTrainingCost(UnitType unitType) {
    if (!canTrainUnit(unitType)) return {};

    // Mercenaries are bought with iron as well; what follows them costs half as much again as in a barracks.
    if (unitType == UnitType.mercenary) return mercenaryCost;
    if (hired.contains(unitType)) {
      return Barracks.unitTypeCosts[unitType]!.map((r, v) => MapEntry(r, (3 * v + 1) ~/ 2));
    }
    // Konvertiere die Kosten in ein ResourceType-Map
    return {ResourceType.food: unitCosts[unitType] ?? 0};
  }

  // Hilfsmethode, die direkt den Nahrungspreis zurückgibt
  int getUnitCost(UnitType unitType) {
    // Get the training costs with level discount applied
    final costs = getTrainingCost(unitType);
    
    // Return the food cost if it exists, otherwise 0
    return costs[ResourceType.food] ?? 0;
  }

  @override
  List<UnitType> get trainableUnits => [
        UnitType.settler,
        UnitType.farmer,
        UnitType.lumberjack,
        UnitType.miner,
        UnitType.commander,
        UnitType.architect,
        UnitType.spy,
        ...hired, // needs mercenaries (research)
      ];

  @override
  List<Object?> get props => super.props..addAll([unitCosts, cityName]);

  @override
  CityCenter applyUpgradeValues() {
    // Reduziert die Kosten für Einheiten um 10% pro Upgrade
    final Map<UnitType, int> newUnitCosts = {};
    for (var entry in unitCosts.entries) {
      newUnitCosts[entry.key] = (entry.value * 0.9).round();
    }
    return copyWith(
      unitCosts: newUnitCosts,
    );
  }
}