import '../game_rng.dart';
import '../map/position.dart';
import '../resource/resource.dart';
import '../units/unit.dart';
import 'barracks.dart';
import 'building.dart';
import 'building_abilities.dart';

/// A fortress: strong walls, a tower's fire (see TurnService) and a place to
/// train soldiers, all in one building.
class Fortress extends Building implements UnitTrainer {
  Fortress({
    required super.id,
    required super.position,
    super.level,
    int? maxHealth,
    int? currentHealth,
    required super.ownerID,
  }) : super(
          type: BuildingType.fortress,
          maxHealth: maxHealth ?? 400,
          currentHealth: currentHealth ?? maxHealth ?? 400,
        );

  factory Fortress.create(Position position, {required String ownerID}) =>
      Fortress(id: GameRng.nextId(), position: position, ownerID: ownerID);

  @override
  Fortress copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return Fortress(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }

  // UnitTrainer: line soldiers and knights of a barracks of level 3, and the generations that follow them
  @override
  List<UnitType> get trainableUnits => const [
        UnitType.archer,
        UnitType.soldierTroop,
        UnitType.musketeer,
        UnitType.machineGunTeam,
        UnitType.knight,
        UnitType.motorizedInfantry,
        UnitType.mechanizedInfantry,
        UnitType.tank,
        UnitType.heavyTank,
        UnitType.mainBattleTank,
      ];

  @override
  bool canTrainUnit(UnitType unitType) => trainableUnits.contains(unitType);

  @override
  Map<ResourceType, int> getTrainingCost(UnitType unitType) {
    if (!canTrainUnit(unitType)) return {};
    return Barracks(id: id, position: position, level: 3, ownerID: ownerID)
        .getTrainingCost(unitType);
  }
}
