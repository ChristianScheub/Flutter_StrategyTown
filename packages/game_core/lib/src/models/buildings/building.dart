import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../../rules/city_growth.dart';
import '../../rules/economy_rules.dart';
import '../../rules/territory_source.dart';
import '../../rules/tower_balance.dart';
import '../map/position.dart';
import '../resource/resource.dart';
import 'airfield.dart';
import 'barracks.dart';
import 'building_spec.dart';
import 'city_building.dart';
import 'city_center.dart';
import 'dam.dart';
import 'defensive_tower.dart';
import 'farm.dart';
import 'flak_tower.dart';
import 'fortress.dart';
import 'harbour.dart';
import 'library.dart';
import 'lumber_camp.dart';
import 'market.dart';
import 'masons_lodge.dart';
import 'mill.dart';
import 'mine.dart';
import 'missile_silo.dart';
import 'sawmill.dart';
import 'university.dart';
import 'wall.dart';
import 'warehouse.dart';

enum BuildingType {
  cityCenter,
  farm,
  mine,
  lumberCamp,
  warehouse,
  barracks,
  defensiveTower,
  library,
  university,
  sawmill,
  mill,
  masonsLodge,
  market,
  fortress,
  harbour,
  dam,
  wall,
  airfield,
  flakTower,

  /// City life (phase 3): housing gives people; the landmarks are each built
  /// once per player on a city tile of a big city.
  housing,
  greatLibrary,
  arena,
  granary,
  lighthouse,

  /// The data centre (arsenal concept, stage 4): its owner may hack the research of other players (`Hack`). A building of the city,
  /// unlocked by `computers`; it has no behaviour of its own (the rules read that it stands).
  dataCentre,
  laserDefence,
  missileSilo,
  missileDefence,
  manhattanProject,
  spaceCentre,
}

/// Basis Baukosten für alle Gebäude
const Map<BuildingType, Map<ResourceType, int>> baseBuildingCosts = {
  BuildingType.cityCenter: {
    ResourceType.wood: 100,
    ResourceType.stone: 100,
    ResourceType.food: 50,
  },
  BuildingType.farm: {
    ResourceType.wood: 30,
    ResourceType.stone: 10,
  },
  BuildingType.mine: {
    ResourceType.wood: 40,
  },
  BuildingType.lumberCamp: {
    ResourceType.stone: 30,
  },
  BuildingType.warehouse: {
    ResourceType.wood: 50,
    ResourceType.stone: 50,
    ResourceType.iron: 20,
  },
  BuildingType.barracks: {
    ResourceType.wood: 80,
    ResourceType.stone: 60,
    ResourceType.iron: 40,
  },
  BuildingType.defensiveTower: {
    ResourceType.stone: 60,
    ResourceType.wood: 30,
    ResourceType.iron: 20,
  },
  BuildingType.wall: {
    ResourceType.stone: 40,
    ResourceType.wood: 10,
  },
  BuildingType.library: {
    ResourceType.wood: 100,
    ResourceType.stone: 80,
    ResourceType.iron: 20,
  },
  BuildingType.university: {
    ResourceType.wood: 120,
    ResourceType.stone: 100,
    ResourceType.iron: 60,
  },
  BuildingType.sawmill: {
    ResourceType.wood: 80,
    ResourceType.stone: 30,
  },
  BuildingType.mill: {
    ResourceType.wood: 60,
    ResourceType.stone: 20,
  },
  BuildingType.masonsLodge: {
    ResourceType.wood: 40,
    ResourceType.stone: 60,
    ResourceType.iron: 10,
  },
  BuildingType.market: {
    ResourceType.wood: 120,
    ResourceType.stone: 60,
  },
  BuildingType.missileSilo: _fortressCost,
  BuildingType.missileDefence: _fortressCost,
  BuildingType.manhattanProject: {ResourceType.wood: 1500, ResourceType.stone: 1500, ResourceType.iron: 500},
  BuildingType.fortress: _fortressCost,

  BuildingType.harbour: {
    ResourceType.wood: 150,
    ResourceType.stone: 80,
    ResourceType.iron: 20,
  },
  BuildingType.dam: {
    ResourceType.wood: 80,
    ResourceType.stone: 150,
  },
  BuildingType.airfield: {
    ResourceType.wood: 160,
    ResourceType.stone: 120,
    ResourceType.iron: 80,
  },
  BuildingType.flakTower: {
    ResourceType.stone: 80,
    ResourceType.wood: 40,
    ResourceType.iron: 60,
  },
  BuildingType.housing: {
    ResourceType.wood: 60,
    ResourceType.stone: 40,
  },
  BuildingType.greatLibrary: _landmarkCost,
  BuildingType.arena: _landmarkCost,
  BuildingType.granary: _landmarkCost,
  BuildingType.lighthouse: _landmarkCost,
  BuildingType.spaceCentre: _landmarkCost,
  // A building of the Digital Age (proposal): about two and a half universities, and nothing next to a hack, which costs a twentieth of
  // an era VI technology (`CyberRules.priceOf`).
  BuildingType.laserDefence: {
    ResourceType.wood: 150,
    ResourceType.stone: 250,
    ResourceType.iron: 80,
  },
  BuildingType.dataCentre: {
    ResourceType.wood: 300,
    ResourceType.stone: 250,
    ResourceType.iron: 150,
  },
};

