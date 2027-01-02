/// What the unit pages of the encyclopedia show beyond the spec of a unit:
/// small view-models, read from the game's own tables and objects.
library;

import '../../rules/stealth_rules.dart';
import '../../rules/espionage_rules.dart';
import '../../rules/fog_of_war.dart';
import '../../rules/unit_upgrade_rules.dart';
import '../buildings/airfield.dart';
import '../buildings/barracks.dart';
import '../buildings/building.dart';
import '../buildings/building_abilities.dart';
import '../buildings/city_center.dart';
import '../buildings/fortress.dart';
import '../buildings/harbour.dart';
import '../buildings/missile_silo.dart';
import '../combat/combat_role.dart';
import '../combat/combat_system.dart';
import '../combat/unit_counter_info.dart';
import '../map/position.dart';
import '../resource/resource.dart';
import '../units/civilian/unit_base_classes.dart';
import '../units/stealth.dart';
import '../units/unit.dart';
import '../units/unit_abilities.dart';
import '../units/unit_factory.dart';
import '../units/unit_spec.dart';
import 'counter_types.dart';
import 'unit_catalog.dart';

/// One building that trains a unit: the first level that does, and the price
/// there, before any research discount.
class UnitTraining {
  final BuildingType building;
  final int level;
  final Map<ResourceType, int> cost;

  const UnitTraining(this.building, this.level, this.cost);
}

/// A line of the matchup lists: a role or a whole domain, and the factor on
/// the damage of one strike.
class UnitMatchup {
  final CombatRole? role;
  final UnitDomain? domain;
  final double factor;

  /// A unit of [role], to stand for it (null for a domain).
  final UnitType? example;

  /// The units it is about, where not about a type or a domain.
  final List<UnitType> only;

  const UnitMatchup({this.role, this.domain, required this.factor, this.example, this.only = const []});
}

/// What a unit can do besides fighting with its numbers. [UnitNote.value] is
/// the number of the ones that have one.
enum UnitAbility {
  /// The tiles within which it finds a stealth aircraft (less than its detection range: the target hides).
  findsStealth,
  foundsCity,
  laysMines,
  clearsMines,

  /// Value: tiles from a foreign city centre.
  stealsTechnology,
  buildsDams,

  /// Value: the factor on the damage against buildings.
  wrecksBuildings,
  cannotHarmBuildings,
  capturesBuildings,
  cannotCapture,
  hitsAir,

  /// Value: the radius; the others take [CombatSystem.splashShare].
  areaAttack,

  /// Value: the radius.
  nuclearBlast,
  needsManhattanProject,

  /// Value: the missiles one silo holds.
  usedUp,
  cruiseMissile,
  ballisticMissile,
  hidden,
  crossesBorders,

  /// Values: the base range of detection.
  detectsSubmarines,
  detectsStealthAircraft,
  detectsInfiltrators,

  /// Value: land units it carries.
  carries,

  /// Value: tiles from the transport a passenger may step off.
  dropsFar,
  landsReady,
  swims,
  needsRunway,

  /// Value: aircraft it bases.
  airbase,
}

class UnitNote {
  final UnitAbility ability;
  final int value;

  const UnitNote(this.ability, [this.value = 0]);
}

/// Everything the page of one unit shows. Values are the base ones: research
/// and mastery raise them in a game.
class UnitProfile {
  final UnitType type;
  final int health;
  final int actions;
  final int upkeep;

  /// Null for a unit without a weapon.
  final int? attack;
  final int? defence;
  final int? range;

  /// Tiles it sees, null where it sees as far as everything does.
  final int? sight;

  /// Where it is trained.
  final List<UnitTraining> trainers;

  final List<UnitMatchup> strongAgainst;
  final List<UnitMatchup> weakAgainst;

  /// The roles that strike this unit harder than normal.
  final List<UnitMatchup> counteredBy;

  /// The upgrade line this unit stands in, oldest first (itself alone: none).
  final List<UnitType> upgradeLine;

  /// What upgrading to the next of [upgradeLine] costs (empty: there is none).
  final Map<ResourceType, int> upgradeCost;

  final List<UnitNote> notes;

  /// What it can build itself.
  final List<BuildingType> builds;

  /// What it collects per action.
  final Map<ResourceType, int> gathers;

