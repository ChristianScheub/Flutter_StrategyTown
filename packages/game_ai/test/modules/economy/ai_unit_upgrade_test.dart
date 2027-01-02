import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/cyber.dart' show me, pos, world;
import 'package:test/test.dart';

import '../../support/cyber.dart' show planOf;

void main() {
  test('from Medium rested troops are upgraded, the veteran first and eight a round at most', () {
    GameRng.seed(16);
    final units = [for (var i = 0; i < 10; i++)
      UnitFactory.createUnit(UnitType.rider, pos(i % 3, i ~/ 3 - 1), ownerID: me)];
    units.sort((a, b) => a.id.compareTo(b.id));
    final veteran = units.last;
    units.last = veteran.copyWith(combatCapability: veteran.combatCapability!.copyWith(xp: VeteranRules.eliteXp));
    final base = world(mine: {'cavalry_tactics'}, units: units, peace: true);
    final start = base.copyWith(buildings: [...base.buildings,
        Barracks(id: 'base', position: pos(1, 0), ownerID: me)]);
    List<String> upgraded(AiDifficulty level, {int reserve = 0}) {
      final s = PlayerSession(start, me);
      UnitUpgradeModule(TurnContext.forPlan(s, AiMemory(), planOf(start, level)), reserveIron: reserve).run();
      return [for (final u in s.state.units) if (u.type == UnitType.dragoon) u.id];
    }
    expect(upgraded(AiDifficulty.easy), isEmpty);
    expect(upgraded(AiDifficulty.hardRules, reserve: 100000000), isEmpty);
    for (final level in [AiDifficulty.medium, AiDifficulty.hardRules]) {
      final first = upgraded(level);
      expect(first, hasLength(8), reason: level.name);
      expect(first, contains(veteran.id));
      expect(first, isNot(contains(units[8].id)));
      expect(first, upgraded(level));
    }
  });

  test('Hard keeps a galley available as a ferry even when empty', () {
    final galley = UnitFactory.createUnit(UnitType.galley, pos(1, 0), ownerID: me);
    final base = world(mine: {for (final t in TechTree.standard.technologies) if (t.era <= 5) t.id},
        units: [galley], peace: true);
    final s = base.copyWith(buildings: [...base.buildings, Harbour(id: 'port', position: pos(1, 0), ownerID: me)]);
    expect(UnitUpgradeRules.canUpgrade(s, me, galley.id), isTrue);
    final session = PlayerSession(s, me);
    UnitUpgradeModule(TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.hardRules))).run();
    expect(session.state.units.single.type, UnitType.galley);
  });

  test('defence postpones an affordable upgrade of a rested rider', () {
    final rider = UnitFactory.createUnit(UnitType.rider, pos(1, 0), ownerID: me);
    final base = world(mine: {'cavalry_tactics'}, units: [
      rider,
      for (var i = 0; i < 6; i++) UnitFactory.createUnit(UnitType.tank, pos(i - 3, 1), ownerID: 'foe'),
    ]);
    final s = base.copyWith(buildings: [...base.buildings, Barracks(id: 'base', position: pos(1, 0), ownerID: me)]);
    expect(UnitUpgradeRules.canUpgrade(s, me, rider.id), isTrue);
    final plan = planOf(s, AiDifficulty.hardRules);
    expect(plan.phase, AiPhase.defend);
    final session = PlayerSession(s, me);
    UnitUpgradeModule(TurnContext.forPlan(session, AiMemory(), plan)).run();
    expect(session.state.units.first.type, UnitType.rider);
  });

  group('the way to the barracks', () {
    /// A rider [far] tiles from the barracks after one turn of the module, and what the army may not touch.
    (Unit, Set<String>) after(int far, {bool foe = false, bool rich = true}) {
      final rider = UnitFactory.createUnit(UnitType.rider, pos(far, 0), ownerID: me);
      final base = world(mine: {'cavalry_tactics'}, units: [
        rider,
        if (foe) UnitFactory.createUnit(UnitType.soldierTroop, pos(far + 2, 0), ownerID: 'foe'),
      ], peace: !foe);
      var s = base.copyWith(buildings: [...base.buildings, Barracks(id: 'base', position: pos(0, 0), ownerID: me)]);
      if (!rich) s = s.updatePlayerResources(me, ResourcesCollection.empty());
      final session = PlayerSession(s, me);
      final t = TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.medium));
      UnitUpgradeModule(t).run();
      return (session.state.units.firstWhere((u) => u.id == rider.id), t.drafted);
    }

    test('an outdated unit walks home and the army leaves it alone', () {
      final (rider, drafted) = after(6);
      expect(rider.position.manhattanDistance(pos(0, 0)), lessThan(6));
      expect(drafted, {rider.id});
    });

    test('it stays where it is without the money, or with an enemy near', () {
      expect(after(6, rich: false).$1.position, pos(6, 0));
      expect(after(6, foe: true).$1.position, pos(6, 0));
    });
  });

  test('pikes stay pikes while horse is in sight', () {
    Set<UnitType> after(UnitType foe) {
      // Enough of them that one enemy pins nobody down at home.
      final pikes = [for (var i = 0; i < 6; i++) UnitFactory.createUnit(UnitType.pikeman, pos(1, 0), ownerID: me)];
      final base = world(mine: {'gunpowder'}, units: [
        ...pikes,
        UnitFactory.createUnit(foe, pos(8, 0), ownerID: 'foe'),
      ]);
      final s = base.copyWith(buildings: [...base.buildings, Barracks(id: 'base', position: pos(1, 0), ownerID: me)]);
      expect(UnitUpgradeRules.canUpgrade(s, me, pikes.first.id), isTrue);
      final session = PlayerSession(s, me);
      UnitUpgradeModule(TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.hardRules))).run();
      return {for (final u in session.state.units) if (u.ownerID == me) u.type};
    }

    expect(after(UnitType.knight), {UnitType.pikeman});
    expect(after(UnitType.soldierTroop), {UnitType.musketeer});
  });

  test('a machine-gun team keeps its range while nobody is in sight, a musketeer becomes one', () {
    Set<UnitType> after(UnitType mine, Set<String> techs) {
      final base = world(mine: techs, units: [for (var i = 0; i < 4; i++) UnitFactory.createUnit(mine, pos(1, 0), ownerID: me)], peace: true);
      final s = base.copyWith(units: [for (final u in base.units) ResearchRules.shapeNewUnit(base, me, u)], buildings: [...base.buildings, Barracks(id: 'base', position: pos(1, 0), ownerID: me)]);
      expect(UnitUpgradeRules.canUpgrade(s, me, s.units.firstWhere((u) => u.type == mine).id), isTrue);
      final session = PlayerSession(s, me);
      UnitUpgradeModule(TurnContext.forPlan(session, AiMemory(), planOf(s, AiDifficulty.hardRules))).run();
      return {for (final u in session.state.units) if (u.ownerID == me) u.type};
    }

    final all = {for (final t in TechTree.standard.technologies) if (t.era <= 5) t.id};
    expect(after(UnitType.musketeer, all), {UnitType.machineGunTeam});
    expect(after(UnitType.machineGunTeam, all), {UnitType.machineGunTeam});
    expect(after(UnitType.motorizedInfantry, all), {UnitType.mechanizedInfantry});
    // More health by research holds nobody back.
    expect(after(UnitType.dragoon, {...all}..removeAll({for (final t in TechTree.standard.technologies) if (t.era > 4) t.id})), {UnitType.armouredCar});
  });

  test('attacked without a barracks, a city hires the newest infantry from Medium up', () {
    List<UnitType> trained(AiDifficulty level,
        {Set<String> techs = const {'mercenaries', 'gunpowder'}, bool fortress = false, (int, int)? store}) {
      var s = world(mine: techs, units: [
        for (var i = 0; i < 6; i++) UnitFactory.createUnit(UnitType.tank, pos(i - 3, 1), ownerID: 'foe'),
      ]);
      if (fortress) s = s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.fortress, pos(-1, -3), ownerID: me)]);
      if (store case (final food, final iron)?) {
        s = s.updatePlayerResources(me, ResourcesCollection.empty().add(ResourceType.food, food).add(ResourceType.iron, iron));
      }
      final session = PlayerSession(s, me);
      // The lower levels answer a threat only once it has lasted a few rounds.
      final mem = AiMemory();
      for (var i = 3; i > 0; i--) {
        planOf(s.copyWith(turn: s.turn - i), level, mem);
      }
      final plan = planOf(s, level, mem);
      expect(plan.phase, AiPhase.defend);
      TrainingModule(TurnContext.forPlan(session, mem, plan)).run();
      return [for (final u in session.state.units) if (u.ownerID == me) u.type];
    }

    List<UnitType> after(AiDifficulty level, {Set<String> techs = const {'mercenaries', 'gunpowder'}, bool fortress = false}) =>
        trained(level, techs: techs, fortress: fortress).where(CityCenter.hired.contains).toList();

    expect(after(AiDifficulty.medium), isNotEmpty);
    expect(after(AiDifficulty.medium).toSet(), {UnitType.musketeer});
    expect(after(AiDifficulty.medium, techs: {'mercenaries'}).toSet(), {UnitType.mercenary});
    expect(after(AiDifficulty.medium, techs: {'gunpowder'}), isEmpty);
    expect(after(AiDifficulty.easy), isEmpty);
    // A fortress alone trains nobody, so the city hires all the same.
    expect(after(AiDifficulty.medium, fortress: true), isNotEmpty);
    // With little in the store the defender comes before the workers: infantry, or the commander where that is too dear.
    for (final level in [AiDifficulty.medium, AiDifficulty.hardRules]) {
      for (final store in [(200, 60), (260, 70), (320, 80), (400, 100)]) {
        final who = trained(level, store: store);
        expect(who.where((t) => t == UnitType.commander || CityCenter.hired.contains(t)), isNotEmpty, reason: '${level.name} $store: $who');
      }
    }
  });

  test('in a long siege with little iron the hired infantry leaves the iron for the barracks, so that farms can be built', () {
    for (final level in [AiDifficulty.medium, AiDifficulty.hardRules]) {
      var s = world(mine: const {'mercenaries', 'gunpowder'}, units: [
        for (var i = 0; i < 6; i++) UnitFactory.createUnit(UnitType.tank, pos(i - 3, 1), ownerID: 'foe'),
      ]);
      s = s.copyWith(buildings: [
        ...s.buildings,
        // More cities, so that the army lacks more than the first two.
        for (final x in [-12, 12]) Building.create(BuildingType.cityCenter, pos(x, 0), ownerID: me),
        // (no wood and no stone: the infantry costs neither)
      ]).updatePlayerResources(me, ResourcesCollection.empty().add(ResourceType.food, 3000).add(ResourceType.iron, 130));
      final mem = AiMemory();
      for (var i = 3; i > 0; i--) {
        planOf(s.copyWith(turn: s.turn - i), level, mem);
      }
      int soldiers() => s.units.where((u) => u.ownerID == me && CityCenter.hired.contains(u.type)).length;
      for (var round = 0; round < 15; round++) {
        final plan = planOf(s, level, mem);
        expect(plan.phase, AiPhase.defend);
        final session = PlayerSession(s, me);
        TrainingModule(TurnContext.forPlan(session, mem, plan)).run();
        s = session.state.copyWith(turn: s.turn + 1);
        final v = AiView(s, me);
        if (round > 2) {
          expect(v.amount(ResourceType.iron), greaterThanOrEqualTo(baseBuildingCosts[BuildingType.barracks]![ResourceType.iron]!),
              reason: '${level.name}, round $round');
        }
        s = s.updatePlayerResources(me, s.getPlayerResources(me).add(ResourceType.food, 300).add(ResourceType.iron, 15));
      }
      expect(soldiers(), greaterThan(2), reason: level.name);
    }
  });

  test('while the price of a new capital is saved, a lack of stone keeps no city from hiring either', () {
    var s = world(mine: const {'mercenaries'}, units: [
      for (var i = 0; i < 6; i++) UnitFactory.createUnit(UnitType.tank, pos(i - 3, 1), ownerID: 'foe'),
    ]);
    s = s.copyWith(buildings: [
      ...s.buildings,
      for (final x in [-12, 12]) Building.create(BuildingType.cityCenter, pos(x, 0), ownerID: me),
      for (final (i, t) in [BuildingType.lumberCamp, BuildingType.mine].indexed) Building.create(t, pos(i, -2), ownerID: me),
    ], capitalClaims: [
      CapitalClaim(loser: me, holder: 'foe', cityId: 'lost', lastRound: s.turn + 100000),
    ]).updatePlayerResources(me, ResourcesCollection.empty().add(ResourceType.food, 5000).add(ResourceType.iron, 500000));
    final mem = AiMemory();
    for (var i = 3; i > 0; i--) {
      planOf(s.copyWith(turn: s.turn - i), AiDifficulty.hardRules, mem);
    }
    final plan = planOf(s, AiDifficulty.hardRules, mem);
    expect(plan.phase, AiPhase.defend);
    final session = PlayerSession(s, me);
    final t = TurnContext.forPlan(session, mem, plan);
    PurchaseGuard.protect(session, plan, plan.profile, () => AiView(session.state, me));
    expect(CapitalRules.reserve(s, me), isNotEmpty);
    expect(session.allowsPurchase, isNotNull);
    TrainingModule(t).run();
    expect(session.state.units.where((u) => u.ownerID == me && CityCenter.hired.contains(u.type)), hasLength(3));
  });
}