const _fortressCost = {
  ResourceType.wood: 150,
  ResourceType.stone: 250,
  ResourceType.iron: 80,
};

/// What every landmark costs.
const Map<ResourceType, int> _landmarkCost = {
  ResourceType.wood: 300,
  ResourceType.stone: 300,
  ResourceType.iron: 100,
};

/// The landmarks: each player may have one of each kind.
const Set<BuildingType> landmarkTypes = {
  BuildingType.greatLibrary,
  BuildingType.arena,
  BuildingType.granary,
  BuildingType.lighthouse,
  BuildingType.manhattanProject,
  BuildingType.spaceCentre,
};

/// Buildings that can only be built once the technology is researched.
const Map<BuildingType, String> buildingRequiresTech = {
  BuildingType.sawmill: 'sawmilling',
  BuildingType.mill: 'milling',
  BuildingType.masonsLodge: 'quarrying',
  BuildingType.market: 'trade',
  BuildingType.fortress: 'fortification',
  BuildingType.harbour: 'seafaring',
  BuildingType.dam: 'hydraulics',
  BuildingType.airfield: 'flight',
  BuildingType.flakTower: 'anti_air',
  BuildingType.dataCentre: 'computers',
  BuildingType.spaceCentre: 'space_programme',
  BuildingType.laserDefence: 'laser_defence',
  BuildingType.missileSilo: 'liquid_rockets',
  BuildingType.missileDefence: 'missile_defence',
  BuildingType.manhattanProject: 'nuclear_weapons',
};

/// The highest level of the building types whose level is capped (the
/// others have none). A building of an older save above its cap keeps its
/// level, but its level bonus counts only up to the cap.
const Map<BuildingType, int> maxBuildingLevels = {
  // The radius of a city has reached its limit by then (see [CityGrowth]).
  BuildingType.cityCenter: CityGrowth.maxLevel,
  // Each adds 15% to farms, camps or mines, levels 2 and 3 another 5% each.
  BuildingType.mill: 3,
  BuildingType.sawmill: 3,
  BuildingType.masonsLodge: 3,
  BuildingType.barracks: 10,
  BuildingType.harbour: 10,
  BuildingType.airfield: 10,
  // Their level has no effect: they cannot be upgraded.
  BuildingType.library: 1,
  BuildingType.university: 1,
  BuildingType.market: 1,
  BuildingType.dam: 1,
  BuildingType.warehouse: 1,
  // Housing gives 3 people per level.
  BuildingType.housing: 3,
  BuildingType.greatLibrary: 1,
  BuildingType.arena: 1,
  BuildingType.granary: 1,
  BuildingType.lighthouse: 1,
  BuildingType.spaceCentre: 1,
  // It has no level effect: one data centre is enough, and it cannot be upgraded.
  BuildingType.dataCentre: 1,
  BuildingType.laserDefence: 1,
  BuildingType.missileSilo: 1,
  BuildingType.missileDefence: 1,
  BuildingType.manhattanProject: 1,
};

