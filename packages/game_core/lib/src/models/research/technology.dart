import '../../rules/era_rules.dart';
import '../resource/resource.dart';
import '../units/stealth.dart';
import '../units/unit.dart';
import 'techs_digital_age.dart';

/// What an output bonus applies to.
enum YieldKind { food, wood, minerals }

/// The rows of the research tree.
enum TechBranch { economy, science, land, defence, naval, air }

/// One thing that can be researched.
class Technology {
  final String id;
  final String name;
  final String description;

  /// The research time and the cost as written in the tree. What a research
  /// takes and costs is [turns] and [cost]: these placed in the time band
  /// and multiplied by the cost factor of the era (see `EraRules`).
  final int baseTurns;
  final Map<ResourceType, int> baseCost;

  /// Rounds a university needs for it (before savings and catching up).
  int get turns => EraRules.turnsOf(this);

  /// Resources paid when the research starts.
  Map<ResourceType, int> get cost => EraRules.costOf(this);

  /// Technologies that must be researched first.
  final List<String> requires;

  /// The era of the technology: a number of the table `EraRules.eras` (Antiquity, Middle Ages, Gunpowder Age,
  /// Industrialisation, Modern, Digital Age).
  final int era;
  final TechBranch branch;

  /// False for technologies that are in the tree to be seen but whose effect
  /// is not built yet: they cannot be researched.
  final bool implemented;

  // ---- effects ---------------------------------------------------------------

  /// Extra output of all farms (food), lumber camps (wood) or mines (minerals),
  /// e.g. 0.10 for +10%.
  final Map<YieldKind, double> yieldBonus;

  /// Rounds every research of the player becomes shorter (at least 2 remain).
  final int researchTurnsSaved;

  /// Share of maximum health units recover per round (null: no change).
  final double? healFraction;

  /// Extra attack / defence of one kind of unit, e.g. 0.15 for +15%.
  final Map<UnitType, double> attackBonus;
  final Map<UnitType, double> defenceBonus;

  /// Extra maximum health of one kind of unit (new and existing units).
  final Map<UnitType, double> healthBonus;

  /// Units that can be trained once this is researched.
  final List<UnitType> unlocksUnits;

  /// Tower range added for the player's towers.
  final int towerRange;

  /// Share of the units' food upkeep that is saved (0.10 = 10% less).
  final double upkeepDiscount;

  /// Cheaper upgrades for all buildings, e.g. 0.10 for 10% less.
  final double upgradeDiscount;

  /// Extra output of each bonus building (mill, sawmill, mason's lodge).
  final Map<YieldKind, double> bonusBuildingBoost;

  /// Units trained in barracks cost this much less.
  final double trainDiscount;

  /// Wounded units recover a little everywhere, not only in cities.
  final bool healAnywhere;

  /// New walls get this much more health and cost this much less.
  final double wallHealthBonus;
  final double wallDiscount;

  /// How much of a hack's drag this technology takes off, in per mille of it (500: the drag is halved). The resistances of all the
  /// completed technologies of a player add up, to at most 1000 (`CyberRules.dragOf`).
  final int hackResistance;

  /// Whether a player that has completed this technology may hack (the command `Hack`, `CyberRules.hack`).
  final bool enablesHack;

  /// How many tiles farther every detector of the player finds stealth units of a medium (arsenal concept 6.2.2 rule 2): the bonuses of
  /// the completed technologies add up and apply to the base range of **every** unit and building of the owner that detects that medium.
  final Map<StealthMedium, int> detectionBonus;

  const Technology({
    required this.id,
    required this.name,
    required this.description,
    required int turns,
    Map<ResourceType, int> cost = const {},
    this.requires = const [],
    this.era = 1,
    this.branch = TechBranch.economy,
    this.implemented = true,
    this.yieldBonus = const {},
    this.researchTurnsSaved = 0,
    this.healFraction,
    this.attackBonus = const {},
    this.defenceBonus = const {},
    this.healthBonus = const {},
    this.unlocksUnits = const [],
    this.bonusBuildingBoost = const {},
    this.trainDiscount = 0,
    this.healAnywhere = false,
    this.towerRange = 0,
    this.upgradeDiscount = 0,
    this.upkeepDiscount = 0,
    this.wallHealthBonus = 0,
    this.wallDiscount = 0,
    this.hackResistance = 0,
    this.enablesHack = false,
    this.detectionBonus = const {},
  })  : baseTurns = turns,
        baseCost = cost;
}

/// The research tree.
class TechTree {
  final List<Technology> technologies;
  const TechTree(this.technologies);

  /// The technology that must be researched to leave an era (see
  /// `EraRules.keyTechs`).
  static const Map<int, String> eraKeys = EraRules.keyTechs;

  /// Share of an era that must be researched before the next one opens.
  static const double eraProgress = 0.6;

  /// The highest era any technology of this tree belongs to.
  int get maxEra => _maxEras[this] ??=
      technologies.fold<int>(1, (m, t) => t.era > m ? t.era : m);

  static final Expando<int> _maxEras = Expando();

