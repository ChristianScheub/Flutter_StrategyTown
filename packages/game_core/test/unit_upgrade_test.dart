import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/units/capabilities/combat_capability.dart';
import 'package:game_core/src/models/units/civilian/civilian_boat.dart';
import 'package:game_core/src/models/units/military/spec_unit.dart';
import 'package:test/test.dart';

GameState world({
  required Unit unit,
  List<Building> buildings = const [],
  Set<String> researched = const {},
  Map<String, List<String>> cargo = const {},
}) {
  final base = Barracks(id: 'base', position: unit.position, ownerID: 'p');
  return GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      'p': Player.human(id: 'p', name: 'P', resources: ResourcesCollection.initial()),
    }),
    units: [unit],
    buildings: [base, ...buildings],
    research: {'p': PlayerResearch(completed: researched)},
    cargo: cargo,
  );
}

/// A unit of a type with a class of its own: archer, knight, soldier troop and the unarmed aircraft.
Unit _classic(Unit made, int health, int actions) {
  final combat = made.combatCapability;
  final left = actions < 0 ? made.maxActions : actions;
  final now = health == 0 ? made.maxHealth : health;
  if (combat == null) return (made as CivilianBoat).copyWithBase(id: 'u', actionsLeft: left, currentHealth: now);
  return made.copyWith(
      id: 'u', actionsLeft: left, combatCapability: combat.copyWith(currentHealth: now, xp: 17, guardRound: 4, exposedRound: 8));
}

Unit soldier(UnitType type, {int health = 0, int actions = -1}) {
  final spec = UnitSpecs.of(type);
  final made = UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: 'p');
  if (!spec.builtFromSpec) return _classic(made, health, actions);
  return SpecUnit(
    id: 'u', type: type, position: const Position(x: 0, y: 0), ownerID: 'p',
    maxActions: spec.actions, actionsLeft: actions < 0 ? spec.actions : actions,
    combatCapability: CombatCapability(
      attackValue: spec.attack, defenseValue: spec.defense, attackRange: spec.range,
      maxHealth: spec.health, currentHealth: health == 0 ? spec.health : health,
      xp: 17, guardRound: 4, exposedRound: 8,
    ),
  );
}

Set<String> allTech() => TechTree.standard.technologies.map((t) => t.id).toSet();