  const UnitProfile({
    required this.type,
    required this.health,
    required this.actions,
    required this.upkeep,
    this.attack,
    this.defence,
    this.range,
    this.sight,
    this.trainers = const [],
    this.strongAgainst = const [],
    this.weakAgainst = const [],
    this.counteredBy = const [],
    this.upgradeLine = const [],
    this.upgradeCost = const {},
    this.notes = const [],
    this.builds = const [],
    this.gathers = const {},
  });

  /// What can be upgraded to this unit.
  List<UnitType> get predecessors => predecessorsOf(type);

  /// The unit after this one in its line.
  UnitType? get successor => UnitSpecs.of(type).successor;

  static final Map<UnitType, UnitProfile> _cache = {};

  /// The profile of [type], worked out once. It makes one unit of the type,
  /// which draws an id, so it is not asked for in a loop.
  static UnitProfile of(UnitType type) => _cache[type] ??= _read(type);

  static UnitProfile _read(UnitType type) {
    final spec = UnitSpecs.of(type);
    final unit = UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: '');
    final combat = unit.combatCapability;
    final armed = combat != null && combat.attackValue > 0;
    final next = spec.successor;
    final counter = UnitCounterInfo.of(spec);
    return UnitProfile(
      type: type,
      health: combat?.maxHealth ?? (unit as CivilianUnit).maxHealth,
      actions: unit.maxActions,
      upkeep: spec.upkeep,
      attack: armed ? combat.attackValue : null,
      defence: combat != null && !spec.expendable ? combat.defenseValue : null,
      range: armed || spec.nuclearBlast ? combat!.attackRange : null,
      sight: spec.vision > 0 ? Vision.sight + spec.vision : null,
      trainers: trainersOf(type),
      strongAgainst: counter == null ? const [] : _matchups(counter.strongAgainst, spec, strong: true),
      weakAgainst: counter == null ? const [] : _matchups(counter.weakAgainst, spec, strong: false),
      counteredBy: counter == null
          ? const []
          : [
              for (final l in CounterCodex.of(spec.role)?.hitHarderBy ?? const <CounterLine>[])
                UnitMatchup(role: l.role, factor: l.factor, example: exampleOf(l.role)),
              // Units that hit harder by a factor of their own.
              for (final g in CounterCodex.unitsHarder(spec.role, [type]))
                UnitMatchup(factor: g.factor, only: g.units),
            ],
      upgradeLine: upgradeLineOf(type),
      upgradeCost: next == null ? const {} : _asPriced(UnitUpgradeRules.price(type, next)),
      notes: _notes(unit, armed),
      builds: unit.buildingCapability?.buildableTypes ?? const [],
      gathers: unit.harvestingCapability?.harvestEfficiency ?? const {},
    );
  }

  /// [cost] in the order the buildings write their prices: food first.
  static Map<ResourceType, int> _asPriced(Map<ResourceType, int> cost) => {
        for (final r in const [ResourceType.food, ResourceType.wood, ResourceType.stone, ResourceType.iron])
          if (cost[r] != null) r: cost[r]!,
      };

  static List<UnitMatchup> _matchups(List<CounterEntry> roles, UnitSpec spec, {required bool strong}) => [
        for (final e in spec.strongAgainst.entries)
          if (strong ? e.value > 1 : e.value < 1) UnitMatchup(domain: e.key, factor: e.value),
        for (final e in roles) UnitMatchup(role: e.role, factor: e.factor, example: exampleOf(e.role)),
      ];

  /// The first unit of [role], to stand for it (null: no unit has it).
  static UnitType? exampleOf(CombatRole role) {
    UnitType? best;
    for (final t in UnitCatalog.units) {
      if (UnitSpecs.of(t).role == role && (best == null || UnitCatalog.eraOf(t) < UnitCatalog.eraOf(best))) best = t;
    }
    return best;
  }

  /// The types that become [type], in the order of the unit list.
  static List<UnitType> predecessorsOf(UnitType type) =>
      [for (final t in UnitCatalog.units) if (UnitSpecs.of(t).successor == type) t];

  /// The way of [type] through the generations. Where several types become one, the line starts there: before it stand
  /// several ways, none of them the way of [type] ([predecessorsOf] names them).
  static List<UnitType> upgradeLineOf(UnitType type) {
    var first = type;
    for (var before = predecessorsOf(first); before.length == 1; before = predecessorsOf(first)) {
      first = before.single;
    }
    final line = [first];
    for (var next = UnitSpecs.of(first).successor; next != null; next = UnitSpecs.of(next).successor) {
      line.add(next);
    }
    return line;
  }

  /// One of each building that trains units, at [level].
  static List<Building> _trainingBuildings(int level) {
    const at = Position(x: 0, y: 0);
    return [
      CityCenter.create(at, ownerID: ''),
      Barracks(id: '', position: at, level: level, ownerID: ''),
      Harbour(id: '', position: at, level: level, ownerID: ''),
      Airfield(id: '', position: at, level: level, ownerID: ''),
      MissileSilo(id: '', position: at, level: level, ownerID: ''),
      Fortress(id: '', position: at, level: level, ownerID: ''),
    ];
  }

  static final List<List<Building>> _trainers = [for (var level = 1; level <= 10; level++) _trainingBuildings(level)];

  static List<UnitTraining> trainersOf(UnitType type) {
    final found = <BuildingType, UnitTraining>{};
    for (var level = 1; level <= _trainers.length; level++) {
      for (final b in _trainers[level - 1]) {
        final trainer = b as UnitTrainer;
        if (found.containsKey(b.type) || !trainer.canTrainUnit(type)) continue;
        found[b.type] = UnitTraining(b.type, level, trainer.getTrainingCost(type));
      }
    }
    // In the order of the buildings, not of the levels they were found at.
    return [for (final b in _trainers.first) if (found[b.type] != null) found[b.type]!];
  }

  static List<UnitNote> _notes(Unit unit, bool armed) {
    final type = unit.type;
    final spec = unit.spec;
    final melee = (unit.combatCapability?.attackRange ?? 1) <= 1;
    final gas = spec.role == CombatRole.gas;
    return [
      if (unit is SettlerCapable) const UnitNote(UnitAbility.foundsCity),
      // The engine asks for these by type.
      if (type == UnitType.minelayer) const UnitNote(UnitAbility.laysMines),
      if (type == UnitType.minesweeper || type == UnitType.unmannedSubmarine) const UnitNote(UnitAbility.clearsMines),
      if (type == UnitType.spy) const UnitNote(UnitAbility.stealsTechnology, EspionageRules.reach),
      if (type == UnitType.architect) const UnitNote(UnitAbility.buildsDams),
      if (spec.buildingDamage > 0) UnitNote(UnitAbility.wrecksBuildings, spec.buildingDamage),
      if (gas) const UnitNote(UnitAbility.cannotHarmBuildings),
      // Only what walks takes a building over; ships and aircraft are left out.
      if (armed && !spec.expendable && !gas && spec.domain == UnitDomain.land)
        UnitNote(spec.captures && spec.buildingDamage == 0 && melee ? UnitAbility.capturesBuildings : UnitAbility.cannotCapture),
      if (spec.hitsAir) const UnitNote(UnitAbility.hitsAir),
      if (spec.nuclearBlast) ...[
        UnitNote(UnitAbility.nuclearBlast, spec.splash),
        const UnitNote(UnitAbility.needsManhattanProject),
      ] else if (spec.splash > 0)
        UnitNote(UnitAbility.areaAttack, spec.splash),
      if (spec.expendable) const UnitNote(UnitAbility.usedUp, MissileSilo.missileCapacity),
      if (spec.missileClass == MissileClass.cruise) const UnitNote(UnitAbility.cruiseMissile),
      if (spec.missileClass == MissileClass.ballistic) const UnitNote(UnitAbility.ballisticMissile),
      if (spec.stealth != null) ...const [UnitNote(UnitAbility.hidden), UnitNote(UnitAbility.crossesBorders)],
      if (spec.detects[StealthMedium.lowObservable] case final base? when base > 0)
        UnitNote(UnitAbility.findsStealth, StealthRules.stealthAircraftRange(base)),
      for (final e in spec.detects.entries)
        UnitNote(
            switch (e.key) {
              StealthMedium.submerged => UnitAbility.detectsSubmarines,
              StealthMedium.lowObservable => UnitAbility.detectsStealthAircraft,
              StealthMedium.infiltrator => UnitAbility.detectsInfiltrators,
            },
            e.value),
      if (spec.capacity > 0) UnitNote(UnitAbility.carries, spec.capacity),
      if (spec.dropRange > 1) UnitNote(UnitAbility.dropsFar, spec.dropRange),
      if (spec.amphibious) const UnitNote(UnitAbility.landsReady),
      if (spec.amphibious) const UnitNote(UnitAbility.swims),
      if (spec.runway) const UnitNote(UnitAbility.needsRunway),
      if (spec.hangar > 0) UnitNote(UnitAbility.airbase, spec.hangar),
    ];
  }
}
