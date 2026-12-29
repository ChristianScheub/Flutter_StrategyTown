import 'package:equatable/equatable.dart';

import '../buildings/building.dart';
import '../resource/resource.dart';
import 'position.dart';

enum TileType {
  grass,
  water,
  mountain,
  forest,
}

class Tile extends Equatable {
  final Position position;
  final TileType type;
  final ResourceType? resourceType;
  final int resourceAmount;
  final bool hasBuilding;
  final bool isSelected;

  const Tile({
    required this.position,
    required this.type,
    this.resourceType,
    this.resourceAmount = 0,
    this.hasBuilding = false,
    this.isSelected = false,
  }) : isWalkable =
            type != TileType.water && (type != TileType.mountain || resourceType == ResourceType.iron);

  Tile copyWith({
    Position? position,
    TileType? type,
    ResourceType? resourceType,
    int? resourceAmount,
    bool? hasBuilding,
    bool? isSelected,
  }) {
    return Tile(
      position: position ?? this.position,
      type: type ?? this.type,
      resourceType: resourceType ?? this.resourceType,
      resourceAmount: resourceAmount ?? this.resourceAmount,
      hasBuilding: hasBuilding ?? this.hasBuilding,
      isSelected: isSelected ?? this.isSelected,
    );
  }

  /// Whether units can walk on it (not water; a mountain only with iron).
  /// Set once: tiles never change, and the path search asks it all the time.
  final bool isWalkable;
  
  bool get canBuildOn =>
      type == TileType.grass &&
      !hasBuilding &&
      resourceType == null;

  /// Whether a wall or a tower may stand here: on any land a unit can walk on
  /// that holds no building, whatever grows or lies in it (forest, wheat,
  /// stone, iron). Only water and bare mountain are out. So a wall can run
  /// through a wood: the resource stays under it.
  bool get canBuildDefenceOn => isWalkable && !hasBuilding;

  /// Whether a building of [type] may be placed on this tile as far as the
  /// tile itself goes (the rules of the zone are [BuildRules.zoneError]).
  bool canBuildOnFor(BuildingType type) => isDefence(type) ? canBuildDefenceOn : canBuildOn;

  /// The buildings that may stand on resource tiles: walls and towers.
  static bool isDefence(BuildingType type) =>
      type == BuildingType.wall || type == BuildingType.defensiveTower;

  // Special checks for specific building types
  bool canBuildFarm() => 
      isFarmland && 
      !hasBuilding;

  /// The land a farm may be built on: a wheat field. A harvested field stays
  /// one (it keeps the resource with an amount of 0).
  bool get isFarmland => type == TileType.grass && resourceType == ResourceType.food;

  /// Whether the start of a scenario may put a farm here: farmland, or plain
  /// grass that it ploughs first (see [ploughed]).
  bool get canPlough => type == TileType.grass && !hasBuilding && (resourceType == null || isFarmland);

  /// This tile under a farm that a scenario places at the start: plain grass
  /// becomes a harvested field (no wheat in it). Only the starts do this; in
  /// the game a farm is built on a field that is there.
  Tile get ploughed => type == TileType.grass && resourceType == null ? copyWith(resourceType: ResourceType.food) : this;
      
  bool canBuildLumberCamp() => 
      type == TileType.forest && 
      !hasBuilding;
      
  bool canBuildMine() => 
      (resourceType == ResourceType.stone || resourceType == ResourceType.iron) && 
      !hasBuilding;

  // Hinweis: Alle UI- und Theme-bezogenen Methoden/Properties müssen ins Frontend verschoben werden!
  /* Color get color {
    switch (type) {
      case TileType.grass:
        return AppTheme.grassColor;
      case TileType.water:
        return AppTheme.waterColor;
      case TileType.mountain:
        return AppTheme.mountainColor;
      case TileType.forest:
        return const Color(0xFF2E7D32);
    }
  }

  String get icon {
    if (resourceType != null) {
      return Resource.resourceIcons[resourceType] ?? '';
    }
    
    switch (type) {
      case TileType.grass:
        return '';
      case TileType.water:
        return '💧';
      case TileType.mountain:
        return '⛰️';
      case TileType.forest:
        return '🌲';
    }
  } */

  // Serialization methods
  Map<String, dynamic> toJson() {
    return {
      'position': position.toJson(),
      'type': type.name,
      'resourceType': resourceType?.name,
      'resourceAmount': resourceAmount,
      'hasBuilding': hasBuilding,
      'isSelected': isSelected,
    };
  }
  
  factory Tile.fromJson(Map<String, dynamic> json) {
    // Parse resource type if provided
    ResourceType? resourceType;
    if (json['resourceType'] != null) {
      final resourceTypeString = json['resourceType'] as String;
      for (final type in ResourceType.values) {
        if (type.name == resourceTypeString) {
          resourceType = type;
          break;
        }
      }
    }
    
    return Tile(
      position: Position.fromJson(json['position']),
      type: TileType.values.firstWhere(
        (type) => type.name == json['type'],
      ),
      resourceType: resourceType,
      resourceAmount: json['resourceAmount'],
      hasBuilding: json['hasBuilding'],
      isSelected: json['isSelected'],
    );
  }

  @override
  List<Object?> get props => [
    position, 
    type, 
    resourceType, 
    resourceAmount, 
    hasBuilding,
    isSelected,
  ];
}