  /// The whole proposed tree (docs/tech-tree-proposal.md). Technologies with
  /// `implemented: false` can be seen but not researched yet.
  static const TechTree standard = TechTree([
    Technology(
      id: 'tools',
      name: 'Tools',
      description: '+10% output of all farms, lumber camps and mines.',
      turns: 3,
      cost: {ResourceType.wood: 60, ResourceType.stone: 20},
      era: 1,
      branch: TechBranch.economy,
      yieldBonus: {
        YieldKind.food: 0.10,
        YieldKind.wood: 0.10,
        YieldKind.minerals: 0.10
      },
    ),
    Technology(
      id: 'sawmilling',
      name: 'Sawmilling',
      description:
          'Unlocks the sawmill: +15% wood from all lumber camps per sawmill (max 3).',
      turns: 4,
      cost: {ResourceType.wood: 80, ResourceType.stone: 40},
      requires: ['tools'],
      era: 1,
      branch: TechBranch.economy,
    ),
    Technology(
      id: 'milling',
      name: 'Milling',
      description:
          'Unlocks the mill: +15% food from all farms per mill (max 3).',
      turns: 4,
      cost: {ResourceType.wood: 80, ResourceType.stone: 40},
      requires: ['tools'],
      era: 1,
      branch: TechBranch.economy,
    ),
    Technology(
      id: 'quarrying',
      name: 'Quarrying',
      description:
          "Unlocks the mason's lodge: +15% stone and iron from all mines per lodge (max 3).",
      turns: 4,
      cost: {ResourceType.wood: 80, ResourceType.stone: 40},
      requires: ['tools'],
      era: 1,
      branch: TechBranch.economy,
    ),
    Technology(
      id: 'granaries',
      name: 'Granaries',
      description: 'Units eat 10% less food.',
      turns: 4,
      cost: {ResourceType.wood: 80, ResourceType.stone: 40},
      requires: ['tools'],
      era: 1,
      branch: TechBranch.economy,
      upkeepDiscount: 0.10,
    ),
    Technology(
      id: 'writing',
      name: 'Writing',
      description: 'Every research takes one round less (at least 2).',
      turns: 3,
      cost: {ResourceType.wood: 60, ResourceType.stone: 30},
      era: 1,
      branch: TechBranch.science,
      researchTurnsSaved: 1,
    ),
    Technology(
      id: 'mathematics',
      name: 'Mathematics',
      description: 'Buildings cost 10% less to upgrade.',
      turns: 5,
      cost: {ResourceType.wood: 80, ResourceType.stone: 50},
      requires: ['writing'],
      era: 1,
      branch: TechBranch.science,
      upgradeDiscount: 0.10,
    ),
    Technology(
      id: 'medicine',
      name: 'Medicine',
      description:
          'Wounded units recover 30% of their health per round instead of 20%.',
      turns: 4,
      cost: {
        ResourceType.wood: 60,
        ResourceType.stone: 40,
        ResourceType.iron: 20
      },
      requires: ['writing'],
      era: 1,
      branch: TechBranch.science,
      healFraction: 0.3,
    ),
    Technology(
      id: 'bronze_weapons',
      name: 'Bronze weapons',
      description: 'Soldiers +15% attack.',
      turns: 4,
      cost: {
        ResourceType.wood: 60,
        ResourceType.stone: 40,
        ResourceType.iron: 30
      },
      era: 1,
      branch: TechBranch.land,
      attackBonus: {
        UnitType.soldierTroop: 0.15,
        UnitType.pikeman: 0.15,
        UnitType.specialForces: 0.15,
        UnitType.marines: 0.15,
        UnitType.legionary: 0.15,
        UnitType.partisan: 0.15,
        UnitType.motorizedInfantry: 0.15
      },
    ),
    Technology(
      id: 'archery',
      name: 'Archery',
      description: 'Archers +15% attack.',
      turns: 4,
      cost: {
        ResourceType.wood: 60,
        ResourceType.stone: 40,
        ResourceType.iron: 20
      },
      era: 1,
      branch: TechBranch.land,
      attackBonus: {UnitType.archer: 0.15},
    ),
    Technology(
      id: 'horseback_riding',
      name: 'Horseback riding',
      description: 'Unlocks the rider: fast scout cavalry.',
      turns: 5,
      cost: {
        ResourceType.wood: 80,
        ResourceType.stone: 40,
        ResourceType.iron: 30
      },
      era: 1,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.rider],
    ),
    Technology(
      id: 'mercenaries',
      name: 'Mercenaries',
      description:
          'Unlocks the mercenary: trained in a city centre without a barracks, expensive.',
      turns: 5,
      cost: {
        ResourceType.wood: 80,
        ResourceType.stone: 40,
        ResourceType.iron: 60
      },
      requires: ['bronze_weapons'],
      era: 2,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.mercenary],
    ),
    Technology(
      id: 'siege_engineering',
      name: 'Siege engineering',
      description:
          'Unlocks the battering ram: strong against walls and buildings, cannot capture.',
      turns: 6,
      cost: {
        ResourceType.wood: 120,
        ResourceType.stone: 80,
        ResourceType.iron: 40
      },
      requires: ['bronze_weapons', 'mathematics'],
      era: 2,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.ram],
    ),
    Technology(
      id: 'masonry',
      name: 'Masonry',
      description: 'Walls +30% health and 20% cheaper.',
      turns: 4,
      cost: {ResourceType.wood: 60, ResourceType.stone: 80},
      requires: ['quarrying'],
      era: 1,
      branch: TechBranch.defence,
      wallHealthBonus: 0.30,
      wallDiscount: 0.20,
    ),
    Technology(
      id: 'watchtowers',
      name: 'Watchtowers',
      description: 'Tower range +1.',
      turns: 5,
      cost: {
        ResourceType.wood: 60,
        ResourceType.stone: 80,
        ResourceType.iron: 20
      },
      requires: ['masonry'],
      era: 2,
      branch: TechBranch.defence,
      towerRange: 1,
    ),
    Technology(
      id: 'ironworking',
      name: 'Ironworking',
      description: 'Era key. All soldiers +15% defence.',
      turns: 6,
      cost: {
        ResourceType.wood: 80,
        ResourceType.stone: 80,
        ResourceType.iron: 60
      },
      requires: ['bronze_weapons', 'quarrying'],
      era: 2,
      branch: TechBranch.defence,
      defenceBonus: {
        UnitType.soldierTroop: 0.15,
        UnitType.mercenary: 0.15,
        UnitType.knight: 0.15,
        UnitType.rider: 0.15,
        UnitType.pikeman: 0.15,
        UnitType.specialForces: 0.15,
        UnitType.marines: 0.15,
        UnitType.warElephant: 0.15,
        UnitType.legionary: 0.15,
        UnitType.partisan: 0.15,
        UnitType.motorizedInfantry: 0.15
      },
    ),
    Technology(
      id: 'crop_rotation',
      name: 'Crop rotation',
      description: 'Mills give +25% food instead of 15%.',
      turns: 7,
      cost: {ResourceType.wood: 150, ResourceType.stone: 100},
      requires: ['milling'],
      era: 2,
      branch: TechBranch.economy,
      bonusBuildingBoost: {YieldKind.food: 0.10},
    ),
    Technology(
      id: 'deep_mining',
      name: 'Deep mining',
      description: "Mason's lodges give +25% instead of 15%.",
      turns: 7,
      cost: {ResourceType.wood: 150, ResourceType.stone: 100},
      requires: ['quarrying'],
      era: 2,
      branch: TechBranch.economy,
      bonusBuildingBoost: {YieldKind.minerals: 0.10},
    ),
    Technology(
      id: 'forestry',
      name: 'Forestry',
      description: 'Sawmills give +25% wood instead of 15%.',
      turns: 7,
      cost: {ResourceType.wood: 150, ResourceType.stone: 100},
      requires: ['sawmilling'],
      era: 3,
      branch: TechBranch.economy,
      bonusBuildingBoost: {YieldKind.wood: 0.10},
    ),
    Technology(
      id: 'trade',
      name: 'Trade',
      description: 'Unlocks the market: exchange resources 2:1.',
      turns: 7,
      cost: {
        ResourceType.wood: 160,
        ResourceType.stone: 120,
        ResourceType.iron: 40
      },
      requires: ['mathematics'],
      era: 3,
      branch: TechBranch.economy,
    ),
    Technology(
      id: 'supply_lines',
      name: 'Supply lines',
      description: 'Units eat 15% less food (25% less with Granaries).',
      turns: 8,
      cost: {
        ResourceType.wood: 160,
        ResourceType.stone: 100,
        ResourceType.iron: 40
      },
      requires: ['trade', 'granaries'],
      era: 3,
      branch: TechBranch.economy,
      upkeepDiscount: 0.15,
    ),
    Technology(
      id: 'gunpowder',
      name: 'Gunpowder',
      description: 'Unlocks the musketeer: replaces the soldier line.',
      turns: 8,
      cost: {
        ResourceType.wood: 150,
        ResourceType.stone: 120,
        ResourceType.iron: 100
      },
      requires: ['ironworking'],
      era: 3,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.musketeer],
    ),
    Technology(
      id: 'cavalry_tactics',
      name: 'Cavalry tactics',
      description: 'Unlocks the dragoon: mounted infantry that can capture.',
      turns: 8,
      cost: {
        ResourceType.wood: 160,
        ResourceType.stone: 100,
        ResourceType.iron: 100
      },
      requires: ['horseback_riding', 'gunpowder'],
      era: 3,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.dragoon],
    ),
    Technology(
      id: 'artillery',
      name: 'Artillery',
      description: 'Unlocks the cannon: range 4, strong against buildings.',
      turns: 9,
      cost: {
        ResourceType.wood: 180,
        ResourceType.stone: 140,
        ResourceType.iron: 120
      },
      requires: ['gunpowder', 'siege_engineering'],
      era: 3,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.cannon],
    ),
    Technology(
      id: 'standing_army',
      name: 'Standing army',
      description: 'Units trained in barracks cost 15% less.',
      turns: 7,
      cost: {
        ResourceType.wood: 140,
        ResourceType.stone: 100,
        ResourceType.iron: 80
      },
      requires: ['ironworking'],
      era: 2,
      branch: TechBranch.land,
      trainDiscount: 0.15,
    ),
    Technology(
      id: 'fortification',
      name: 'Fortification',
      description:
          'Unlocks the fortress (tower, barracks and strong walls in one); new walls +10% health.',
      turns: 8,
      cost: {
        ResourceType.wood: 150,
        ResourceType.stone: 200,
        ResourceType.iron: 60
      },
      requires: ['watchtowers', 'masonry'],
      era: 2,
      branch: TechBranch.defence,
      wallHealthBonus: 0.10,
    ),
    Technology(
      id: 'engineering',
      name: 'Engineering',
      description: 'Era key. Opens the modern age. Upgrades cost 10% less.',
      turns: 8,
      cost: {
        ResourceType.wood: 180,
        ResourceType.stone: 160,
        ResourceType.iron: 100
      },
      requires: ['artillery', 'trade'],
      era: 3,
      branch: TechBranch.defence,
      upgradeDiscount: 0.10,
    ),
    Technology(
      id: 'shipbuilding',
      name: 'Shipbuilding',
      description:
          'Unlocks the scout boat: unarmed, carries 4 land units across the water.',
      turns: 7,
      cost: {
        ResourceType.wood: 160,
        ResourceType.stone: 100,
        ResourceType.iron: 40
      },
      requires: ['forestry', 'seafaring'],
      era: 3,
      branch: TechBranch.naval,
      unlocksUnits: [UnitType.scoutBoat],
    ),
    Technology(
      id: 'fishing',
      name: 'Fishing',
      description:
          'Unlocks the fishing boat: catches the fish in the water as food.',
      turns: 6,
      cost: {ResourceType.wood: 120, ResourceType.stone: 60},
      requires: ['shipbuilding'],
      era: 3,
      branch: TechBranch.naval,
      unlocksUnits: [UnitType.fishingBoat],
    ),
    Technology(
      id: 'navigation',
      name: 'Navigation',
      description:
          'Unlocks the warship: armed, hits ships, units and buildings on the coast.',
      turns: 8,
      cost: {
        ResourceType.wood: 160,
        ResourceType.stone: 100,
        ResourceType.iron: 60
      },
      requires: ['shipbuilding'],
      era: 3,
      branch: TechBranch.naval,
      unlocksUnits: [UnitType.warship],
    ),
    Technology(
      id: 'naval_mines',
      name: 'Naval mines',
      description:
          'Unlocks the minelayer: lays hidden mines on water tiles that hurt enemy boats badly (60 damage).',
      turns: 8,
      cost: {
        ResourceType.wood: 140,
        ResourceType.stone: 100,
        ResourceType.iron: 100
      },
      requires: ['navigation'],
      era: 4,
      branch: TechBranch.naval,
      unlocksUnits: [UnitType.minelayer],
    ),
    Technology(
      id: 'minesweeping',
      name: 'Minesweeping',
      description:
          'Unlocks the minesweeper: clears every mine it sails over, unharmed.',
      turns: 8,
      cost: {
        ResourceType.wood: 140,
        ResourceType.stone: 100,
        ResourceType.iron: 80
      },
      requires: ['naval_mines'],
      era: 4,
      branch: TechBranch.naval,
      unlocksUnits: [UnitType.minesweeper],
    ),
    Technology(
      id: 'harbour_defences',
      name: 'Harbour defences',
      description:
          'The minelayer can build sea barriers: walls on water tiles that block enemy boats.',
      turns: 7,
      cost: {
        ResourceType.wood: 140,
        ResourceType.stone: 160,
        ResourceType.iron: 40
      },
      requires: ['shipbuilding', 'masonry'],
      era: 3,
      branch: TechBranch.naval,
    ),
    Technology(
      id: 'hydraulics',
      name: 'Hydraulic engineering',
      description:
          'Architects can build dams on water tiles next to the shore: land units can cross them, boats cannot.',
      turns: 9,
      cost: {
        ResourceType.wood: 160,
        ResourceType.stone: 200,
        ResourceType.iron: 60
      },
      requires: ['masonry', 'mathematics'],
      era: 2,
      branch: TechBranch.defence,
    ),
    Technology(
      id: 'naval_supremacy',
      name: 'Naval supremacy',
      description:
          'Unlocks the galleon: the strongest ship of the age, ranged, hits buildings on the coast.',
      turns: 10,
      cost: {
        ResourceType.wood: 200,
        ResourceType.stone: 160,
        ResourceType.iron: 140
      },
      requires: ['navigation', 'gunpowder'],
      era: 4,
      branch: TechBranch.naval,
      unlocksUnits: [UnitType.galleon],
    ),
    Technology(
      id: 'electricity',
      name: 'Electricity',
      description: '+20% output of all production.',
      turns: 10,
      cost: {
        ResourceType.wood: 250,
        ResourceType.stone: 200,
        ResourceType.iron: 120
      },
      requires: ['engineering'],
      era: 4,
      branch: TechBranch.economy,
      yieldBonus: {
        YieldKind.food: 0.20,
        YieldKind.wood: 0.20,
        YieldKind.minerals: 0.20
      },
    ),
    Technology(
      id: 'modern_logistics',
      name: 'Modern logistics',
      description:
          'Units eat another 25% less food: half of the original upkeep with the earlier logistics.',
      turns: 10,
      cost: {
        ResourceType.wood: 250,
        ResourceType.stone: 200,
        ResourceType.iron: 120
      },
      requires: ['electricity', 'supply_lines'],
      era: 4,
      branch: TechBranch.economy,
      upkeepDiscount: 0.25,
    ),
    Technology(
      id: 'modern_medicine',
      name: 'Modern medicine',
      description:
          'Wounded units recover a little on land nobody owns too, not only on your own land (never on the land of another player).',
      turns: 10,
      cost: {
        ResourceType.wood: 250,
        ResourceType.stone: 200,
        ResourceType.iron: 150
      },
      requires: ['electricity'],
      era: 5,
      branch: TechBranch.science,
      healAnywhere: true,
    ),
    Technology(
      id: 'radar',
      name: 'Radar',
      description:
          'Towers and flak towers spot targets one tile farther. Unlocks mobile radar and extends aircraft detection by one tile.',
      turns: 11,
      cost: {
        ResourceType.wood: 260,
        ResourceType.stone: 220,
        ResourceType.iron: 160
      },
      requires: ['electricity'],
      era: 5,
      branch: TechBranch.science,
      towerRange: 1,
      detectionBonus: {StealthMedium.lowObservable: 1},
      unlocksUnits: [UnitType.mobileRadar],
    ),
    Technology(
      id: 'combustion',
      name: 'Combustion engine',
      description: 'Unlocks the tank.',
      turns: 11,
      cost: {
        ResourceType.wood: 260,
        ResourceType.stone: 220,
        ResourceType.iron: 200
      },
      requires: ['engineering'],
      era: 4,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.tank],
    ),
    Technology(
      id: 'air_defence_at_sea',
      name: 'Air defence at sea',
      description:
          'Unlocks the flak cruiser: armed for the air; strong against aircraft once they exist.',
      turns: 11,
      cost: {
        ResourceType.wood: 260,
        ResourceType.stone: 220,
        ResourceType.iron: 180
      },
      requires: ['radar', 'naval_supremacy'],
      era: 5,
      branch: TechBranch.naval,
      unlocksUnits: [UnitType.flakCruiser],
    ),
    Technology(
      id: 'flight',
      name: 'Flight',
      description:
          'Unlocks the airfield (trains aircraft, refuels them) and the scout plane. Aircraft must end a round within fuel range of an airfield.',
      turns: 12,
      cost: {
        ResourceType.wood: 280,
        ResourceType.stone: 240,
        ResourceType.iron: 200
      },
      requires: ['engineering'],
      era: 5,
      branch: TechBranch.air,
      unlocksUnits: [UnitType.scoutPlane],
    ),
    Technology(
      id: 'fighters',
      name: 'Fighters',
      description: 'Unlocks the fighter.',
      turns: 12,
      cost: {
        ResourceType.wood: 280,
        ResourceType.stone: 240,
        ResourceType.iron: 220
      },
      requires: ['flight'],
      era: 5,
      branch: TechBranch.air,
      unlocksUnits: [UnitType.fighter],
    ),
    Technology(
      id: 'bombers',
      name: 'Bombers',
      description: 'Unlocks the bomber: destroys walls, towers and buildings.',
      turns: 13,
      cost: {
        ResourceType.wood: 300,
        ResourceType.stone: 260,
        ResourceType.iron: 240
      },
      requires: ['flight', 'artillery'],
      era: 5,
      branch: TechBranch.air,
      unlocksUnits: [UnitType.bomber],
    ),
    Technology(
      id: 'anti_air',
      name: 'Anti-air',
      description:
          'Unlocks the flak tower: shoots down enemy aircraft in range, and the mobile flak.',
      turns: 11,
      cost: {
        ResourceType.wood: 260,
        ResourceType.stone: 240,
        ResourceType.iron: 200
      },
      requires: ['radar', 'flight'],
      era: 5,
      branch: TechBranch.air,
      unlocksUnits: [UnitType.mobileFlak],
    ),
    Technology(
      id: 'air_transport',
      name: 'Air transport',
      description: 'Unlocks the transport plane: carries 4 units.',
      turns: 12,
      cost: {
        ResourceType.wood: 280,
        ResourceType.stone: 240,
        ResourceType.iron: 220
      },
      requires: ['flight', 'shipbuilding'],
      era: 5,
      branch: TechBranch.air,
      unlocksUnits: [UnitType.transportPlane],
    ),
    Technology(
      id: 'paratroopers',
      name: 'Paratroopers',
      description:
          'Unlocks the paratrooper: trained at the airfield, jumps off a transport plane up to 4 tiles away.',
      turns: 12,
      cost: {
        ResourceType.wood: 280,
        ResourceType.stone: 240,
        ResourceType.iron: 240
      },
      requires: ['air_transport', 'gunpowder'],
      era: 5,
      branch: TechBranch.air,
      unlocksUnits: [UnitType.paratrooper],
    ),
    Technology(
      id: 'maritime_patrol',
      name: 'Maritime patrol',
      description:
          'Unlocks the maritime patrol bomber: hits ships especially hard.',
      turns: 12,
      cost: {
        ResourceType.wood: 280,
        ResourceType.stone: 240,
        ResourceType.iron: 220
      },
      requires: ['flight', 'navigation'],
      era: 5,
      branch: TechBranch.air,
      unlocksUnits: [UnitType.patrolBomber],
    ),
    Technology(
      id: 'drill',
      name: 'Drill',
      description:
          'Infantry +10% attack and +10% health (soldier, musketeer, mercenary, knight).',
      turns: 7,
      cost: {
        ResourceType.wood: 140,
        ResourceType.stone: 100,
        ResourceType.iron: 110
      },
      requires: ['ironworking', 'bronze_weapons'],
      era: 2,
      branch: TechBranch.land,
      attackBonus: {
        UnitType.soldierTroop: 0.1,
        UnitType.musketeer: 0.1,
        UnitType.mercenary: 0.1,
        UnitType.knight: 0.1,
        UnitType.pikeman: 0.1,
        UnitType.specialForces: 0.1,
        UnitType.machineGunTeam: 0.1,
        UnitType.antiTankGun: 0.1,
        UnitType.mobileFlak: 0.1,
        UnitType.marines: 0.1,
        UnitType.legionary: 0.1,
        UnitType.partisan: 0.1,
        UnitType.motorizedInfantry: 0.1
      },
      healthBonus: {
        UnitType.soldierTroop: 0.1,
        UnitType.musketeer: 0.1,
        UnitType.mercenary: 0.1,
        UnitType.knight: 0.1,
        UnitType.pikeman: 0.1,
        UnitType.specialForces: 0.1,
        UnitType.machineGunTeam: 0.1,
        UnitType.antiTankGun: 0.1,
        UnitType.mobileFlak: 0.1,
        UnitType.marines: 0.1,
        UnitType.legionary: 0.1,
        UnitType.partisan: 0.1,
        UnitType.motorizedInfantry: 0.1
      },
    ),
    Technology(
      id: 'steel_armour',
      name: 'Steel armour',
      description: 'Infantry +10% defence.',
      turns: 7,
      cost: {
        ResourceType.wood: 140,
        ResourceType.stone: 120,
        ResourceType.iron: 120
      },
      requires: ['ironworking'],
      era: 2,
      branch: TechBranch.land,
      defenceBonus: {
        UnitType.soldierTroop: 0.1,
        UnitType.musketeer: 0.1,
        UnitType.mercenary: 0.1,
        UnitType.knight: 0.1,
        UnitType.pikeman: 0.1,
        UnitType.specialForces: 0.1,
        UnitType.marines: 0.1,
        UnitType.legionary: 0.1,
        UnitType.partisan: 0.1,
        UnitType.motorizedInfantry: 0.1
      },
    ),
    Technology(
      id: 'composite_bows',
      name: 'Composite bows',
      description: 'Archers +10% attack and +10% health.',
      turns: 7,
      cost: {
        ResourceType.wood: 140,
        ResourceType.stone: 100,
        ResourceType.iron: 90
      },
      requires: ['archery'],
      era: 2,
      branch: TechBranch.land,
      attackBonus: {UnitType.archer: 0.1},
      healthBonus: {UnitType.archer: 0.1},
    ),
    Technology(
      id: 'cavalry_charge',
      name: 'Lances and saddles',
      description:
          'Mounted units +10% attack and +10% health (rider, knight, dragoon).',
      turns: 7,
      cost: {
        ResourceType.wood: 150,
        ResourceType.stone: 100,
        ResourceType.iron: 110
      },
      requires: ['horseback_riding'],
      era: 2,
      branch: TechBranch.land,
      attackBonus: {
        UnitType.rider: 0.1,
        UnitType.knight: 0.1,
        UnitType.warElephant: 0.1,
        UnitType.dragoon: 0.1
      },
      healthBonus: {
        UnitType.rider: 0.1,
        UnitType.knight: 0.1,
        UnitType.warElephant: 0.1,
        UnitType.dragoon: 0.1
      },
    ),
    Technology(
      id: 'siege_crews',
      name: 'Siege crews',
      description:
          'Unlocks catapults. Rams, catapults and cannons gain 15% attack.',
      unlocksUnits: [UnitType.catapult],
      turns: 7,
      cost: {
        ResourceType.wood: 150,
        ResourceType.stone: 110,
        ResourceType.iron: 100
      },
      requires: ['siege_engineering'],
      era: 2,
      branch: TechBranch.land,
      attackBonus: {
        UnitType.ram: 0.15,
        UnitType.cannon: 0.15,
        UnitType.rocketLauncher: 0.15,
        UnitType.selfPropelledGun: 0.15,
        UnitType.catapult: 0.15,
        UnitType.howitzer: 0.15,
        UnitType.gasArtillery: 0.15
      },
    ),
    Technology(
      id: 'rifled_weapons',
      name: 'Rifled weapons',
      description: 'Infantry +10% attack and +10% defence.',
      turns: 10,
      cost: {
        ResourceType.wood: 250,
        ResourceType.stone: 200,
        ResourceType.iron: 200
      },
      requires: ['gunpowder', 'steel_armour'],
      era: 4,
      branch: TechBranch.land,
      attackBonus: {
        UnitType.soldierTroop: 0.1,
        UnitType.musketeer: 0.1,
        UnitType.mercenary: 0.1,
        UnitType.knight: 0.1,
        UnitType.pikeman: 0.1,
        UnitType.specialForces: 0.1,
        UnitType.machineGunTeam: 0.1,
        UnitType.antiTankGun: 0.1,
        UnitType.mobileFlak: 0.1,
        UnitType.marines: 0.1,
        UnitType.legionary: 0.1,
        UnitType.partisan: 0.1,
        UnitType.motorizedInfantry: 0.1
      },
      defenceBonus: {
        UnitType.soldierTroop: 0.1,
        UnitType.musketeer: 0.1,
        UnitType.mercenary: 0.1,
        UnitType.knight: 0.1,
        UnitType.pikeman: 0.1,
        UnitType.specialForces: 0.1,
        UnitType.machineGunTeam: 0.1,
        UnitType.antiTankGun: 0.1,
        UnitType.mobileFlak: 0.1,
        UnitType.marines: 0.1,
        UnitType.legionary: 0.1,
        UnitType.partisan: 0.1,
        UnitType.motorizedInfantry: 0.1
      },
    ),
    Technology(
      id: 'sharpshooters',
      name: 'Sharpshooters',
      description: 'Archers and musketeers +10% attack and +10% defence.',
      turns: 10,
      cost: {
        ResourceType.wood: 240,
        ResourceType.stone: 200,
        ResourceType.iron: 190
      },
      requires: ['composite_bows', 'gunpowder'],
      era: 4,
      branch: TechBranch.land,
      attackBonus: {
        UnitType.archer: 0.1,
        UnitType.musketeer: 0.1,
        UnitType.machineGunTeam: 0.1,
        UnitType.antiTankGun: 0.1,
        UnitType.mobileFlak: 0.1
      },
      defenceBonus: {
        UnitType.archer: 0.1,
        UnitType.musketeer: 0.1,
        UnitType.machineGunTeam: 0.1,
        UnitType.antiTankGun: 0.1,
        UnitType.mobileFlak: 0.1
      },
    ),
    Technology(
      id: 'cavalry_doctrine',
      name: 'Cavalry doctrine',
      description: 'Mounted units +10% attack and +10% defence.',
      turns: 10,
      cost: {
        ResourceType.wood: 250,
        ResourceType.stone: 200,
        ResourceType.iron: 200
      },
      requires: ['cavalry_charge', 'cavalry_tactics'],
      era: 4,
      branch: TechBranch.land,
      attackBonus: {
        UnitType.rider: 0.1,
        UnitType.knight: 0.1,
        UnitType.warElephant: 0.1,
        UnitType.dragoon: 0.1
      },
      defenceBonus: {
        UnitType.rider: 0.1,
        UnitType.knight: 0.1,
        UnitType.warElephant: 0.1,
        UnitType.dragoon: 0.1
      },
    ),
    Technology(
      id: 'heavy_ordnance',
      name: 'Heavy ordnance',
      unlocksUnits: [UnitType.howitzer],
      description:
          'Rams, cannons and the guns and rockets that follow them +15% attack and +10% health.',
      turns: 11,
      cost: {
        ResourceType.wood: 260,
        ResourceType.stone: 220,
        ResourceType.iron: 220
      },
      requires: ['artillery', 'siege_crews'],
      era: 4,
      branch: TechBranch.land,
      attackBonus: {
        UnitType.ram: 0.15,
        UnitType.cannon: 0.15,
        UnitType.rocketLauncher: 0.15,
        UnitType.selfPropelledGun: 0.15,
        UnitType.catapult: 0.15,
        UnitType.howitzer: 0.15,
        UnitType.gasArtillery: 0.15
      },
      healthBonus: {
        UnitType.ram: 0.1,
        UnitType.cannon: 0.1,
        UnitType.rocketLauncher: 0.1,
        UnitType.selfPropelledGun: 0.1,
        UnitType.catapult: 0.1,
        UnitType.howitzer: 0.1,
        UnitType.gasArtillery: 0.1
      },
    ),
    Technology(
      id: 'armoured_warfare',
      name: 'Armoured warfare',
      description:
          'Armoured vehicles +15% attack, +15% defence and +10% health. Unlocks the light tank, the mechanised infantry and the self-propelled gun.',
      turns: 12,
      cost: {
        ResourceType.wood: 300,
        ResourceType.stone: 250,
        ResourceType.iron: 300
      },
      requires: ['combustion'],
      era: 5,
      branch: TechBranch.land,
      unlocksUnits: [
        UnitType.lightTank,
        UnitType.mechanizedInfantry,
        UnitType.selfPropelledGun
      ],
      attackBonus: {
        UnitType.tank: 0.15,
        UnitType.tankDestroyer: 0.15,
        UnitType.lightTank: 0.15,
        UnitType.mechanizedInfantry: 0.15,
        UnitType.armouredCar: 0.15,
        UnitType.heavyTank: 0.15
      },
      defenceBonus: {
        UnitType.tank: 0.15,
        UnitType.tankDestroyer: 0.15,
        UnitType.lightTank: 0.15,
        UnitType.mechanizedInfantry: 0.15,
        UnitType.armouredCar: 0.15,
        UnitType.heavyTank: 0.15
      },
      healthBonus: {
        UnitType.tank: 0.10,
        UnitType.tankDestroyer: 0.10,
        UnitType.lightTank: 0.10,
        UnitType.mechanizedInfantry: 0.10,
        UnitType.armouredCar: 0.10,
        UnitType.heavyTank: 0.10
      },
    ),
    Technology(
      id: 'steel_hulls',
      name: 'Steel hulls',
      description: 'Unlocks the cruiser: lightly armed, carries 6 land units.',
      turns: 11,
      cost: {
        ResourceType.wood: 260,
        ResourceType.stone: 200,
        ResourceType.iron: 240
      },
      requires: ['navigation', 'electricity'],
      era: 4,
      branch: TechBranch.naval,
      unlocksUnits: [UnitType.cruiser],
    ),
    // ---- the arsenal concept, stage 1 (docs/concept/arsenal/ConceptArsenal.md, 6.3): appended at the END of the list, because
    // `EraPresets.techsFor` picks the technologies of a start era in tree order and must keep today's picks. The era of a technology
    // is its `era` field, so a technology down here still belongs to its era.
    Technology(
      id: 'pike_formations',
      name: 'Pike formations',
      description: 'Unlocks the pikeman: holds off cavalry.',
      turns: 6,
      cost: {
        ResourceType.wood: 60,
        ResourceType.stone: 40,
        ResourceType.iron: 50
      },
      requires: ['bronze_weapons', 'drill'],
      era: 2,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.pikeman],
    ),
    Technology(
      id: 'machine_guns',
      name: 'Machine guns',
      description:
          'Unlocks the machine-gun team: shreds infantry and cavalry, weak against armour.',
      turns: 10,
      cost: {
        ResourceType.wood: 240,
        ResourceType.stone: 200,
        ResourceType.iron: 200
      },
      requires: ['rifled_weapons'],
      era: 4,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.machineGunTeam],
    ),
    Technology(
      id: 'anti_tank_weapons',
      name: 'Anti-tank weapons',
      description:
          'Unlocks the anti-tank gun and the tank destroyer: strong against armour.',
      turns: 12,
      cost: {
        ResourceType.wood: 280,
        ResourceType.stone: 240,
        ResourceType.iron: 280
      },
      requires: ['armoured_warfare'],
      era: 5,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.antiTankGun, UnitType.tankDestroyer],
    ),
    Technology(
      id: 'rotorcraft',
      name: 'Rotorcraft',
      description: 'Unlocks attack, transport and anti-submarine helicopters.',
      turns: 12,
      cost: {
        ResourceType.wood: 280,
        ResourceType.stone: 240,
        ResourceType.iron: 240
      },
      requires: ['flight'],
      era: 5,
      branch: TechBranch.air,
      unlocksUnits: [
        UnitType.attackHelicopter,
        UnitType.transportHelicopter,
        UnitType.aswHelicopter
      ],
    ),
    // The arsenal concept, stage 2 (6.3): the first stealth unit and its hunter.
    Technology(
      id: 'submarines',
      name: 'Submarines',
      description:
          'Unlocks the submarine: hidden below the waves, it strikes big ships and can slip through closed waters. A destroyer finds it from 4 tiles.',
      turns: 11,
      cost: {
        ResourceType.wood: 240,
        ResourceType.stone: 200,
        ResourceType.iron: 260
      },
      requires: ['naval_mines', 'steel_hulls'],
      era: 4,
      branch: TechBranch.naval,
      unlocksUnits: [UnitType.submarine],
    ),
    Technology(
      id: 'sonar',
      name: 'Sonar',
      description:
          'Unlocks the destroyer, the submarine hunter. Every harbour, ship and aircraft of yours that listens for submarines finds them 2 tiles farther.',
      turns: 11,
      cost: {
        ResourceType.wood: 280,
        ResourceType.stone: 220,
        ResourceType.iron: 260
      },
      requires: ['submarines'],
      era: 5,
      branch: TechBranch.naval,
      unlocksUnits: [UnitType.destroyer],
      detectionBonus: {StealthMedium.submerged: 2},
    ),
    // The arsenal concept, stage 12 (6.3): the land and sea of the world wars, four technologies of era V.
    Technology(
      id: 'heavy_armour',
      name: 'Heavy armour',
      description:
          'Unlocks the heavy tank: the slow, heavily armoured breakthrough tank.',
      turns: 12,
      cost: {
        ResourceType.wood: 300,
        ResourceType.stone: 260,
        ResourceType.iron: 320
      },
      requires: ['armoured_warfare'],
      era: 5,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.heavyTank],
    ),
    Technology(
      id: 'rocket_artillery',
      name: 'Rocket artillery',
      description:
          'Unlocks the rocket launcher: an area bombardment from far away.',
      turns: 12,
      cost: {
        ResourceType.wood: 290,
        ResourceType.stone: 250,
        ResourceType.iron: 270
      },
      requires: ['heavy_ordnance', 'combustion'],
      era: 5,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.rocketLauncher],
    ),
    Technology(
      id: 'naval_aviation',
      name: 'Naval aviation',
      description:
          'Unlocks the aircraft carrier: a mobile airbase for your aircraft (five seats, more with the navy mastery).',
      turns: 12,
      cost: {
        ResourceType.wood: 300,
        ResourceType.stone: 240,
        ResourceType.iron: 300
      },
      requires: ['flight', 'naval_supremacy'],
      era: 5,
      branch: TechBranch.naval,
      unlocksUnits: [UnitType.carrier],
    ),
    Technology(
      id: 'amphibious_warfare',
      name: 'Amphibious warfare',
      description:
          'Unlocks the marines: naval infantry that keep their actions after they land.',
      turns: 11,
      cost: {
        ResourceType.wood: 270,
        ResourceType.stone: 230,
        ResourceType.iron: 260
      },
      requires: ['naval_supremacy', 'armoured_warfare'],
      era: 5,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.marines],
    ),
    Technology(
      id: 'legions',
      name: 'Legions',
      description: 'Unlocks legionaries at the barracks.',
      turns: 5,
      cost: {
        ResourceType.wood: 90,
        ResourceType.stone: 55,
        ResourceType.iron: 30
      },
      requires: ['bronze_weapons'],
      era: 1,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.legionary],
    ),
    Technology(
      id: 'seafaring',
      name: 'Seafaring',
      description:
          'Unlocks coastal harbours and galleys that carry three land units.',
      turns: 5,
      cost: {
        ResourceType.wood: 90,
        ResourceType.stone: 60,
        ResourceType.iron: 20
      },
      requires: ['sawmilling'],
      era: 1,
      branch: TechBranch.naval,
      unlocksUnits: [UnitType.galley],
    ),
    Technology(
      id: 'war_elephants',
      name: 'War elephants',
      description: 'Unlocks war elephants at the barracks.',
      turns: 7,
      cost: {
        ResourceType.wood: 150,
        ResourceType.stone: 100,
        ResourceType.iron: 100
      },
      requires: ['horseback_riding', 'bronze_weapons'],
      era: 2,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.warElephant],
    ),
    Technology(
      id: 'guerrilla_warfare',
      name: 'Guerrilla warfare',
      description:
          'Unlocks concealed partisans. They cannot capture buildings.',
      turns: 9,
      cost: {
        ResourceType.wood: 180,
        ResourceType.stone: 140,
        ResourceType.iron: 110
      },
      requires: ['gunpowder'],
      era: 3,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.partisan],
    ),
    Technology(
      id: 'motorisation',
      name: 'Motorisation',
      description: 'Unlocks motorised infantry and armoured cars.',
      turns: 10,
      cost: {
        ResourceType.wood: 240,
        ResourceType.stone: 200,
        ResourceType.iron: 200
      },
      requires: ['combustion'],
      era: 4,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.motorizedInfantry, UnitType.armouredCar],
    ),
    Technology(
      id: 'chemical_weapons',
      name: 'Chemical weapons',
      description:
          'Unlocks gas artillery. Firing it causes a diplomatic incident.',
      turns: 10,
      cost: {
        ResourceType.wood: 240,
        ResourceType.stone: 200,
        ResourceType.iron: 200
      },
      requires: ['mathematics', 'rifled_weapons'],
      era: 4,
      branch: TechBranch.science,
      unlocksUnits: [UnitType.gasArtillery],
    ),
    Technology(
      id: 'protective_equipment',
      defenceBonus: {
        UnitType.soldierTroop: 0.1,
        UnitType.mercenary: 0.1,
        UnitType.pikeman: 0.1,
        UnitType.specialForces: 0.1,
        UnitType.marines: 0.1,
        UnitType.legionary: 0.1,
        UnitType.partisan: 0.1,
        UnitType.motorizedInfantry: 0.1
      },
      name: 'Protective equipment',
      description: 'Infantry gain 10% defence.',
      turns: 10,
      cost: {
        ResourceType.wood: 240,
        ResourceType.stone: 200,
        ResourceType.iron: 200
      },
      requires: ['chemical_weapons'],
      era: 4,
      branch: TechBranch.defence,
    ),
    Technology(
      id: 'airships',
      name: 'Airships',
      description: 'Allows airfields and observation airships.',
      turns: 10,
      cost: {
        ResourceType.wood: 240,
        ResourceType.stone: 200,
        ResourceType.iron: 200
      },
      requires: ['combustion'],
      era: 4,
      branch: TechBranch.air,
      unlocksUnits: [UnitType.airship],
    ),
    Technology(
      id: 'espionage',
      name: 'Espionage',
      description: 'Train spies at city centres to steal a technology from a nearby rival city.',
      turns: 10,
      cost: {ResourceType.wood: 240, ResourceType.stone: 200, ResourceType.iron: 200},
      requires: ['cavalry_tactics', 'writing'],
      era: 4,
      branch: TechBranch.land,
      unlocksUnits: [UnitType.spy],
    ),
    // Stage 13: the jet generation and strategic bomber (6.3).
    Technology(
      id: 'jet_engines',
      name: 'Jet engines',
      description: 'Unlocks the jet fighter, jet bomber and strike fighter.',
      turns: 12,
      cost: {
        ResourceType.wood: 300,
        ResourceType.stone: 260,
        ResourceType.iron: 300
      },
      requires: ['flight', 'combustion'],
      era: 5,
      branch: TechBranch.air,
      unlocksUnits: [
        UnitType.jetFighter,
        UnitType.jetBomber,
        UnitType.strikeFighter
      ],
    ),
    Technology(
      id: 'strategic_bombing',
      name: 'Strategic bombing',
      description:
          'Unlocks the heavy bomber, built to break fortifications and infantry lines.',
      turns: 13,
      cost: {
        ResourceType.wood: 320,
        ResourceType.stone: 280,
        ResourceType.iron: 320
      },
      requires: ['bombers', 'jet_engines'],
      era: 5,
      branch: TechBranch.air,
      unlocksUnits: [UnitType.heavyBomber],
    ),
    // Era VI, the Digital Age: appended at the end, so `EraPresets.techsFor` picks the technologies of the older eras as before.
    Technology(
      id: 'liquid_rockets',
      name: 'Liquid rockets',
      description: 'Unlocks the missile silo and the V2 rocket.',
      turns: 12,
      cost: {ResourceType.wood: 275, ResourceType.stone: 240, ResourceType.iron: 290},
      requires: ['bombers', 'heavy_ordnance'],
      era: 5,
      branch: TechBranch.air,
      unlocksUnits: [UnitType.v2Rocket],
    ),
    ...digitalAgeTechnologies,
  ]);

  Technology? byId(String id) {
    // Looked up very often (every research bonus asks for each completed
    // technology), so the first technology per id is indexed once per tree.
    final index = _indexes[technologies] ??= () {
      final byId = <String, Technology>{};
      for (final t in technologies) {
        byId.putIfAbsent(t.id, () => t);
      }
      return byId;
    }();
    return index[id];
  }

  static final Expando<Map<String, Technology>> _indexes = Expando();
}
