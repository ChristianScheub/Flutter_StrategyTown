import '../game_rng.dart';
import 'building.dart';
import '../map/position.dart';
import '../resource/resource.dart';
import '../../rules/economy_rules.dart';

class Mine extends Building {
  final int stonePerTurn;
  final int ironPerTurn;

  /// Built on a tile with iron: such a mine pays mostly iron ([ironTileIron], little stone [ironTileStone]; on stone
  /// it is the other way round, see [baseProductionValues]). The yield depends on where the
  /// mine was built, not on its type and level alone, so a save keeps this flag (see [toJson]).
  final bool ironMine;

  /// What a level 1 mine on a tile with iron brings each round.
  static const int ironTileIron = 8;
  static const int ironTileStone = 3;

  Mine({
    required super.id,
    required super.position,
    super.level,
    required this.stonePerTurn,
    required this.ironPerTurn,
    this.ironMine = false,
    super.maxHealth,
    super.currentHealth,
    required super.ownerID,
  }) : super(
          type: BuildingType.mine,
        );

  factory Mine.create(Position position, {Map<ResourceType, int>? productionValues, bool isIronMine = false, required String ownerID}) {
    final defaultStone = baseProductionValues[BuildingType.mine]?[ResourceType.stone] ?? 8;
    final defaultIron = baseProductionValues[BuildingType.mine]?[ResourceType.iron] ?? 3;
    final stone = productionValues != null && productionValues.containsKey(ResourceType.stone)
        ? productionValues[ResourceType.stone]!
        : (isIronMine ? ironTileStone : defaultStone);
    final iron = productionValues != null && productionValues.containsKey(ResourceType.iron)
        ? productionValues[ResourceType.iron]!
        : (isIronMine ? ironTileIron : defaultIron);
    return Mine(
      id: GameRng.nextId(),
      position: position,
      stonePerTurn: stone,
      ironPerTurn: iron,
      ironMine: isIronMine,
      ownerID: ownerID,
    );
  }

  @override
  Mine copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
    int? stonePerTurn,
    int? ironPerTurn,
  }) {
    return Mine(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
      stonePerTurn: stonePerTurn ?? this.stonePerTurn,
      ironPerTurn: ironPerTurn ?? this.ironPerTurn,
      ironMine: ironMine,
    );
  }

  @override
  Mine upgrade() {
    return copyWith(
      level: level + 1,
      stonePerTurn: EconomyRules.nextStoredYield(stonePerTurn, level + 1),
      ironPerTurn: EconomyRules.nextStoredYield(ironPerTurn, level + 1),
    );
  }

  @override
  Mine applyUpgradeValues() {
    // Called on the building that already has the new level.
    return copyWith(
      stonePerTurn: EconomyRules.nextStoredYield(stonePerTurn, level),
      ironPerTurn: EconomyRules.nextStoredYield(ironPerTurn, level),
    );
  }

  @override
  Map<ResourceType, int> getProduction() {
    // What the mine pays out (before research and bonus buildings).
    return {
      ResourceType.stone: stonePerTurn,
      ResourceType.iron: ironPerTurn,
    };
  }

  /// The saved form: the building's own fields, and `ironMine` for a mine on iron (only then, so the JSON of every
  /// other mine is as it was). The yield is not saved (it follows from the type, the level and this flag).
  @override
  Map<String, dynamic> toJson() => {...super.toJson(), if (ironMine) 'ironMine': true};

  @override
  List<Object?> get props => super.props..addAll([stonePerTurn, ironPerTurn, ironMine]);
}