/// Basis-Upgrade-Faktoren für alle Gebäude
const Map<BuildingType, double> baseUpgradeFactors = {
  BuildingType.cityCenter: 1.5,
  BuildingType.farm: 1.3,
  BuildingType.mine: 1.3,
  BuildingType.lumberCamp: 1.3,
  BuildingType.warehouse: 1.4,
  BuildingType.barracks: 1.4,
  BuildingType.defensiveTower: 1.4,
  BuildingType.wall: 1.3,
  BuildingType.library: 1.4,
  BuildingType.university: 1.4,
  BuildingType.sawmill: 1.4,
  BuildingType.mill: 1.4,
  BuildingType.masonsLodge: 1.4,
  BuildingType.market: 1.4,
  BuildingType.fortress: 1.5,
  BuildingType.harbour: 1.4,
  BuildingType.dam: 1.3,
  BuildingType.airfield: 1.4,
  BuildingType.flakTower: 1.4,
  BuildingType.housing: 1.4,
};

/// Zentrale Produktionswerte für Gebäude
const Map<BuildingType, Map<ResourceType, int>> baseProductionValues = {
  BuildingType.farm: {ResourceType.food: 10},
  BuildingType.lumberCamp: {ResourceType.wood: 12},
  BuildingType.mine: {ResourceType.stone: 8, ResourceType.iron: 3},
  // Weitere Gebäude nach Bedarf
};

/// Abstract base class for all buildings
abstract class Building extends Equatable {
  final String id;
  final BuildingType type;
  final Position position;
  final int level;
  final int maxHealth;
  final int currentHealth;
  final String ownerID; // Owner of the building (player or AI identifier)

  /// Keys of [toJson] the round checksum does not see: they say how the
  /// building was made (a mine on iron) or what it is called, which follows
  /// from the game so far and changes no rule, and leaving them out keeps
  /// the checksum of every game, and of every recording made before the
  /// key existed, as it was.
  static const saveOnlyKeys = ['ironMine', 'cityName'];

  /// What the round checksum hashes for this building: its JSON text without
  /// [saveOnlyKeys], as bytes; the [String] itself when it has a character
  /// that does not fit a byte. Made when first asked for (a building never
  /// changes). A field, because an [Expando] is a slow look-up in a browser.
  late final Object checksumText = _bytesOf(jsonEncode(toJson()..removeWhere((k, _) => saveOnlyKeys.contains(k))));

  static Object _bytesOf(String text) {
    final bytes = Uint8List(text.length);
    for (var i = 0; i < text.length; i++) {
      final c = text.codeUnitAt(i);
      if (c > 0xff) return text;
      bytes[i] = c;
    }
    return bytes;
  }

  Building({
    required this.id,
    required this.type,
    required this.position,
    this.level = 1,
    int? maxHealth,
    int? currentHealth,
    required this.ownerID,
  }) : 
    maxHealth = maxHealth ?? _getBaseHealth(type),
    currentHealth = currentHealth ?? maxHealth ?? _getBaseHealth(type);

  /// Base health values for different building types
  static int _getBaseHealth(BuildingType type) {
    switch (type) {
      case BuildingType.cityCenter:
        return 200;
      case BuildingType.defensiveTower:
      case BuildingType.flakTower:
      case BuildingType.wall:
        return 150;
      case BuildingType.barracks:
        return 120;
      default:
        return 100;
    }
  }

