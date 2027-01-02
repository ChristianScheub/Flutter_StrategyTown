import '../combat/combat_role.dart';
import 'air_order.dart';
import 'stealth.dart';
import 'unit.dart';

/// Where a unit can move. Land units walk, water units sail, air units fly
/// over everything.
enum UnitDomain { land, water, air }

/// The interception class used by defences when this unit strikes.
enum MissileClass { cruise, ballistic }

/// Everything that distinguishes one kind of unit, in one place. To add a unit:
/// add a [UnitType], one entry in [UnitSpecs] with its [textKey], its texts in
/// the translations file, its research and where it is trained. Rules and screens read this table instead of switching on the type.
class UnitSpec {
  /// Where the app finds the texts of this unit: `unit.<textKey>.name` and
  /// `.description` in `flutter_app/assets/i18n/translations.json`. A new unit
  /// gets its entry there too; `codex_texts_test.dart` fails without it.
  final String textKey;

  /// The English name: what saves, logs and the backend use. The app shows the
  /// text of [textKey].
  final String name;
  /// The next type in the stage-16 upgrade chain, if any.
  final UnitType? successor;

  /// For a type that stays useful beside its successor: it is trained on until [retiresWith] is researched, and only then
  /// leaves the lists (null: as soon as the successor is). It can be upgraded from the start all the same.
  final UnitType? retiresWith;

  /// Symbol on the map, and in the action panel (when it differs).
  final String emoji;
  final String? panelEmoji;

  /// ARGB colour of the unit's marker.
  final int color;

  /// Food it costs to train when no building says otherwise.
  final int foodCost;

  /// Food it eats every round while it lives (before research discounts).
  final int upkeep;

  final UnitDomain domain;

  /// How many land units it carries (0: none).
  final int capacity;

  /// Damage multiplier against buildings (0: cannot wreck buildings). Such
  /// units never capture them.
  final int buildingDamage;

  /// Whether the unit takes over a building it attacks or enters.
  final bool captures;

  /// Base values for units built from the table ([builtFromSpec]).
  final bool builtFromSpec;
  final int actions;
  final int attack;
  final int defense;
  final int health;
  final int range;

  /// Food it catches per action when it harvests fish (0: does not fish).
  final int harvestFood;

  /// Aircraft only: how far from its base one order may reach (0: no aircraft that has a base). The air mastery adds to it
  /// (`AirFlight.radiusOf`).
  final int radius;

  /// Aircraft only: the orders it can be given ([AirOrder]).
  final Set<AirOrder> airOrders;

  /// Damage multiplier against targets of another domain (default 1).
  final Map<UnitDomain, double> strongAgainst;

  /// The class of the unit for the counter table ([CombatRole], `CounterTable`): [CombatRole.none] for
  /// units that do not fight, and for the commander and the virtual tower.
  final CombatRole role;

  /// Whether it can hit aircraft (ground units and ships cannot unless set).
  final bool hitsAir;

  /// How much farther than usual the AI sees from this unit (scouts).
  final int vision;

  /// How far from its transport a passenger of this kind may step off (1:
  /// next to it; paratroopers jump farther).
  final int dropRange;

  /// What hides the unit from the others (arsenal concept 6.2.2): its medium and signature. Null: an ordinary unit. A stealth unit
  /// is concealed from every player whose side has not detected it (`StealthRules`), and only a unit with a stealth can go covert
  /// across closed land (6.2.3).
  final Stealth? stealth;

  /// The base range at which this unit detects stealth units, per medium (empty: it detects none but the units next to it, which
  /// every unit does). The technologies of the owner add their `detectionBonus` to it, the signature of the target is subtracted.
  final Map<StealthMedium, int> detects;

  /// The radius, in Manhattan tiles, of an area attack (arsenal concept 6.2.1 rule 10; 0: the attack hits its target only). The attack
  /// is aimed at one target as ever; then every other unit within the radius of the target tile that belongs to a player the attacker's
  /// owner is at war with takes half of the damage ([CombatSystem.splashTargets]). Used by the rocket launcher, and in later stages by the
  /// gas artillery, the drone swarm and the nuclear warhead.
  final int splash;

  /// The aircraft this unit supports as an airbase (0: it is no airbase; arsenal concept 6.2.9, D-30): 5 for the carrier, plus one seat for every two
  /// levels of the owner's navy mastery (`MasteryRules.hangarBonus`). "Hangar above 0" says
  /// "is an airbase": no second field is needed. A carrier carries no land units (`capacity` 0), heals nothing and trains nothing.
  final int hangar;

  /// Whether this transport must load and unload on an own airfield.
  final bool runway;

  /// Unloading costs one action and preserves the remaining budget.
  final bool amphibious;
  /// A stationary unit consumed by its attack.
  final bool expendable;
  final bool nuclearBlast;
  final MissileClass? missileClass;

