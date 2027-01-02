/// What the rules articles of the encyclopedia say in numbers, and what they
/// link to. Pure reading of the rules' constants: a balance change shows up in
/// the articles by itself. The few numbers the rules write as literals are
/// held here once; `codex_rules_test.dart` proves each against the rule.
library;

import '../../rules/air/air_bases.dart';
import '../../rules/build_rules.dart';
import '../../rules/capital_rules.dart';
import '../../rules/surrender_rules.dart';
import '../../rules/city_area.dart';
import '../../rules/city_fall.dart';
import '../../rules/city_growth.dart';
import '../../rules/claim_balance.dart';
import '../../rules/diplomacy_deals.dart';
import '../../rules/diplomacy_rules.dart';
import '../../rules/engineering_rules.dart';
import '../../rules/era_rules.dart';
import '../../rules/espionage_rules.dart';
import '../../rules/event_rules.dart';
import '../../rules/fog_of_war.dart';
import '../../rules/garrison_rules.dart';
import '../../rules/heal_zones.dart';
import '../../rules/healing_rules.dart';
import '../../rules/laser_defence_rules.dart';
import '../../rules/mastery_rules.dart';
import '../../rules/stealth_rules.dart';
import '../../rules/strike_rules.dart';
import '../../rules/terrain_events.dart';
import '../../rules/tower_balance.dart';
import '../../rules/trade_rules.dart';
import '../../rules/upkeep_rules.dart';
import '../../rules/veteran_rules.dart';
import '../buildings/barracks.dart';
import '../buildings/building.dart';
import '../buildings/city_center.dart';
import '../buildings/defensive_tower.dart';
import '../buildings/flak_tower.dart';
import '../buildings/fortress.dart';
import '../buildings/missile_silo.dart';
import '../buildings/wall.dart';
import '../combat/combat_role.dart';
import '../combat/combat_system.dart';
import '../combat/counter_table.dart';
import '../game/diplomacy.dart';
import '../game/game_state.dart';
import '../game/game_events.dart';
import '../map/position.dart';
import '../research/technology.dart';
import '../units/detectors.dart';
import '../units/stealth.dart';
import '../units/unit.dart';
import '../units/unit_spec.dart';
import '../same_sort.dart';
import 'counter_types.dart';
import 'units.dart';

/// The articles of the rules tab, in the order of its list.
enum RuleArticle {
  turns,
  cities,
  capital,
  borders,
  combat,
  counterTypes,
  veterans,
  eras,
  diplomacy,
  events,
  fog,
  seaair,
  missiles,
  victory,
}

/// What an article leads to.
class RuleLinks {
  final List<UnitType> units;
  final List<BuildingType> buildings;

  /// Ids of technologies of the standard tree.
  final List<String> techs;
  final List<RuleArticle> related;

  const RuleLinks({
    this.units = const [],
    this.buildings = const [],
    this.techs = const [],
    this.related = const [],
  });
}

/// One strike of [attacker] on [defender] that pays off.
class RuleMatchup {
  final UnitType attacker, defender;

  /// The factor of the counter table.
  final double factor;

  const RuleMatchup(this.attacker, this.defender, this.factor);
}

class RuleRank {
  final UnitRank rank;
  final int xp;
  final int attackPercent;
  final int defencePoints;

  const RuleRank(this.rank, this.xp, this.attackPercent, this.defencePoints);
}

/// The defence bonus of the garrison of a level-1 [building].
class RuleGarrison {
  final BuildingType building;
  final int bonus;

  /// How many units it covers at level 1.
  final int room;

  const RuleGarrison(this.building, this.bonus, this.room);
}

/// The first level of a rank of city.
class RuleCityStage {
  final int level;
  final int radius;
  final int people;

  const RuleCityStage(this.level, this.radius, this.people);
}

/// How far a building claims land ([radius] null: it depends on the level of the
/// city, see the cities article).
class RuleClaim {
  final BuildingType building;
  final int radius;

  /// The levels at which the radius grows by one.
  final List<int> growsAt;

  const RuleClaim(this.building, this.radius, [this.growsAt = const []]);
}

class RuleEra {
  final EraInfo era;

  /// The technology that must be known to leave it (null: the last one).
  final Technology? keyTech;

  const RuleEra(this.era, this.keyTech);
}

class RuleEvent {
  final EventKind kind;
  final int firstRound;

  const RuleEvent(this.kind, this.firstRound);
}

class RuleDetector {
  final BuildingType building;
  final StealthMedium medium;
  final int range;

  const RuleDetector(this.building, this.medium, this.range);
}