  /// Abstract copyWith method that must be implemented by subclasses
  Building copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  });

  /// Gibt die Produktionswerte des Gebäudes zurück (Standard: keine Produktion)
  Map<ResourceType, int> getProduction() {
    return baseProductionValues[type] ?? {};
  }

  /// Template-Methode für Upgrade: ruft spezifische Upgrades der Subklasse ab
  /// The highest level of this building's type, or null if it has none.
  int? get maxLevel => _maxLevels[type.index];

  /// [maxBuildingLevels] by the index of the type (asked for every building
  /// whose bonus is counted, so no hash look-up).
  static final List<int?> _maxLevels = [for (final t in BuildingType.values) maxBuildingLevels[t]];

  /// Whether this building cannot be upgraded any further: its type's
  /// highest level, or an upgrade dearer than a store can ever hold.
  bool get atMaxLevel {
    final max = maxLevel;
    if (max != null && level >= max) return true;
    return getUpgradeCost().values.any((c) => c > Resource.maxAmount);
  }

  /// [level], but at most [maxLevel]: the level its bonuses count with.
  int get effectiveLevel {
    final max = maxLevel;
    return max != null && level > max ? max : level;
  }

  Building upgrade() {
    // More maximum health; the gained points are added to the current health
    // too, so an undamaged building stays undamaged.
    final growth = type == BuildingType.fortress || type == BuildingType.flakTower ? TowerBalance.healthGrowth : 1.2;
    final newMax = min((maxHealth * growth).round(), Resource.maxAmount);
    final upgraded = copyWith(
      level: level + 1,
      maxHealth: newMax,
      currentHealth: (currentHealth + (newMax - maxHealth)).clamp(0, newMax),
    );
    return upgraded.applyUpgradeValues();
  }

  /// Kann von Subklassen überschrieben werden, um spezifische Werte zu upgraden
  Building applyUpgradeValues() {
    // Default: keine weiteren Upgrades
    return this;
  }

  /// What a producing building yields more per round after its next upgrade
  /// (yield after minus yield before), for each resource it produces.
  Map<ResourceType, int> yieldGainOfNextUpgrade() => _yieldGain;

  /// [yieldGainOfNextUpgrade], worked out once: it depends on the building
  /// alone, which never changes (read only).
  late final Map<ResourceType, int> _yieldGain = _gainOfNextUpgrade();

  Map<ResourceType, int> _gainOfNextUpgrade() {
    final before = getProduction();
    if (before.isEmpty) return const {};
    final after = upgrade().getProduction();
    return {
      for (final e in after.entries)
        if (e.value - (before[e.key] ?? 0) > 0) e.key: e.value - (before[e.key] ?? 0),
    };
  }

  /// By how much each upgrade of a tower or a wall costs more than the one before.
  static const Map<BuildingType, double> growthPerUpgrade = {
    BuildingType.defensiveTower: TowerBalance.costGrowth,
    BuildingType.wall: 1.15,
  };

  /// What this building is as a source of claims ([TerritorySource.of]), worked out once: it depends on the building alone,
  /// which never changes, and every new territory asks all buildings.
  late final TerritorySource territorySource = TerritorySource.fresh(this);

  /// Calculate upgrade costs based on base costs and level. Farms, lumber
  /// camps and mines pay for the upgrades from level 7 on in what they
  /// produce, by the curve of [EconomyRules] (level 7: twice the yield it
  /// adds, above that 1.32 times the cost of the level before).
  Map<ResourceType, int> getUpgradeCost() => _upgradeCosts;

  /// The upgrade cost, worked out once (read-only): it depends on the
  /// building alone, which never changes, and the AI asks again and again.
  late final Map<ResourceType, int> _upgradeCosts = Map.unmodifiable(_upgradeCost());

  Map<ResourceType, int> _upgradeCost() {
    final paid = EconomyRules.paidUpgradeCost(type, level);
    if (paid != null) return paid;
    final baseCosts = baseBuildingCosts[type] ?? {};
    final upgradeFactor = baseUpgradeFactors[type] ?? 1.3;
    if (type == BuildingType.cityCenter) {
      final grown = CityGrowth.upgradeCost(level, baseCosts);
      if (grown != null) return grown;
    }

    // Towers and walls: every upgrade costs a fixed share more than the one
    // before (towers 36 %, see [TowerBalance], walls 15 %), starting from the cost of the first
    // upgrade (a tower's is [TowerBalance.costShare] of base x upgrade factor), all
    // resources in the same proportion.
    final growth = growthPerUpgrade[type];
    if (growth != null) {
      final share = type == BuildingType.defensiveTower ? TowerBalance.costShare : 1.0;
      final factor = pow(growth, level - 1);
      return baseCosts.map((r, cost) {
        final v = cost * upgradeFactor * share * factor;
        return MapEntry(r, v >= Resource.maxAmount * 2 ? Resource.maxAmount * 2 : v.round());
      });
    }

    return baseCosts.map((type, cost) {
      final levelFactor = upgradeFactor * (1 + (level - 1) * 0.2); // Additional 20% per level
      return MapEntry(type, (cost * levelFactor).round());
    });
  }

  /// Check if building can be repaired
  bool get needsRepair => currentHealth < maxHealth;

  /// Calculate repair costs
  Map<ResourceType, int> getRepairCost() {
    final baseCosts = baseBuildingCosts[type] ?? {};
    final damageFraction = (maxHealth - currentHealth) / maxHealth;
    
    return baseCosts.map((type, cost) =>
      MapEntry(type, (cost * damageFraction * 0.5).round()) // 50% of proportional base cost
    );
  }

  /// Get building range (for military buildings)
  int get range {
    switch (type) {
      case BuildingType.defensiveTower:
        return 5;
      case BuildingType.cityCenter:
      case BuildingType.barracks:
        return 2;
      default:
        return 1;
    }
  }

  String get name => type.name;

  String get displayName {
    final rawName = name;
    final result = rawName.replaceAllMapped(
      RegExp(r'([A-Z])'),
      (match) => ' ${match.group(1)}',
    );
    return '${result[0].toUpperCase()}${result.substring(1)}';
  }

  String get emoji => BuildingSpecs.of(type).emoji;

  /// Factory method to create a building of a specific type
  static Building create(BuildingType type, Position position, {Map<ResourceType, int>? productionValues, required String ownerID}) {
    switch (type) {
      case BuildingType.cityCenter:
        return CityCenter.create(position, ownerID: ownerID);
      case BuildingType.farm:
        return Farm.create(position, productionValues: productionValues, ownerID: ownerID);
      case BuildingType.mine:
        return Mine.create(position, ownerID: ownerID);
      case BuildingType.lumberCamp:
        return LumberCamp.create(position, ownerID: ownerID);
      case BuildingType.warehouse:
        return Warehouse.create(position, ownerID: ownerID);
      case BuildingType.barracks:
        return Barracks.create(position, ownerID: ownerID);
      case BuildingType.defensiveTower:
        return DefensiveTower.create(position, ownerID: ownerID);
      case BuildingType.wall:
        return Wall.create(position, ownerID: ownerID);
      case BuildingType.library:
        return Library.create(position, ownerID: ownerID);
      case BuildingType.university:
        return University.create(position, ownerID: ownerID);
      case BuildingType.sawmill:
        return Sawmill.create(position, ownerID: ownerID);
      case BuildingType.mill:
        return Mill.create(position, ownerID: ownerID);
      case BuildingType.masonsLodge:
        return MasonsLodge.create(position, ownerID: ownerID);
      case BuildingType.market:
        return Market.create(position, ownerID: ownerID);
      case BuildingType.fortress:
        return Fortress.create(position, ownerID: ownerID);
      case BuildingType.harbour:
        return Harbour.create(position, ownerID: ownerID);
      case BuildingType.dam:
        return Dam.create(position, ownerID: ownerID);
      case BuildingType.airfield:
        return Airfield.create(position, ownerID: ownerID);
      case BuildingType.flakTower:
        return FlakTower.create(position, ownerID: ownerID);
      case BuildingType.missileSilo:
        return MissileSilo.create(position, ownerID: ownerID);
      case BuildingType.housing:
      case BuildingType.greatLibrary:
      case BuildingType.arena:
      case BuildingType.granary:
      case BuildingType.lighthouse:
      case BuildingType.manhattanProject:
      case BuildingType.missileDefence:
      case BuildingType.dataCentre:
      case BuildingType.spaceCentre:
      case BuildingType.laserDefence:
        return CityBuilding.create(type, position, ownerID: ownerID);
    }
  }

  /// Checks if a position is within the minimum safe distance from enemy cities
  bool isWithinSafeDistance(Position targetPos, List<Building> enemyBuildings) {
    const int minSafeDistance = 5;
    
    for (final building in enemyBuildings) {
      if (building.type == BuildingType.cityCenter) {
        if (targetPos.manhattanDistance(building.position) < minSafeDistance) {
          return false;
        }
      }
    }
    return true;
  }

  // Base serialization method for buildings
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'position': position.toJson(),
      'level': level,
      'ownerID': ownerID,
      'maxHealth': maxHealth,
      'currentHealth': currentHealth,
    };
  }
  
  // Each subclass will implement its specific fromJson factory

  @override
  List<Object?> get props => [id, type, position, level, maxHealth, currentHealth, ownerID];
}