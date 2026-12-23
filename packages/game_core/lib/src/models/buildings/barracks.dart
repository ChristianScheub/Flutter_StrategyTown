import '../game_rng.dart';
import 'building.dart';
import 'building_abilities.dart';
import '../map/position.dart';
import '../resource/resource.dart';
import '../units/unit.dart';
import '../units/unit_factory.dart';

class Barracks extends Building implements UnitTrainer, DefensiveStructure {
  // Lookup table for unit base costs
  static const Map<UnitType, Map<ResourceType, int>> unitTypeCosts = {
    UnitType.archer: {
      ResourceType.food: 120,
      ResourceType.iron: 20,
    },
    UnitType.soldierTroop: {
      ResourceType.food: 100,
      ResourceType.iron: 30,
    },
    UnitType.knight: {
      ResourceType.food: 150,
      ResourceType.iron: 50,
    },
    UnitType.rider: {
      ResourceType.food: 90,
      ResourceType.iron: 15,
    },
    UnitType.ram: {
      ResourceType.food: 80,
      ResourceType.wood: 100,
      ResourceType.iron: 40,
    },
    UnitType.musketeer: {
      ResourceType.food: 130,
      ResourceType.iron: 40,
    },
    UnitType.dragoon: {
      ResourceType.food: 140,
      ResourceType.iron: 50,
    },
    UnitType.motorizedInfantry: {ResourceType.food: 168, ResourceType.iron: 60},
    UnitType.armouredCar: {ResourceType.food: 140, ResourceType.iron: 50},
    UnitType.howitzer: {ResourceType.food: 180, ResourceType.wood: 180, ResourceType.iron: 135},
    UnitType.gasArtillery: {ResourceType.food: 120, ResourceType.wood: 120, ResourceType.iron: 90},
    UnitType.cannon: {
      ResourceType.food: 120,
      ResourceType.wood: 120,
      ResourceType.iron: 90,
    },
    UnitType.tank: {
      ResourceType.food: 200,
      ResourceType.iron: 160,
    },
    // The arsenal concept (stage 1): about a mercenary, a musketeer x1.2, a cannon, a tank x0.8 and a flak cruiser.
    UnitType.pikeman: {
      ResourceType.food: 100,
      ResourceType.iron: 40,
    },
    UnitType.machineGunTeam: {
      ResourceType.food: 150,
      ResourceType.iron: 55,
    },
    UnitType.antiTankGun: {
      ResourceType.food: 110,
      ResourceType.wood: 100,
      ResourceType.iron: 110,
    },
    UnitType.specialForces: {ResourceType.food: 210, ResourceType.iron: 75},
    UnitType.mobileRadar: {ResourceType.food: 80, ResourceType.wood: 40, ResourceType.iron: 40},
    UnitType.legionary: {ResourceType.food: 75, ResourceType.iron: 95},
    UnitType.warElephant: {ResourceType.food: 225, ResourceType.iron: 75},
    UnitType.catapult: {ResourceType.food: 96, ResourceType.wood: 96, ResourceType.iron: 72},
    UnitType.partisan: {ResourceType.food: 80, ResourceType.iron: 24},
    UnitType.tankDestroyer: {
      ResourceType.food: 170,
      ResourceType.iron: 140,
    },
    UnitType.mobileFlak: {
      ResourceType.food: 140,
      ResourceType.wood: 120,
      ResourceType.iron: 140,
    },
    // The arsenal concept (stage 12, 6.3): about two tanks, a cannon x1.2, a tank x0.7 (the light tank; the mechanised infantry costs about a tank x0.75, D-60),
    // a howitzer x1.3 (a cannon x1.5 is the class of the howitzer) and a mercenary x1.4.
    UnitType.mainBattleTank: {
      ResourceType.food: 480,
      ResourceType.iron: 384,
    },
    UnitType.samLauncher: {
      ResourceType.food: 210,
      ResourceType.wood: 180,
      ResourceType.iron: 210,
    },
    UnitType.heavyTank: {
      ResourceType.food: 400,
      ResourceType.iron: 320,
    },
    UnitType.rocketLauncher: {
      ResourceType.food: 145,
      ResourceType.wood: 145,
      ResourceType.iron: 105,
    },
    UnitType.lightTank: {
      ResourceType.food: 140,
      ResourceType.iron: 110,
    },
    UnitType.mechanizedInfantry: {
      ResourceType.food: 150,
      ResourceType.iron: 120,
    },
    UnitType.selfPropelledGun: {
      ResourceType.food: 200,
      ResourceType.wood: 160,
      ResourceType.iron: 280,
    },
    UnitType.marines: {
      ResourceType.food: 130,
      ResourceType.iron: 70,
    },
  };
  
  Barracks({
    required String id,
    required Position position,
    int level = 1,
    int? maxHealth,
    int? currentHealth,
    required String ownerID,
  })
       : super(
         id: id,
         type: BuildingType.barracks,
         position: position,
         level: level,
         maxHealth: maxHealth,
         currentHealth: currentHealth,
         ownerID: ownerID,
       );