class RuleCarrier {
  final UnitType unit;
  final int places;

  const RuleCarrier(this.unit, this.places);
}

class RuleMissile {
  final UnitType unit;
  final int range;

  const RuleMissile(this.unit, this.range);
}

/// What naming a capital costs in an era (1 to 6): this much of each of wood, stone and iron.
class RuleCapitalPrice {
  final int era;
  final int amount;

  const RuleCapitalPrice(this.era, this.amount);
}

abstract final class RuleCodex {
  // ---- numbers the rules write as literals (proven by the test) -------------

  /// Damage one point of defence takes away, in percent.
  static const int defencePercent = 5;

  /// Health a unit and a building keep after a nuclear blast, in percent.
  static const int blastUnitHealth = 10, blastBuildingHealth = 20;

  /// Levels at which a tower fires one more shot: 8, 15, ...
  static const int towerShotEvery = 7;

  static int _percent(double share) => (share * 100).round();

  static int get _towerShotFrom => 1 + towerShotEvery;

  // ---- structured facts -----------------------------------------------------

  static DefensiveTower _tower(int level) => DefensiveTower(
      id: 'codex', position: const Position(x: 0, y: 0), level: level, baseAttackValue: TowerBalance.baseAttack, ownerID: '');

  /// How many shots a tower of [level] fires per round.
  static int towerShots(int level) => _tower(level).shots;

  /// Good strikes worth knowing, straight from the counter table.
  static List<RuleMatchup> get matchups => [
        for (final (a, d) in const [
          (UnitType.pikeman, UnitType.knight),
          (UnitType.knight, UnitType.cannon),
          (UnitType.antiTankGun, UnitType.tank),
          (UnitType.destroyer, UnitType.submarine),
        ])
          _matchup(a, d),
        // Melee against shooters, one for each type that wins it.
        for (final e in CounterCodex.meleeAgainstShooters)
          _matchup(UnitProfile.exampleOf(e.role)!, UnitProfile.exampleOf(CounterCodex.shooters)!),
      ];

  static RuleMatchup _matchup(UnitType a, UnitType d) =>
      RuleMatchup(a, d, CounterTable.matchup(UnitSpecs.of(a), UnitSpecs.of(d)));

  static List<RuleRank> get ranks => [
        for (final r in UnitRank.values)
          RuleRank(r, VeteranRules.xpFor(r), _percent(VeteranRules.attackFactorOfRank(r) - 1), VeteranRules.defencePointsOfRank(r)),
      ];

  static List<RuleGarrison> get garrisons {
    const at = Position(x: 0, y: 0);
    final buildings = <Building>[
      _tower(1),
      Fortress(id: 'codex', position: at, ownerID: ''),
      FlakTower(id: 'codex', position: at, ownerID: ''),
      CityCenter(id: 'codex', position: at, unitCosts: const {}, ownerID: ''),
      Barracks(id: 'codex', position: at, ownerID: ''),
      Wall(id: 'codex', position: at, level: 1, ownerID: ''),
    ];
    return [
      for (final b in buildings) RuleGarrison(b.type, GarrisonRules.of(b).$1, GarrisonRules.of(b).$2),
    ];
  }

  /// The first level of a village, a town, a city and a capital.
  static List<RuleCityStage> get cityStages => [
        for (final level in [1, 3, 5, CityArea.capitalLevel])
          RuleCityStage(level, CityGrowth.radiusFor(level), CityArea.peopleNeededFor(level)),
      ];

  static List<RuleClaim> get claims => const [
        RuleClaim(BuildingType.fortress, ClaimBalance.fortressRadius),
        RuleClaim(BuildingType.defensiveTower, ClaimBalance.towerRadius, ClaimBalance.towerGrowthLevels),
        RuleClaim(BuildingType.harbour, ClaimBalance.harbourRadius),
        RuleClaim(BuildingType.farm, ClaimBalance.outpostRadius, ClaimBalance.outpostGrowthLevels),
        RuleClaim(BuildingType.lumberCamp, ClaimBalance.outpostRadius, ClaimBalance.outpostGrowthLevels),
        RuleClaim(BuildingType.mine, ClaimBalance.outpostRadius, ClaimBalance.outpostGrowthLevels),
      ];

  static List<RuleEra> get eras => [
        for (final era in EraRules.eras)
          RuleEra(era, switch (EraRules.keyTechs[era.number]) {
            final id? => TechTree.standard.byId(id),
            null => null,
          }),
      ];

  static List<RuleEvent> get events => [
        for (final k in EventKind.values)
          RuleEvent(k, EventRules.firstRoundOf(k)),
      ];