void main() {
  test('a wounded rider keeps its share without drawing ids and replays exactly', () {
    GameRng.seed(72);
    final old = soldier(UnitType.rider, health: 25);
    final s = world(unit: old, researched: {'cavalry_tactics'}).copyWith(currentPlayerId: 'p');
    final recorder = GameRecorder.start(s);
    final ids = GameRng.idCalls;
    final result = executeCommand(s, UpgradeUnit('p', old.id));
    recorder.endRound(result.state);
    recorder.stop();
    expect(result.ok, isTrue, reason: result.error?.name);
    expect(GameRng.idCalls, ids);
    expect(result.state.units.single.currentHealth, 45);
    expect(GameRecorder.checksum(result.state), GameRecorder.checksumOfText(result.state));
    final replay = GameRecorder.replay(recorder.toText());
    expect(replay.rejected, 0);
    expect(replay.checked, 1);
    expect(replay.mismatches, 0);
  });

  test('all links preserve position, rank and health share and use the new combat values', () {
    for (final from in UnitType.values) {
      final next = UnitSpecs.of(from).successor;
      if (next == null) continue;
      for (final health in [1, soldier(from).maxHealth ~/ 2]) {
        final old = soldier(from, health: health);
        final sentinel = UnitFactory.createUnit(UnitType.farmer, const Position(x: 1, y: 1), ownerID: 'p');
        final s = world(unit: old, researched: allTech(), buildings: [
          Harbour(id: 'port', position: old.position, ownerID: 'p'),
          Airfield(id: 'air', position: old.position, ownerID: 'p'),
          MissileSilo(id: 'silo', position: old.position, ownerID: 'p'),
        ]).copyWith(units: [sentinel, old]).updatePlayerResources('p', ResourcesCollection.empty().addMultiple(
            {for (final r in ResourceType.values) r: 10000}));
        final ids = GameRng.idCalls;
        final result = UnitUpgradeRules.upgrade(s, 'p', old.id);
        expect(result.ok, isTrue, reason: '${from.name} ${result.error}');
        expect(GameRng.idCalls, ids);
        expect(result.state.units.first, same(sentinel));
        final u = result.state.units[1];
        final spec = UnitSpecs.of(next);
        expect(u.type, next);
        expect(u.runtimeType, UnitFactory.createUnit(next, old.position, ownerID: 'p').runtimeType, reason: next.name);
        expect(u.position, old.position);
        expect(u.id, old.id);
        expect(u.xp, old.xp);
        expect(VeteranRules.rankOf(u), VeteranRules.rankOf(old));
        expect(u.actionsLeft, 0);
        expect(u.maxActions, spec.actions);
        expect(u.combatCapability?.attackValue, old.combatCapability == null ? null : spec.attack);
        expect(u.combatCapability?.defenseValue, old.combatCapability == null ? null : spec.defense);
        expect(u.combatCapability?.attackRange, old.combatCapability == null ? null : spec.range);
        expect(u.currentHealth, (health * u.maxHealth ~/ old.maxHealth).clamp(1, u.maxHealth));
        final price = UnitUpgradeRules.price(from, next);
        for (final r in ResourceType.values) {
          expect(result.state.getPlayerResources('p').getAmount(r), 10000 - (price[r] ?? 0));
        }
      }
    }
  });

  test('fortress and barracks hide musketeers once the next infantry is known, direct training remains legal', () {
    final old = soldier(UnitType.legionary);
    final fort = Fortress(id: 'fort', position: old.position, ownerID: 'p');
    final s = world(unit: old, researched: {'gunpowder','motorisation'});
    final b = s.buildings.single as Barracks;
    expect(UnitUpgradeRules.canUpgrade(s.copyWith(buildings: [fort]), 'p', old.id), isTrue);
    expect(UnitUpgradeRules.replacedIn(s, 'p', fort, UnitType.musketeer), isTrue);
    expect(UnitUpgradeRules.replacedIn(s, 'p', b, UnitType.musketeer), isTrue);
    expect(TrainingRules.trainUnit(s, 'p', b.id, UnitType.musketeer).ok, isTrue);
    expect(UnitUpgradeRules.check(ResearchRules.advance(s), 'p', old.id), ActionError.notResearched);
    expect(UnitUpgradeRules.check(s.updatePlayerResources('p', ResourcesCollection.empty()), 'p', old.id),
        ActionError.notEnoughResources);
    expect(UnitUpgradeRules.check(world(unit: soldier(UnitType.galleon)), 'p', 'u'), ActionError.wrongUnitType);
  });

  test('price is half the positive list-price difference, rounded up', () {
    expect(UnitUpgradeRules.price(UnitType.rider, UnitType.dragoon), {
      ResourceType.food: 25, ResourceType.iron: 18,
    });
    expect(UnitUpgradeRules.price(UnitType.warship, UnitType.galleon), {
      ResourceType.food: 40, ResourceType.wood: 35, ResourceType.iron: 20,
    });
    expect(UnitUpgradeRules.price(UnitType.legionary, UnitType.musketeer), {
      ResourceType.food: 28,
    });
  });

  test('upgrade replaces in place and keeps id, position, cargo references, xp and health share', () {
    final old = soldier(UnitType.rider, health: 25);
    final state = world(unit: old, researched: allTech());
    final result = UnitUpgradeRules.upgrade(state, 'p', old.id);
    expect(result.ok, isTrue);
    final upgraded = result.state.units.single;
    expect(upgraded.type, UnitType.dragoon);
    expect(upgraded.id, old.id);
    expect(upgraded.position, old.position);
    expect(upgraded.actionsLeft, 0);
    expect(upgraded.maxActions, UnitSpecs.of(UnitType.dragoon).actions);
    expect(upgraded.currentHealth, 54); // all-tech research gives the successor its health bonus
    expect(upgraded.xp, 17);
    expect(upgraded.combatCapability!.guardRound, 4);
    expect(upgraded.combatCapability!.exposedRound, 8);
    expect(result.state.getPlayerResources('p').getAmount(ResourceType.food), 175);
    expect(result.state.getPlayerResources('p').getAmount(ResourceType.iron), 82);
  });

  test('refusals are ordered and the command round trip is exact', () {
    final old = soldier(UnitType.rider);
    final state = world(unit: old);
    expect(UnitUpgradeRules.check(state, 'p', 'missing'), ActionError.unitNotFound);
    expect(UnitUpgradeRules.check(state, 'other', old.id), ActionError.notOwner);
    expect(UnitUpgradeRules.check(state, 'p', old.id), ActionError.notResearched);
    final command = UpgradeUnit('p', old.id);
    expect(CommandCodec.fromJson(CommandCodec.toJson(command)), isA<UpgradeUnit>());
  });

  test('an aircraft needs its airfield and a later technology cannot replace a missing link', () {
    final fighter = soldier(UnitType.fighter);
    final field = Airfield(id: 'air', position: fighter.position, ownerID: 'p');
    final s = world(unit: fighter, researched: {'stealth_technology'});
    expect(UnitUpgradeRules.replacedIn(s, 'p', field, UnitType.fighter), isFalse);
    final jets = world(unit: fighter, researched: {'jet_engines'});
    expect(UnitUpgradeRules.replacedIn(jets, 'p', field, UnitType.fighter), isTrue);
    expect(UnitUpgradeRules.check(jets, 'p', fighter.id), ActionError.noUpgradeBase);
    expect(UnitUpgradeRules.canUpgrade(jets.copyWith(buildings: [field]), 'p', fighter.id), isTrue);
  });

  test('base, cargo and spent-action guards are enforced', () {
    final old = soldier(UnitType.galley);
    final researched = allTech();
    final far = world(unit: old, researched: researched, buildings: [
      Harbour(id: 'harbour', position: const Position(x: 3, y: 0), ownerID: 'p'),
    ]);
    expect(UnitUpgradeRules.check(far, 'p', old.id), ActionError.noUpgradeBase);
    final loaded = world(unit: old, researched: researched, buildings: [
      Harbour(id: 'port', position: const Position(x: 2, y: 0), ownerID: 'p'),
    ], cargo: {old.id: ['passenger']});
    expect(UnitUpgradeRules.check(loaded, 'p', old.id), ActionError.cargoAboard);
    final embarked = world(unit: old, researched: researched, cargo: {'boat': [old.id]});
    expect(UnitUpgradeRules.check(embarked, 'p', old.id), ActionError.embarked);
    final spent = world(unit: soldier(UnitType.rider, actions: 0), researched: researched);
    expect(UnitUpgradeRules.check(spent, 'p', 'missing'), ActionError.unitNotFound);
    expect(UnitUpgradeRules.check(spent, 'p', 'u'), ActionError.actionsSpent);
  });

  test('replacedIn hides only a direct successor that this trainer and owner can train', () {
    final state = world(unit: soldier(UnitType.rider), researched: {'cavalry_tactics'});
    final barracks = state.buildings.first as Barracks;
    expect(UnitUpgradeRules.replacedIn(state, 'p', barracks, UnitType.rider), isTrue);
    expect(UnitUpgradeRules.replacedIn(state, 'p', barracks, UnitType.musketeer), isFalse);
  });

  test('no upgrade is free: what costs no more in any resource costs a tenth of the list price', () {
    expect(UnitUpgradeRules.price(UnitType.scoutPlane, UnitType.reconDrone), {
      ResourceType.food: 5, ResourceType.wood: 3, ResourceType.iron: 2,
    });
    expect(UnitUpgradeRules.price(UnitType.mercenary, UnitType.musketeer), {ResourceType.food: 35});
    expect(UnitUpgradeRules.price(UnitType.v2Rocket, UnitType.ballisticMissile), {
      ResourceType.food: 100, ResourceType.iron: 80,
    });
  });

  test('a pikeman can be upgraded at once but is trained until the machine-gun team is known', () {
    final old = soldier(UnitType.pikeman);
    final s = world(unit: old, researched: {'pike_formations', 'gunpowder'});
    final base = s.buildings.single as Barracks;
    expect(UnitUpgradeRules.canUpgrade(s, 'p', old.id), isTrue);
    expect(UnitUpgradeRules.offeredIn(s, 'p', base, UnitType.pikeman), isTrue);
    final later = world(unit: old, researched: {'pike_formations', 'gunpowder', 'machine_guns'});
    expect(UnitUpgradeRules.offeredIn(later, 'p', base, UnitType.pikeman), isFalse);
  });

  group('the infantry of a city', () {
    final city = CityCenter.create(const Position(x: 0, y: 0), ownerID: 'p');
    List<UnitType> offered(Set<String> researched) => [
          for (final t in CityCenter.hired)
            if (UnitUpgradeRules.offeredIn(world(unit: soldier(UnitType.rider), researched: researched), 'p', city, t)) t,
        ];
    bool trains(Set<String> researched, UnitType type) {
      final s = world(unit: soldier(UnitType.rider), researched: researched).copyWith(buildings: [city])
          .updatePlayerResources('p', ResourcesCollection.empty().addMultiple({for (final r in ResourceType.values) r: 1000}));
      return TrainingRules.trainUnit(s, 'p', city.id, type).ok;
    }

    test('only the newest kind is offered, and nothing without the mercenaries', () {
      expect(offered({}), [UnitType.mercenary], reason: 'shown with the technology it needs');
      expect(offered({'gunpowder'}), [UnitType.mercenary]);
      expect(offered({'mercenaries'}), [UnitType.mercenary]);
      expect(offered({'mercenaries', 'gunpowder'}), [UnitType.musketeer]);
      expect(offered({'mercenaries', 'gunpowder', 'motorisation'}), [UnitType.motorizedInfantry]);
      expect(offered({'mercenaries', 'gunpowder', 'motorisation', 'armoured_warfare'}), [UnitType.mechanizedInfantry]);
      expect(trains({'gunpowder'}, UnitType.musketeer), isFalse);
      expect(trains({'mercenaries', 'gunpowder'}, UnitType.musketeer), isTrue);
    });

    test('it costs half as much again as in a barracks', () {
      expect(city.getTrainingCost(UnitType.mercenary), {ResourceType.food: 60, ResourceType.iron: 80});
      expect(city.getTrainingCost(UnitType.musketeer), {ResourceType.food: 195, ResourceType.iron: 60});
      expect(city.getTrainingCost(UnitType.motorizedInfantry), {ResourceType.food: 252, ResourceType.iron: 90});
      expect(city.getTrainingCost(UnitType.mechanizedInfantry), {ResourceType.food: 225, ResourceType.iron: 180});
    });

    test('a city that hires the successor is a base for the upgrade', () {
      final old = soldier(UnitType.soldierTroop);
      GameState at(Set<String> researched) => world(unit: old, researched: researched).copyWith(buildings: [city]);
      expect(UnitUpgradeRules.check(at({'gunpowder'}), 'p', old.id), ActionError.noUpgradeBase);
      expect(UnitUpgradeRules.check(at({'gunpowder', 'mercenaries'}), 'p', old.id), isNull);
    });
  });
}