  factory Barracks.create(Position position, {required String ownerID}) {
    return Barracks(
      id: GameRng.nextId(),
      position: position,
      ownerID: ownerID,
    );
  }

  @override
  Barracks applyUpgradeValues() {
    // Beispiel: keine spezifischen Werte, aber hier könnte man z.B. Kapazität erhöhen
    return this;
  }

  @override
  Barracks copyWith({
    String? id,
    BuildingType? type,
    Position? position,
    int? level,
    int? maxHealth,
    int? currentHealth,
    String? ownerID,
  }) {
    return Barracks(
      id: id ?? this.id,
      position: position ?? this.position,
      level: level ?? this.level,
      maxHealth: maxHealth ?? this.maxHealth,
      currentHealth: currentHealth ?? this.currentHealth,
      ownerID: ownerID ?? this.ownerID,
    );
  }

  Map<ResourceType, int> getUnitCosts(UnitType unitType) {
    if (!canTrainUnit(unitType)) return {};
    
    // Get the training costs with level discount applied
    return getTrainingCost(unitType);
  }
  
  // Für Abwärtskompatibilität
  int getUnitCost(UnitType unitType) {
    if (!canTrainUnit(unitType)) return 0;
    
    // Get the training costs with level discount applied
    final costs = getTrainingCost(unitType);
    
    // Return the food cost if it exists, otherwise 0
    return costs[ResourceType.food] ?? 0;
  }

  // UnitTrainer implementation
  @override
  bool canTrainUnit(UnitType unitType) {
    return trainableUnits.contains(unitType);
  }

  @override
  Map<ResourceType, int> getTrainingCost(UnitType unitType) {
    if (!canTrainUnit(unitType)) return {};
    
    // Hole die Basiskosten für den Einheitentyp
    final baseCosts = unitTypeCosts[unitType] ?? {
      ResourceType.food: UnitFactory.getUnitFoodCost(unitType),
      ResourceType.iron: unitType == UnitType.knight ? 50 : (unitType == UnitType.soldierTroop ? 30 : 20),
    };
    
    // Level discount: rising evenly to [maxTrainingDiscount] at the highest
    // level (never more, so units never get free).
    final discount = 1.0 - trainingDiscount;
    return baseCosts.map((type, cost) =>
      MapEntry(type, (cost * discount).round())
    );
  }

  /// The share the highest level takes off the training costs.
  static const double maxTrainingDiscount = 0.5;

  /// The share this barracks' level takes off the training costs: 0 at level
  /// 1, [maxTrainingDiscount] at the highest level (about 5.6% per level).
  double get trainingDiscount {
    final max = maxLevel ?? 10;
    if (max <= 1) return 0;
    return maxTrainingDiscount * (effectiveLevel - 1) / (max - 1);
  }

  /// One of two constant lists (to be read only): it is asked for every order to train.
  @override
  List<UnitType> get trainableUnits => level >= 3 ? _trainableWithKnight : _trainable;

  static const List<UnitType> _trainable = [
    UnitType.archer,
    UnitType.soldierTroop,
    UnitType.rider, // needs horseback riding
    UnitType.ram, // needs siege engineering
    UnitType.musketeer, // needs gunpowder
    UnitType.dragoon, // needs cavalry tactics
    UnitType.motorizedInfantry,
    UnitType.armouredCar,
    UnitType.howitzer,
    UnitType.gasArtillery,
    UnitType.cannon, // needs artillery
    UnitType.tank, // needs the combustion engine
    UnitType.pikeman, // needs pike formations
    UnitType.machineGunTeam, // needs machine guns
    UnitType.antiTankGun, // needs anti-tank weapons
    UnitType.specialForces,
    UnitType.mobileRadar,
    UnitType.legionary,
    UnitType.warElephant,
    UnitType.catapult,
    UnitType.partisan,
    UnitType.tankDestroyer, // needs anti-tank weapons
    UnitType.mobileFlak, // needs anti-air
    UnitType.heavyTank, // needs heavy armour
    UnitType.mainBattleTank,
    UnitType.samLauncher,
    UnitType.rocketLauncher, // needs rocket artillery
    UnitType.lightTank, // needs armoured warfare
    UnitType.mechanizedInfantry, // needs armoured warfare
    UnitType.selfPropelledGun, // needs armoured warfare
    UnitType.marines, // needs amphibious warfare
  ];

  // The knight is unlocked at level 3.
  static const List<UnitType> _trainableWithKnight = [..._trainable, UnitType.knight];

  // DefensiveStructure implementation
  @override
  int get defenseBonus => 2 * level; // +2 defense per level

  @override
  int get garrisonCapacity => 3 + level; // 3 base + 1 per level

  @override
  int get attackRange => 0; // Barracks can't attack

  @override
  int get attackValue => 0; // Barracks can't attack

  @override
  List<Object?> get props => [...super.props];
}