  static List<RuleDetector> get detectors => [
        for (final e in Detectors.buildings.entries)
          for (final m in e.value.entries) RuleDetector(e.key, m.key, m.value),
      ];

  /// Every unit that carries land units.
  static List<RuleCarrier> get transports => [
        for (final t in UnitType.values)
          if (UnitSpecs.of(t).capacity > 0) RuleCarrier(t, UnitSpecs.of(t).capacity),
      ];

  /// The missiles a silo builds, by range.
  static List<RuleMissile> get missiles => [
        for (final t in MissileSilo(id: 'codex', position: const Position(x: 0, y: 0), ownerID: '').trainableUnits)
          RuleMissile(t, UnitSpecs.of(t).range),
      ]..sortSame((a, b) => a.range - b.range);

  /// The price of a new capital, era by era.
  static List<RuleCapitalPrice> get capitalPrices => [
        for (var i = 0; i < CapitalRules.priceByEra.length; i++) RuleCapitalPrice(i + 1, CapitalRules.priceByEra[i]),
      ];

  /// A factor above and one below 1 from the table, to explain what they mean.
  static Map<String, Object> get _factorExamples {
    final more = CounterTable.factor(CombatRole.footman, CombatRole.ranged);
    final less = CounterTable.factor(CombatRole.footman, CombatRole.machineGun);
    return {
      'more': more,
      'morePercent': _percent(more - 1),
      'less': less,
      'lessPercent': _percent(1 - less),
    };
  }

  // ---- links ----------------------------------------------------------------

  static RuleLinks links(RuleArticle article) => switch (article) {
        RuleArticle.turns => const RuleLinks(
            units: [UnitType.farmer, UnitType.lumberjack, UnitType.miner],
            buildings: [BuildingType.farm, BuildingType.lumberCamp, BuildingType.mine],
            techs: ['exoskeletons'],
            related: [RuleArticle.cities, RuleArticle.events],
          ),
        RuleArticle.cities => const RuleLinks(
            units: [UnitType.settler],
            buildings: [
              BuildingType.cityCenter,
              BuildingType.housing,
              BuildingType.farm,
              BuildingType.university,
            ],
            related: [RuleArticle.capital, RuleArticle.borders, RuleArticle.combat],
          ),
        RuleArticle.capital => const RuleLinks(
            units: [UnitType.settler],
            buildings: [BuildingType.cityCenter, BuildingType.library],
            related: [RuleArticle.cities, RuleArticle.victory, RuleArticle.diplomacy],
          ),
        RuleArticle.borders => const RuleLinks(
            buildings: [
              BuildingType.cityCenter,
              BuildingType.defensiveTower,
              BuildingType.fortress,
              BuildingType.harbour,
            ],
            related: [RuleArticle.diplomacy, RuleArticle.fog, RuleArticle.cities],
          ),
        RuleArticle.combat => const RuleLinks(
            units: [UnitType.pikeman, UnitType.knight, UnitType.antiTankGun, UnitType.destroyer],
            buildings: [BuildingType.wall, BuildingType.defensiveTower, BuildingType.flakTower],
            related: [RuleArticle.veterans, RuleArticle.cities, RuleArticle.seaair],
          ),
        RuleArticle.counterTypes => const RuleLinks(related: [RuleArticle.combat]),
        RuleArticle.veterans => const RuleLinks(
            buildings: [BuildingType.barracks],
            related: [RuleArticle.combat, RuleArticle.eras],
          ),
        RuleArticle.eras => RuleLinks(
            buildings: const [BuildingType.library, BuildingType.university],
            techs: [for (final e in eras) if (e.keyTech != null) e.keyTech!.id],
            related: const [RuleArticle.diplomacy, RuleArticle.victory],
          ),
        RuleArticle.diplomacy => const RuleLinks(
            units: [UnitType.spy],
            buildings: [BuildingType.market, BuildingType.library],
            techs: ['trade', 'counter_intelligence'],
            related: [RuleArticle.borders, RuleArticle.eras, RuleArticle.victory],
          ),
        RuleArticle.events => const RuleLinks(
            units: [UnitType.commander],
            buildings: [BuildingType.granary, BuildingType.dam, BuildingType.housing, BuildingType.market],
            techs: ['medicine', 'hydraulics', 'firewalls'],
            related: [RuleArticle.cities, RuleArticle.fog],
          ),
        RuleArticle.fog => const RuleLinks(
            units: [UnitType.spy, UnitType.submarine, UnitType.destroyer, UnitType.mobileRadar],
            buildings: [
              BuildingType.cityCenter,
              BuildingType.harbour,
              BuildingType.lighthouse,
              BuildingType.airfield,
              BuildingType.flakTower,
              BuildingType.spaceCentre,
            ],
            techs: ['agi_1'],
            related: [RuleArticle.borders, RuleArticle.combat],
          ),
        RuleArticle.seaair => const RuleLinks(
            units: [UnitType.galley, UnitType.carrier, UnitType.fighter, UnitType.bomber, UnitType.transportPlane],
            buildings: [BuildingType.harbour, BuildingType.airfield, BuildingType.flakTower],
            techs: ['seafaring', 'flight'],
            related: [RuleArticle.combat, RuleArticle.fog],
          ),
        RuleArticle.missiles => RuleLinks(
            units: [for (final m in missiles) m.unit, UnitType.missileSubmarine],
            buildings: const [
              BuildingType.missileSilo,
              BuildingType.missileDefence,
              BuildingType.laserDefence,
              BuildingType.manhattanProject,
            ],
            techs: const ['liquid_rockets', 'nuclear_weapons', 'missile_defence'],
            related: const [RuleArticle.combat, RuleArticle.diplomacy],
          ),
        RuleArticle.victory => const RuleLinks(
            buildings: [BuildingType.cityCenter, BuildingType.barracks],
            techs: ['agi_1', 'agi_2'],
            related: [RuleArticle.diplomacy, RuleArticle.cities, RuleArticle.capital],
          ),
      };