  const UnitSpec({
    required this.textKey,
    required this.name,
    this.successor,
    this.retiresWith,
    required this.emoji,
    this.panelEmoji,
    required this.color,
    required this.foodCost,
    this.upkeep = 1,
    this.domain = UnitDomain.land,
    this.capacity = 0,
    this.buildingDamage = 0,
    this.captures = true,
    this.builtFromSpec = false,
    this.actions = 2,
    this.attack = 0,
    this.defense = 0,
    this.health = 50,
    this.range = 1,
    this.harvestFood = 0,
    this.radius = 0,
    this.airOrders = const {},
    this.strongAgainst = const {},
    this.role = CombatRole.none,
    this.hitsAir = false,
    this.dropRange = 1,
    this.vision = 0,
    this.stealth,
    this.detects = const {},
    this.splash = 0,
    this.hangar = 0,
    this.runway = false,
    this.amphibious = false,
    this.expendable = false,
    this.nuclearBlast = false,
    this.missileClass,
  });
}

class UnitSpecs {
  UnitSpecs._();

  static UnitSpec of(UnitType type) => _byIndex[type.index];

  /// The number of rows of the table: one per [UnitType] (a test pins that the two are equal).
  static int get length => _byIndex.length;

  /// The specs in the order of [UnitType.values], looked up by index: asked
  /// for every unit in every search, a constant list needs no hash look-up
  /// and no first-use check.
  static const List<UnitSpec> _byIndex = <UnitSpec>[
    // UnitType.settler
    UnitSpec(textKey: 'settler', name: 'Settler', emoji: '👨‍👩‍👧‍👦', panelEmoji: '👨‍🌾', color: 0xFF9C27B0, foodCost: 100, upkeep: 1),
    // UnitType.farmer
    UnitSpec(textKey: 'farmer', name: 'Farmer', emoji: '👨‍🌾', panelEmoji: '🌾', color: 0xFF4CAF50, foodCost: 50, upkeep: 1),
    // UnitType.lumberjack
    UnitSpec(textKey: 'lumberjack', name: 'Lumberjack', emoji: '🪓', color: 0xFFFF9800, foodCost: 40, upkeep: 1),
    // UnitType.miner
    UnitSpec(textKey: 'miner', name: 'Miner', emoji: '⛏️', color: 0xFF2196F3, foodCost: 60, upkeep: 1),
    // UnitType.commander
    UnitSpec(textKey: 'commander', name: 'Commander', emoji: '👨‍✈️', panelEmoji: '⚔️', color: 0xFFF44336, foodCost: 70, upkeep: 2),
    // UnitType.knight
    UnitSpec(textKey: 'knight', successor: UnitType.tank, name: 'Knight', emoji: '🏇', panelEmoji: '🗡️', color: 0xFF3F51B5, foodCost: 150, upkeep: 3, role: CombatRole.cavalry),
    // UnitType.soldierTroop
    UnitSpec(textKey: 'soldierTroop', successor: UnitType.musketeer, name: 'Soldier Troop', emoji: '💂', panelEmoji: '👥', color: 0xFF795548, foodCost: 100, upkeep: 2, role: CombatRole.footman),
    // UnitType.archer
    UnitSpec(textKey: 'archer', successor: UnitType.musketeer, name: 'Archer', emoji: '🏹', color: 0xFF009688, foodCost: 120, upkeep: 2, role: CombatRole.ranged),
    // UnitType.rider
    UnitSpec(textKey: 'rider', name: 'Rider', emoji: '🐎', color: 0xFFCDDC39, foodCost: 90, upkeep: 3, builtFromSpec: true, successor: UnitType.dragoon, actions: 4, attack: 6, defense: 2, health: 50, role: CombatRole.cavalry),
    // UnitType.mercenary
    UnitSpec(textKey: 'mercenary', successor: UnitType.musketeer, name: 'Mercenary', emoji: '🗡️', color: 0xFFFF5722, foodCost: 60, upkeep: 3, builtFromSpec: true, actions: 2, attack: 11, defense: 6, health: 90, role: CombatRole.footman),
    // UnitType.ram
    UnitSpec(textKey: 'ram', successor: UnitType.cannon, name: 'Battering Ram', emoji: '🐏', color: 0xFF607D8B, foodCost: 80, upkeep: 3, buildingDamage: 5, captures: false, builtFromSpec: true, actions: 2, attack: 8, defense: 3, health: 120, role: CombatRole.siege),
    // UnitType.musketeer
    UnitSpec(textKey: 'musketeer', name: 'Musketeer', emoji: '🔫', color: 0xFFFFC107, foodCost: 130, upkeep: 3, builtFromSpec: true, successor: UnitType.motorizedInfantry, actions: 2, attack: 14, defense: 7, health: 90, range: 3, role: CombatRole.ranged),
    // UnitType.dragoon
    UnitSpec(textKey: 'dragoon', successor: UnitType.armouredCar, name: 'Dragoon', emoji: '🏇', color: 0xFF8BC34A, foodCost: 140, upkeep: 3, builtFromSpec: true, actions: 3, attack: 12, defense: 6, health: 90, role: CombatRole.cavalry),
    // UnitType.cannon
    UnitSpec(textKey: 'cannon', name: 'Cannon', emoji: '💣', color: 0xFF37474F, foodCost: 120, upkeep: 4, buildingDamage: 5, captures: false, builtFromSpec: true, successor: UnitType.howitzer, actions: 2, attack: 14, defense: 2, health: 70, range: 4, role: CombatRole.siege),
    // UnitType.tank
    UnitSpec(textKey: 'tank', name: 'Tank', emoji: '🛡️', color: 0xFF1B5E20, foodCost: 200, upkeep: 5, builtFromSpec: true, successor: UnitType.heavyTank, actions: 3, attack: 24, defense: 12, health: 160, role: CombatRole.armour),
    // UnitType.scoutBoat
    UnitSpec(textKey: 'scoutBoat', name: 'Scout Boat', emoji: '⛵', color: 0xFF03A9F4, foodCost: 60, upkeep: 2, domain: UnitDomain.water, capacity: 4, actions: 5, health: 70),
    // UnitType.fishingBoat
    UnitSpec(textKey: 'fishingBoat', name: 'Fishing Boat', emoji: '🎣', color: 0xFF4DD0E1, foodCost: 40, upkeep: 1, domain: UnitDomain.water, actions: 3, health: 50, harvestFood: 20),
    // UnitType.warship
    UnitSpec(textKey: 'warship', name: 'Warship', emoji: '🚢', color: 0xFF303F9F, foodCost: 100, upkeep: 4, domain: UnitDomain.water, buildingDamage: 3, captures: false, builtFromSpec: true, successor: UnitType.galleon, actions: 4, attack: 15, defense: 6, health: 100, range: 3, role: CombatRole.warship),
    // UnitType.cruiser
    UnitSpec(textKey: 'cruiser', name: 'Cruiser', emoji: '⚓', color: 0xFF546E7A, foodCost: 160, upkeep: 4, domain: UnitDomain.water, capacity: 6, buildingDamage: 3, captures: false, builtFromSpec: true, actions: 5, attack: 9, defense: 8, health: 160, range: 2, role: CombatRole.warship),
    // UnitType.minelayer
    UnitSpec(textKey: 'minelayer', name: 'Minelayer', emoji: '🪢', color: 0xFF455A64, foodCost: 70, upkeep: 2, domain: UnitDomain.water, actions: 4, health: 60),
    // UnitType.minesweeper
    UnitSpec(textKey: 'minesweeper', name: 'Minesweeper', emoji: '🧹', color: 0xFF78909C, foodCost: 70, upkeep: 2, domain: UnitDomain.water, actions: 4, health: 70),
    // UnitType.galleon
    UnitSpec(textKey: 'galleon', name: 'Battleship', emoji: '🏴‍☠️', color: 0xFF1A237E, foodCost: 180, upkeep: 5, domain: UnitDomain.water, buildingDamage: 3, captures: false, builtFromSpec: true, actions: 4, attack: 22, defense: 9, health: 170, range: 3, role: CombatRole.warship),
    // UnitType.flakCruiser
    UnitSpec(textKey: 'flakCruiser', name: 'Flak Cruiser', emoji: '🛳️', color: 0xFF37474F, foodCost: 170, upkeep: 4, domain: UnitDomain.water, buildingDamage: 3, captures: false, builtFromSpec: true, actions: 5, attack: 8, defense: 8, health: 150, range: 3, hitsAir: true, strongAgainst: {UnitDomain.air: 2.5}, role: CombatRole.warship),
    // UnitType.scoutPlane
    UnitSpec(textKey: 'scoutPlane', successor: UnitType.reconDrone, radius: 16, airOrders: {AirOrder.scout, AirOrder.relocate}, name: 'Scout Plane', emoji: '🛩️', color: 0xFF81D4FA, foodCost: 80, upkeep: 2, domain: UnitDomain.air, actions: 8, health: 40, vision: 8),
    // UnitType.fighter
    UnitSpec(textKey: 'fighter', radius: 14, airOrders: {AirOrder.attack, AirOrder.patrol, AirOrder.relocate}, name: 'Propeller Fighter', emoji: '✈️', color: 0xFF1565C0, foodCost: 140, upkeep: 4, domain: UnitDomain.air, captures: false, builtFromSpec: true, successor: UnitType.jetFighter, actions: 7, attack: 14, defense: 6, health: 80, hitsAir: true, strongAgainst: {UnitDomain.air: 2.0}, role: CombatRole.fighter),
    // UnitType.bomber
    UnitSpec(textKey: 'bomber', radius: 12, airOrders: {AirOrder.attack, AirOrder.relocate}, name: 'Propeller Bomber', emoji: '🛫', color: 0xFF37474F, foodCost: 170, upkeep: 5, domain: UnitDomain.air, buildingDamage: 4, captures: false, builtFromSpec: true, successor: UnitType.jetBomber, actions: 6, attack: 12, defense: 3, health: 90, strongAgainst: {UnitDomain.water: 1.5}, role: CombatRole.bomber),
    // UnitType.transportPlane
    UnitSpec(textKey: 'transportPlane', radius: 12, airOrders: {AirOrder.jump, AirOrder.relocate}, name: 'Transport Plane', emoji: '🛬', color: 0xFF90A4AE, foodCost: 150, upkeep: 4, domain: UnitDomain.air, capacity: 4, actions: 6, health: 70, runway: true),
    // UnitType.patrolBomber
    UnitSpec(textKey: 'patrolBomber', radius: 14, airOrders: {AirOrder.attack, AirOrder.patrol, AirOrder.relocate}, name: 'Maritime Patrol Bomber', emoji: '🦅', color: 0xFF006064, foodCost: 160, upkeep: 4, domain: UnitDomain.air, buildingDamage: 2, captures: false, builtFromSpec: true, actions: 7, attack: 14, defense: 3, health: 80, strongAgainst: {UnitDomain.water: 2.5, UnitDomain.land: 0.6}, role: CombatRole.bomber, detects: {StealthMedium.submerged: 6}),
    // UnitType.paratrooper
    UnitSpec(textKey: 'paratrooper', name: 'Paratrooper', emoji: '🪂', color: 0xFF558B2F, foodCost: 130, upkeep: 3, builtFromSpec: true, actions: 3, attack: 10, defense: 5, health: 80, dropRange: 4, role: CombatRole.footman),
    // UnitType.architect
    UnitSpec(textKey: 'architect', name: 'Architect', emoji: '🏗️', panelEmoji: '👷', color: 0xFF9E9E9E, foodCost: 80, upkeep: 1),
    // UnitType.virtualTower
    UnitSpec(textKey: 'virtualTower', name: 'Virtual Tower', emoji: '🗼', color: 0xFF00BCD4, foodCost: 0, upkeep: 0),
    // UnitType.pikeman (arsenal concept, stage 1): holds off cavalry
    UnitSpec(textKey: 'pikeman', successor: UnitType.musketeer, retiresWith: UnitType.machineGunTeam, name: 'Pikeman', emoji: '🔱', color: 0xFF8D6E63, foodCost: 100, upkeep: 2, builtFromSpec: true, actions: 3, attack: 6, defense: 9, health: 90, role: CombatRole.pikeman),
    // UnitType.machineGunTeam: shreds infantry and cavalry, slow, weak against armour
    UnitSpec(textKey: 'machineGunTeam', successor: UnitType.motorizedInfantry, retiresWith: UnitType.mechanizedInfantry, name: 'Machine-gun Team', emoji: '🔫', color: 0xFF6D4C41, foodCost: 150, upkeep: 3, builtFromSpec: true, actions: 2, attack: 13, defense: 5, health: 80, range: 3, role: CombatRole.machineGun),
    // UnitType.antiTankGun: x1.8 against armour, slow and fragile
    UnitSpec(textKey: 'antiTankGun', successor: UnitType.tankDestroyer, retiresWith: UnitType.mainBattleTank, name: 'Anti-tank Gun', emoji: '🎯', color: 0xFF546E7A, foodCost: 110, upkeep: 3, builtFromSpec: true, actions: 2, attack: 20, defense: 4, health: 70, range: 3, role: CombatRole.antiArmour),
    // UnitType.tankDestroyer: the mobile anti-armour specialist beside the slow gun
    UnitSpec(textKey: 'tankDestroyer', successor: UnitType.mainBattleTank, name: 'Tank Destroyer', emoji: '🚜', color: 0xFF33691E, foodCost: 170, upkeep: 4, builtFromSpec: true, actions: 4, attack: 24, defense: 8, health: 150, range: 2, role: CombatRole.antiArmour),
    // UnitType.mobileFlak: the land twin of the flak cruiser
    UnitSpec(textKey: 'mobileFlak', successor: UnitType.samLauncher, name: 'Mobile Flak', emoji: '🛡️', color: 0xFF455A64, foodCost: 140, upkeep: 4, builtFromSpec: true, actions: 4, attack: 8, defense: 7, health: 110, range: 3, hitsAir: true, strongAgainst: {UnitDomain.air: 2.5}, role: CombatRole.ranged),
    // UnitType.attackHelicopter: the armour hunter of the air (x1.6 against armour by its role)
    // It hunts no submarines: detection works from a patrol, which it does not fly (that is the ASW helicopter).
    UnitSpec(textKey: 'attackHelicopter', radius: 12, airOrders: {AirOrder.attack, AirOrder.scout, AirOrder.relocate}, name: 'Attack Helicopter', emoji: '🚁', color: 0xFF2E7D32, foodCost: 140, upkeep: 4, domain: UnitDomain.air, captures: false, builtFromSpec: true, actions: 6, attack: 16, defense: 5, health: 90, range: 2, vision: 6, role: CombatRole.helicopter),
    // UnitType.submarine (stage 2): the first stealth unit, hidden in the water (signature 2) and a hard counter of the big ships by its role
    UnitSpec(textKey: 'submarine', successor: UnitType.nuclearSubmarine, name: 'Submarine', emoji: '🤿', color: 0xFF263238, foodCost: 160, upkeep: 5, domain: UnitDomain.water, captures: false, builtFromSpec: true, actions: 4, attack: 18, defense: 4, health: 90, range: 2, role: CombatRole.submarine, stealth: Stealth(StealthMedium.submerged, 2)),
    // UnitType.destroyer (stage 2): the submarine hunter (x1.8 against submarines by its role), detects submerged 6 (base)
    UnitSpec(textKey: 'destroyer', name: 'Destroyer', emoji: '🛥️', color: 0xFF0277BD, foodCost: 130, upkeep: 5, domain: UnitDomain.water, captures: false, builtFromSpec: true, actions: 5, attack: 13, defense: 7, health: 110, range: 3, role: CombatRole.escort, detects: {StealthMedium.submerged: 6}),
    // UnitType.stealthFighter
    UnitSpec(textKey: 'stealthFighter', radius: 16, airOrders: {AirOrder.attack, AirOrder.patrol, AirOrder.relocate}, name: 'Stealth Fighter', emoji: '✈️', color: 0xFF37474F, foodCost: 350, upkeep: 8, captures: false, builtFromSpec: true, domain: UnitDomain.air, actions: 8, attack: 22, defense: 8, health: 90, buildingDamage: 3, hitsAir: true, strongAgainst: {UnitDomain.air: 2.2}, role: CombatRole.fighter, stealth: Stealth(StealthMedium.lowObservable, 3)),
    // UnitType.stealthBomber
    UnitSpec(textKey: 'stealthBomber', radius: 18, airOrders: {AirOrder.attack, AirOrder.relocate}, name: 'Stealth Bomber', emoji: '🛫', color: 0xFF37474F, foodCost: 425, upkeep: 9, captures: false, builtFromSpec: true, domain: UnitDomain.air, actions: 7, attack: 18, defense: 4, health: 100, buildingDamage: 5, role: CombatRole.bomber, stealth: Stealth(StealthMedium.lowObservable, 3)),
    // UnitType.specialForces
    UnitSpec(textKey: 'specialForces', name: 'Special Forces', emoji: '🥷', color: 0xFF37474F, foodCost: 210, upkeep: 5, captures: false, builtFromSpec: true, actions: 4, attack: 14, defense: 6, health: 70, buildingDamage: 3, role: CombatRole.infiltrator, stealth: Stealth(StealthMedium.infiltrator, 2)),
    // UnitType.nuclearSubmarine
    UnitSpec(textKey: 'nuclearSubmarine', name: 'Nuclear Submarine', emoji: '🤿', color: 0xFF37474F, foodCost: 480, upkeep: 9, captures: false, builtFromSpec: true, domain: UnitDomain.water, actions: 5, attack: 20, defense: 8, health: 200, range: 3, role: CombatRole.submarine, stealth: Stealth(StealthMedium.submerged, 4)),
    // UnitType.awacs
    UnitSpec(textKey: 'awacs', radius: 14, airOrders: {AirOrder.scout, AirOrder.patrol, AirOrder.relocate}, name: 'AWACS', emoji: '📡', color: 0xFF37474F, foodCost: 160, upkeep: 4, captures: false, domain: UnitDomain.air, actions: 7, health: 70, vision: 14, detects: {StealthMedium.lowObservable: 8}),
    // UnitType.mobileRadar
    UnitSpec(textKey: 'mobileRadar', name: 'Mobile Radar', emoji: '📡', color: 0xFF37474F, foodCost: 80, upkeep: 2, captures: false, actions: 3, defense: 2, health: 60, vision: 9, detects: {StealthMedium.lowObservable: 7}),
    // UnitType.heavyTank (stage 12): the slow heavy tank of the world wars, about two tanks; 34/13/220, not the 34/18/260 of the first draft (D-60: at
    // a defence of 16 or more the 80 % cap makes it immune to the units of its age and it beat every land type of a cost-equal engagement)
    UnitSpec(textKey: 'heavyTank', name: 'Heavy Tank', emoji: '🦏', color: 0xFF33691E, foodCost: 400, upkeep: 7, builtFromSpec: true, successor: UnitType.mainBattleTank, actions: 2, attack: 34, defense: 13, health: 220, role: CombatRole.armour),
    // UnitType.rocketLauncher (stage 12): the Katyusha and the Nebelwerfer, an area bombardment (splash 1)
    UnitSpec(textKey: 'rocketLauncher', name: 'Rocket Launcher', emoji: '🚀', color: 0xFFBF360C, foodCost: 145, upkeep: 4, buildingDamage: 3, captures: false, builtFromSpec: true, actions: 1, attack: 14, defense: 1, health: 60, range: 5, role: CombatRole.siege, splash: 1),
    // UnitType.lightTank (stage 12): the fast raiding tank, 9 actions (D-35), range 2, weak when caught
    UnitSpec(textKey: 'lightTank', name: 'Light Tank', emoji: '🏎️', color: 0xFF558B2F, foodCost: 140, upkeep: 4, builtFromSpec: true, actions: 9, attack: 15, defense: 5, health: 90, range: 2, vision: 3, role: CombatRole.armour),
    // UnitType.mechanizedInfantry (stage 12): the tank escort and all-rounder (D-33)
    UnitSpec(textKey: 'mechanizedInfantry', name: 'Mechanised Infantry', emoji: '🚙', color: 0xFF689F38, foodCost: 150, upkeep: 5, builtFromSpec: true, actions: 4, attack: 15, defense: 9, health: 120, vision: 2, role: CombatRole.armour),
    // UnitType.selfPropelledGun (stage 12): artillery that moves and fires in the same round (D-33)
    UnitSpec(textKey: 'selfPropelledGun', name: 'Self-propelled Gun', emoji: '💥', color: 0xFF4E342E, foodCost: 200, upkeep: 5, buildingDamage: 5, captures: false, builtFromSpec: true, actions: 3, attack: 18, defense: 6, health: 110, range: 5, role: CombatRole.siege),
    // UnitType.marines (stage 12): naval infantry, the assault from the sea (D-33)
    UnitSpec(textKey: 'marines', name: 'Marines', amphibious: true, emoji: '🎖️', color: 0xFF0D47A1, foodCost: 130, upkeep: 3, builtFromSpec: true, actions: 3, attack: 12, defense: 7, health: 100, role: CombatRole.footman),
    // UnitType.carrier (stage 12): the aircraft carrier, a mobile airbase (6.2.9, D-30)
    UnitSpec(textKey: 'carrier', name: 'Aircraft Carrier', emoji: '⛴️', color: 0xFF263238, foodCost: 270, upkeep: 6, domain: UnitDomain.water, captures: false, builtFromSpec: true, actions: 4, attack: 8, defense: 10, health: 240, range: 2, vision: 4, role: CombatRole.warship, hangar: 5),
    // UnitType.legionary
    UnitSpec(textKey: 'legionary', name: 'Legionary', emoji: '🛡️', color: 0xFF795548, foodCost: 75, upkeep: 3, builtFromSpec: true, successor: UnitType.musketeer, actions: 2, attack: 10, defense: 8, health: 100, role: CombatRole.footman),
    // UnitType.warElephant
    UnitSpec(textKey: 'warElephant', successor: UnitType.tank, name: 'War Elephant', emoji: '🐘', color: 0xFF795548, foodCost: 225, upkeep: 5, builtFromSpec: true, actions: 2, attack: 15, defense: 6, health: 170, role: CombatRole.cavalry),
    // UnitType.catapult
    UnitSpec(textKey: 'catapult', name: 'Catapult', emoji: '🪨', color: 0xFF795548, foodCost: 96, upkeep: 3, builtFromSpec: true, successor: UnitType.cannon, actions: 2, attack: 10, defense: 2, health: 70, range: 3, buildingDamage: 4, captures: false, role: CombatRole.siege),
    // UnitType.galley
    UnitSpec(textKey: 'galley', name: 'Galley', emoji: '⛵', color: 0xFF795548, foodCost: 60, upkeep: 2, builtFromSpec: true, successor: UnitType.warship, domain: UnitDomain.water, actions: 4, attack: 8, defense: 4, health: 80, capacity: 3, captures: false, role: CombatRole.warship),
    // UnitType.partisan
    UnitSpec(textKey: 'partisan', name: 'Partisan', emoji: '🌲', color: 0xFF795548, foodCost: 80, upkeep: 2, builtFromSpec: true, actions: 3, attack: 8, defense: 4, health: 60, captures: false, role: CombatRole.infiltrator, stealth: Stealth(StealthMedium.infiltrator, 1)),
    // UnitType.motorizedInfantry
    UnitSpec(textKey: 'motorizedInfantry', name: 'Motorised Infantry', emoji: '🪖', color: 0xFF455A64, foodCost: 168, upkeep: 4, builtFromSpec: true, successor: UnitType.mechanizedInfantry, actions: 4, attack: 14, defense: 7, health: 100, role: CombatRole.footman),
    // UnitType.armouredCar
    UnitSpec(textKey: 'armouredCar', name: 'Armoured Car', emoji: '🚙', color: 0xFF455A64, foodCost: 150, upkeep: 4, builtFromSpec: true, successor: UnitType.lightTank, actions: 5, attack: 12, defense: 6, health: 90, vision: 2, role: CombatRole.armour),
    // UnitType.howitzer
    UnitSpec(textKey: 'howitzer', name: 'Howitzer', emoji: '💥', color: 0xFF455A64, foodCost: 180, upkeep: 5, builtFromSpec: true, successor: UnitType.selfPropelledGun, actions: 1, attack: 20, defense: 2, health: 80, range: 5, buildingDamage: 7, captures: false, role: CombatRole.siege),
    // UnitType.gasArtillery
    UnitSpec(textKey: 'gasArtillery', successor: UnitType.rocketLauncher, name: 'Gas Artillery', emoji: '☣️', color: 0xFF455A64, foodCost: 120, upkeep: 4, builtFromSpec: true, actions: 2, attack: 10, defense: 2, health: 70, range: 3, splash: 1, captures: false, role: CombatRole.gas),
    // UnitType.airship
    UnitSpec(textKey: 'airship', successor: UnitType.bomber, radius: 14, airOrders: {AirOrder.attack, AirOrder.scout, AirOrder.relocate}, name: 'Airship', emoji: '🎈', color: 0xFF455A64, foodCost: 136, upkeep: 4, builtFromSpec: true, actions: 3, attack: 6, defense: 1, health: 90, domain: UnitDomain.air, buildingDamage: 2, vision: 6, captures: false, role: CombatRole.bomber),
    // UnitType.reconDrone
    UnitSpec(textKey: 'reconDrone', radius: 20, airOrders: {AirOrder.scout, AirOrder.relocate}, name: 'Recon Drone', emoji: '🛰️', color: 0xFF546E7A, foodCost: 45, upkeep: 1, captures: false, domain: UnitDomain.air, actions: 8, health: 30, vision: 8, stealth: Stealth(StealthMedium.lowObservable, 1)),
    // UnitType.combatDrone
    UnitSpec(textKey: 'combatDrone', radius: 16, airOrders: {AirOrder.attack, AirOrder.scout, AirOrder.relocate}, name: 'Combat Drone', emoji: '🛩️', color: 0xFF546E7A, foodCost: 65, upkeep: 1, captures: false, builtFromSpec: true, domain: UnitDomain.air, actions: 8, attack: 15, defense: 2, health: 40, role: CombatRole.drone, stealth: Stealth(StealthMedium.lowObservable, 1)),
    // UnitType.seaDrone
    UnitSpec(textKey: 'seaDrone', name: 'Sea Drone', emoji: '🚤', color: 0xFF455A64, foodCost: 120, upkeep: 1, captures: false, builtFromSpec: true, domain: UnitDomain.water, actions: 6, attack: 10, defense: 4, health: 60, range: 2, role: CombatRole.warship),
    // UnitType.unmannedSubmarine
    UnitSpec(textKey: 'unmannedSubmarine', name: 'Unmanned Submarine', emoji: '🤿', color: 0xFF455A64, foodCost: 160, upkeep: 1, captures: false, builtFromSpec: true, domain: UnitDomain.water, actions: 5, attack: 12, defense: 3, health: 50, range: 2, role: CombatRole.submarine, stealth: Stealth(StealthMedium.submerged, 3)),
    // UnitType.droneSwarm
    UnitSpec(textKey: 'droneSwarm', radius: 14, airOrders: {AirOrder.attack, AirOrder.relocate}, name: 'Drone Swarm', emoji: '🛩️', color: 0xFF455A64, foodCost: 100, upkeep: 1, captures: false, builtFromSpec: true, domain: UnitDomain.air, actions: 7, attack: 9, defense: 1, health: 40, role: CombatRole.drone, splash: 1),
    UnitSpec(textKey: 'v2Rocket', successor: UnitType.ballisticMissile, name: 'V2 Rocket', emoji: '🚀', color: 0xFF495363, foodCost: 600, upkeep: 1,
      domain: UnitDomain.air, captures: false, builtFromSpec: true, actions: 1,
      attack: 45, health: 1, buildingDamage: 8, range: 14, role: CombatRole.missile,
      expendable: true, missileClass: MissileClass.ballistic),
    UnitSpec(textKey: 'cruiseMissile', name: 'Cruise Missile', emoji: '🚀', color: 0xFF495363, foodCost: 400, upkeep: 1,
      domain: UnitDomain.air, captures: false, builtFromSpec: true, actions: 1,
      attack: 40, health: 1, buildingDamage: 8, range: 12, role: CombatRole.missile,
      expendable: true, missileClass: MissileClass.cruise),
    UnitSpec(textKey: 'ballisticMissile', name: 'Ballistic Missile', emoji: '🚀', color: 0xFF495363, foodCost: 800, upkeep: 1,
      domain: UnitDomain.air, captures: false, builtFromSpec: true, actions: 1,
      attack: 70, health: 1, buildingDamage: 12, range: 25, role: CombatRole.missile,
      expendable: true, missileClass: MissileClass.ballistic),
    UnitSpec(textKey: 'jetFighter', radius: 18, airOrders: {AirOrder.attack, AirOrder.patrol, AirOrder.relocate}, name: 'Jet Fighter', emoji: '✈️', color: 0xFF1565C0, foodCost: 224, upkeep: 5, builtFromSpec: true, successor: UnitType.stealthFighter, domain: UnitDomain.air, actions: 9, attack: 20, defense: 6, health: 90, hitsAir: true, strongAgainst: {UnitDomain.air: 2.0}, role: CombatRole.fighter),
    UnitSpec(textKey: 'jetBomber', radius: 16, airOrders: {AirOrder.attack, AirOrder.relocate}, name: 'Jet Bomber', emoji: '🛫', color: 0xFF37474F, foodCost: 255, upkeep: 6, builtFromSpec: true, successor: UnitType.stealthBomber, domain: UnitDomain.air, actions: 8, attack: 16, defense: 4, health: 100, buildingDamage: 5, strongAgainst: {UnitDomain.water: 1.5}, role: CombatRole.bomber),
    UnitSpec(textKey: 'heavyBomber', radius: 12, airOrders: {AirOrder.attack, AirOrder.relocate}, name: 'Heavy Bomber', emoji: '🛬', color: 0xFF263238, foodCost: 289, upkeep: 7, builtFromSpec: true, domain: UnitDomain.air, actions: 5, attack: 14, defense: 4, health: 140, buildingDamage: 8, strongAgainst: {UnitDomain.land: 1.2}, role: CombatRole.bomber),
    UnitSpec(textKey: 'strikeFighter', successor: UnitType.stealthFighter, radius: 16, airOrders: {AirOrder.attack, AirOrder.relocate}, name: 'Strike Fighter', emoji: '🛩️', color: 0xFF0D47A1, foodCost: 238, upkeep: 6, builtFromSpec: true, domain: UnitDomain.air, actions: 8, attack: 17, defense: 5, health: 90, buildingDamage: 3, strongAgainst: {UnitDomain.land: 1.2}, role: CombatRole.bomber),
    UnitSpec(textKey: 'aswHelicopter', radius: 12, airOrders: {AirOrder.attack, AirOrder.scout, AirOrder.patrol, AirOrder.relocate}, name: 'ASW Helicopter', emoji: '🚁', color: 0xFF2E7D32, foodCost: 126, upkeep: 4, builtFromSpec: true, domain: UnitDomain.air, actions: 6, attack: 10, defense: 4, health: 80, range: 2, vision: 5, role: CombatRole.escort, detects: {StealthMedium.submerged: 4}),
    UnitSpec(textKey: 'transportHelicopter', radius: 12, airOrders: {AirOrder.scout, AirOrder.airlift, AirOrder.relocate}, name: 'Transport Helicopter', emoji: '🚁', color: 0xFF558B2F, foodCost: 180, upkeep: 5, domain: UnitDomain.air, capacity: 2, actions: 6, defense: 3, health: 70, vision: 4),
    // UnitType.spy
    UnitSpec(textKey: 'spy', name: 'Spy', emoji: '🕵️', color: 0xFF37474F, foodCost: 60, upkeep: 1, captures: false, actions: 3, health: 50, vision: 6, role: CombatRole.infiltrator, stealth: Stealth(StealthMedium.infiltrator, 2)),
    UnitSpec(textKey: 'nuclearWarhead', name: 'Nuclear Warhead', emoji: '☢️', color: 0xFF495363, foodCost: 4000,
      domain: UnitDomain.air, captures: false, builtFromSpec: true, actions: 1,
      health: 1, range: 25, role: CombatRole.missile, expendable: true, nuclearBlast: true, splash: 2),
    UnitSpec(textKey: 'icbm', name: 'ICBM', emoji: '🚀', color: 0xFF495363, foodCost: 1600,
      domain: UnitDomain.air, captures: false, builtFromSpec: true, actions: 1,
      attack: 90, health: 1, buildingDamage: 16, range: 50, role: CombatRole.missile,
      expendable: true, missileClass: MissileClass.ballistic),
    UnitSpec(textKey: 'missileSubmarine', name: 'Missile Submarine', emoji: '🤿', color: 0xFF37474F, foodCost: 640, upkeep: 9,
      domain: UnitDomain.water, captures: false, builtFromSpec: true, actions: 3,
      attack: 26, defense: 8, health: 135, buildingDamage: 6, range: 12, role: CombatRole.submarine,
      stealth: Stealth(StealthMedium.submerged, 4), missileClass: MissileClass.cruise),
    UnitSpec(textKey: 'mainBattleTank', name: 'Main Battle Tank', emoji: '🛡️', color: 0xFF33691E, foodCost: 480,
        upkeep: 8, builtFromSpec: true, actions: 3, attack: 36, defense: 13, health: 240,
        range: 2, role: CombatRole.armour),
    UnitSpec(textKey: 'samLauncher', name: 'SAM Launcher', emoji: '🚀', color: 0xFF455A64, foodCost: 210,
        upkeep: 5, builtFromSpec: true, actions: 3, attack: 14, defense: 5, health: 90,
        range: 6, hitsAir: true, strongAgainst: {UnitDomain.air: 2.5, UnitDomain.land: 0.5},
        role: CombatRole.ranged),
  ];
}