  // ---- placeholders ----------------------------------------------------------

  /// The values the sentences of [article] put in their {{placeholders}}.
  static Map<String, Object> numbers(RuleArticle article) => switch (article) {
        RuleArticle.turns => {
            'starve': _percent(UpkeepRules.starvationShare),
            'starveMin': UpkeepRules.starvationMinimum,
            'heal': _percent(HealingRules.healFraction),
            'coreShare': _percent(HealZone.core.share),
            'landShare': _percent(HealZone.ownLand.share),
            'rate': TradeRules.rate,
          },
        RuleArticle.cities => {
            'perLevel': CityArea.peoplePerCityLevel,
            'perHouse': CityArea.peoplePerHousingLevel,
            'capital': CityArea.capitalLevel,
            'reach': CityArea.countrysideReach,
            'bonus': _percent(CityArea.countrysideBonusPerLevel),
            'bonusCap': _percent(CityArea.countrysideBonusCap),
            'universityLevel': 3,
            'landmarkLevel': 5,
            'captured': CityFall.levelAfter(10),
            'capturedFrom': 10,
          },
        RuleArticle.capital => {
            'level': CityArea.capitalLevel,
            'rounds': CapitalRules.claimRounds,
            'hold': CapitalRules.holdRounds,
            'pause': CityArea.moveCapitalPause,
          },
        RuleArticle.borders => {
            'reach': CityArea.countrysideReach,
            'tensionReach': DiplomacyRules.tensionReach,
            'tensionTroops': DiplomacyRules.borderTroops,
          },
        RuleArticle.combat => {
            'step': defencePercent,
            'cap': _percent(GarrisonRules.maxReduction),
            'matchupCap': CounterTable.maxMatchup,
            'splash': _percent(CombatSystem.splashShare),
            'gap': EraRules.gapDefencePerEra,
            'gapMax': EraRules.gapDefenceMax,
            'breach': _percent(TowerBalance.breachShare),
            'towerRange': _tower(1).attackRange,
            'flakRange': FlakTower.baseRange,
            'shotFrom': _towerShotFrom,
            'shotNext': _towerShotFrom + towerShotEvery,
            'captureShare': _percent(TowerBalance.captureHealthShare),
          },
        RuleArticle.counterTypes => _factorExamples,
        RuleArticle.veterans => {
            'hit': VeteranRules.hitXp,
            'kill': VeteranRules.killXp,
            'guard': VeteranRules.guardXp,
            'guardLimit': VeteranRules.guardLimit,
            'veteran': VeteranRules.veteranXp,
            'elite': VeteranRules.eliteXp,
          },
        RuleArticle.eras => {
            'progress': _percent(TechTree.eraProgress),
            'eras': EraRules.eras.length,
            'libraries': BuildRules.maxPerPlayer[BuildingType.library]!,
            'rival': _percent(EraRules.rivalShare),
            'ally': _percent(EraRules.allyShare),
            'minTurns': EraRules.minTurns,
            'level': _percent(MasteryRules.perLevel),
            'perEra': MasteryRules.levelsPerEra,
            'tailFrom': MasteryRules.mainLevels,
            'tail': _percent(MasteryRules.perTailLevel),
            'maxLevel': MasteryRules.maxLevel,
            'attackCap': _percent(MasteryRules.attackCap),
            'lastGift': EraRules.romanOf(MasteryRules.giftEras),
            'resale': EraRules.resaleBan,
          },
        RuleArticle.diplomacy => {
            'pact': Diplomacy.pactRounds,
            'alliance': Diplomacy.allianceRounds,
            'members': Diplomacy.maxAlliance,
            'lock': Diplomacy.peaceLockRounds,
            'min': DealRules.minRounds,
            'max': DealRules.maxRounds,
            'passage': DealRules.passageRounds,
            'warning': DealRules.passageWarning,
            'rate': TradeRules.rate,
            'spyReach': EspionageRules.reach,
            'humanWindow': EraRules.humanWindow,
          },
        RuleArticle.events => {
            'foresight': EventRules.foresight,
            'droughtRounds': EventRules.droughtRounds,
            'droughtLoss': 100 - EventRules.droughtValue,
            'mildRounds': EventRules.mildDroughtRounds,
            'mildLoss': 100 - EventRules.mildDroughtValue,
            'spoil': EventRules.spoilPercent,
            'keepRounds': EventRules.spoilKeepRounds,
            'fullFrom': EventRules.fullFromRound,
            'era': EraRules.romanOf(EraRules.remediesEra),
            'harvest': EventRules.harvestValue - 100,
            'harvestRounds': EventRules.harvestRounds,
            'plagueReach': EventRules.plagueRadius,
            'plague': EventRules.plagueLoss,
            'plagueMedicine': EventRules.plagueLossMedicine,
            'plagueModern': EventRules.plagueLossModern,
            'plagueRounds': EventRules.plagueRounds,
            'floodLoss': TerrainEvents.unitLoss,
            'floodBuildingLoss': TerrainEvents.buildingLoss,
            'dam': TerrainEvents.damReach,
            'mud': _percent(TerrainEvents.mudFactor - 1),
            'mudRounds': TerrainEvents.mudRounds,
            'fogRounds': TerrainEvents.fogRounds,
            'fogSight': TerrainEvents.fogSight,
            'swordRounds': EventRules.swordRounds,
            'swordReach': EventRules.swordRadius,
            'swordFactor': EventRules.swordFactor.round(),
            'rogueRounds': EventRules.rogueAiRounds,
            'rogueLoss': EventRules.rogueAiResearchLoss,
            'meteorWarning': TerrainEvents.strikeWarning,
            'meteorUnit': TerrainEvents.strikeUnitLoss,
            'meteorBuilding': TerrainEvents.strikeBuildingLoss,
            'iron': TerrainEvents.craterIron,
            'rare': EventRules.spacing(EventFrequency.rare),
            'normal': EventRules.spacing(EventFrequency.normal),
            'wild': EventRules.spacing(EventFrequency.wild),
          },
        RuleArticle.fog => {
            'sight': Vision.sight,
            'fogSight': TerrainEvents.fogSight,
            'strike': _percent(StealthRules.stealthStrikeFactor - 1),
            'exposed': StealthRules.exposeRounds,
          },
        RuleArticle.seaair => {
            'seats': AirBases.airfieldSeats,
            'hangar': UnitSpecs.of(UnitType.carrier).hangar,
            'mine': EngineeringRules.mineDamage,
          },
        RuleArticle.missiles => {
            'perCity': MissileSilo.perCity,
            'capacity': MissileSilo.missileCapacity,
            'defenceRadius': StrikeRules.defenceRadius,
            'batteries': StrikeRules.maxBatteries,
            'cruise': _percent(1 - StrikeRules.cruiseFactor),
            'ballistic': _percent(1 - StrikeRules.ballisticFactor),
            'flak': _percent(1 - StrikeRules.flakFactor),
            'laserRadius': LaserDefenceRules.radius,
            'laserCruise': _percent(1 - LaserDefenceRules.cruiseFactor),
            'laserBallistic': _percent(1 - LaserDefenceRules.ballisticFactor),
            'laserDrone': _percent(1 - LaserDefenceRules.droneFactor),
            'blast': UnitSpecs.of(UnitType.nuclearWarhead).splash,
            'blastUnit': blastUnitHealth,
            'blastBuilding': blastBuildingHealth,
          },
        RuleArticle.victory => {
          'homeless': GameState.homelessLimit,
          'rounds': CapitalRules.claimRounds,
          'first': SurrenderRules.firstRound,
        },
      };
}
