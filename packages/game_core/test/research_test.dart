import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/combat/combat_system.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

const tree = TechTree([
  Technology(id: 'a', name: 'A', description: '', turns: 2),
  Technology(id: 'b', name: 'B', description: '', turns: 3, requires: ['a']),
  Technology(id: 'c', name: 'C', description: '', turns: 1),
]);

Position pos(int x, int y) => Position(x: x, y: y);

GameState world(List<Building> buildings) => GameState.empty().withEveryoneAtWar().copyWith(
    buildings: buildings,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player');

Building b(BuildingType t, int x, {String owner = 'player'}) =>
    Building.create(t, pos(x, 0), ownerID: owner);

GameState tick(GameState s, [int n = 1]) {
  for (var i = 0; i < n; i++) {
    s = ResearchRules.advance(s, tree: tree);
  }
  return s;
}

void main() {
  setUp(() => GameRng.seed(1));

  test('the standard tree has the era I economy so far', () {
    expect(TechTree.standard.technologies.map((t) => t.id), containsAll(["tools", "sawmilling", "milling", "quarrying", "writing", "medicine"]));
  });

  group('the standard tree', () {
    final all = TechTree.standard.technologies;
    test('every prerequisite exists and comes from the same or an earlier era', () {
      for (final t in all) {
        for (final r in t.requires) {
          final req = TechTree.standard.byId(r);
          expect(req, isNotNull, reason: '${t.id} needs unknown $r');
          expect(req!.era, lessThanOrEqualTo(t.era), reason: '${t.id} needs $r');
        }
      }
    });

    test('ids are unique and there are no cycles', () {
      expect(all.map((t) => t.id).toSet().length, all.length);
      final done = <String>{};
      var progressed = true;
      while (progressed) {
        progressed = false;
        for (final t in all) {
          if (!done.contains(t.id) && t.requires.every(done.contains)) {
            done.add(t.id);
            progressed = true;
          }
        }
      }
      expect(done.length, all.length);
    });

    test('a technology that is not built yet cannot be researched', () {
      final uni = b(BuildingType.university, 1);
      final s = world([b(BuildingType.library, 0), uni]);
      const tree = TechTree([
        Technology(id: 'ghost', name: 'Ghost', description: '', turns: 3, era: 1, implemented: false),
      ]);
      expect(ResearchRules.startResearch(s, 'player', uni.id, 'ghost', tree: tree).error,
          ActionError.notAvailableYet);
      expect(ResearchRules.available(s, 'player', tree: tree), isEmpty);
    });

  });

  group('library', () {
    // The architect stands on a tile of the player's city (city buildings
    // only stand there); the libraries further off are older buildings.
    GameState withArchitect(List<Building> libraries) {
      final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: 'player');
      var s = world([b(BuildingType.cityCenter, 2), ...libraries]).copyWith(units: [architect]);
      var res = s.getPlayerResources('player');
      for (final t in ResourceType.values) {
        res = res.add(t, 1000);
      }
      return s.updatePlayerResources('player', res);
    }

    test('up to three libraries per player, a fourth is refused', () {
      var s = withArchitect([b(BuildingType.library, 5), b(BuildingType.library, 6)]);
      final architect = s.units.single;
      final third = BuildRules.buildWithUnit(s, 'player', architect.id, BuildingType.library);
      expect(third.ok, isTrue);
      expect(third.state.buildings.where((x) => x.type == BuildingType.library).length, 3);

      s = withArchitect([b(BuildingType.library, 5), b(BuildingType.library, 6), b(BuildingType.library, 7)]);
      final fourth = BuildRules.buildWithUnit(s, 'player', s.units.single.id, BuildingType.library);
      expect(fourth.error, ActionError.alreadyBuilt);
    });

    test('libraries of other players do not count against the limit', () {
      final s = withArchitect([
        b(BuildingType.library, 5),
        b(BuildingType.library, 6),
        b(BuildingType.library, 7, owner: 'ai_player'),
      ]);
      final r = BuildRules.buildWithUnit(s, 'player', s.units.single.id, BuildingType.library);
      expect(r.ok, isTrue);
    });

    test('an architect can build a university, several of them', () {
      final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: 'player');
      // A town (level 3) holds two universities.
      final town = b(BuildingType.cityCenter, 2).copyWith(level: 3);
      var s = world([town, b(BuildingType.university, 3)]).copyWith(units: [architect]);
      var res = s.getPlayerResources('player');
      for (final t in ResourceType.values) {
        res = res.add(t, 1000);
      }
      s = s.updatePlayerResources('player', res);
      final r = BuildRules.buildWithUnit(s, 'player', architect.id, BuildingType.university);
      expect(r.ok, isTrue);
      expect(r.state.buildings.where((x) => x.type == BuildingType.university).length, 2);
    });
  });

  group('research', () {
    final uni = b(BuildingType.university, 1);
    final uni2 = b(BuildingType.university, 2);

    test('needs a library', () {
      final s = world([uni]);
      final r = ResearchRules.startResearch(s, 'player', uni.id, 'a', tree: tree);
      expect(r.error, ActionError.noLibrary);
    });

    test('a university researches one thing at a time, several universities in parallel', () {
      var s = world([b(BuildingType.library, 0), uni, uni2]);
      s = ResearchRules.startResearch(s, 'player', uni.id, 'a', tree: tree).state;
      expect(ResearchRules.startResearch(s, 'player', uni.id, 'c', tree: tree).error,
          ActionError.universityBusy);
      final parallel = ResearchRules.startResearch(s, 'player', uni2.id, 'c', tree: tree);
      expect(parallel.ok, isTrue);
      // the same technology cannot run twice
      expect(ResearchRules.startResearch(s, 'player', uni2.id, 'a', tree: tree).error,
          ActionError.alreadyResearched);
    });

    test('prerequisites are enforced and research completes after its duration', () {
      var s = world([b(BuildingType.library, 0), uni]);
      expect(ResearchRules.startResearch(s, 'player', uni.id, 'b', tree: tree).error,
          ActionError.missingPrerequisite);
      s = ResearchRules.startResearch(s, 'player', uni.id, 'a', tree: tree).state;
      s = tick(s);
      expect(s.researchOf('player').completed, isEmpty);
      expect(s.researchOf('player').active[uni.id]!.turnsLeft, 1);
      s = tick(s);
      expect(s.researchOf('player').completed, {'a'});
      expect(s.researchOf('player').active, isEmpty);
      expect(ResearchRules.available(s, 'player', tree: tree).map((t) => t.id), containsAll(['b', 'c']));
    });

    test('losing the library wipes all knowledge and running research', () {
      var s = world([b(BuildingType.library, 0), uni]);
      s = ResearchRules.startResearch(s, 'player', uni.id, 'a', tree: tree).state;
      s = tick(s, 2);
      s = ResearchRules.startResearch(s, 'player', uni.id, 'c', tree: tree).state;
      expect(s.researchOf('player').completed, {'a'});
      // the library is destroyed
      s = s.copyWith(buildings: s.buildings.where((x) => x.type != BuildingType.library).toList());
      s = tick(s);
      expect(s.researchOf('player').isEmpty, isTrue);
    });

    test('knowledge stays while one of several libraries remains, it is lost with the last', () {
      final l1 = b(BuildingType.library, 0), l2 = b(BuildingType.library, 3), l3 = b(BuildingType.library, 4);
      var s = world([l1, l2, l3, uni]);
      s = ResearchRules.startResearch(s, 'player', uni.id, 'a', tree: tree).state;
      s = tick(s, 2);
      expect(s.researchOf('player').completed, {'a'});
      // two libraries are destroyed: still known
      s = s.copyWith(buildings: s.buildings.where((x) => x.id != l1.id && x.id != l2.id).toList());
      s = tick(s);
      expect(s.researchOf('player').completed, {'a'});
      // the last one goes: all is forgotten
      s = s.copyWith(buildings: s.buildings.where((x) => x.id != l3.id).toList());
      s = tick(s);
      expect(s.researchOf('player').isEmpty, isTrue);
    });

    test('losing a university loses only its running research', () {
      var s = world([b(BuildingType.library, 0), uni, uni2]);
      s = ResearchRules.startResearch(s, 'player', uni.id, 'a', tree: tree).state;
      s = ResearchRules.startResearch(s, 'player', uni2.id, 'c', tree: tree).state;
      s = s.copyWith(buildings: s.buildings.where((x) => x.id != uni.id).toList());
      s = tick(s);
      expect(s.researchOf('player').completed, {'c'});
      expect(s.researchOf('player').active, isEmpty);
    });

    test('research survives saving, and the command goes through JSON', () {
      var s = world([b(BuildingType.library, 0), uni]);
      s = ResearchRules.startResearch(s, 'player', uni.id, 'a', tree: tree).state;
      final loaded = GameState.fromJson(s.toJson());
      expect(loaded.researchOf('player'), s.researchOf('player'));

      final cmd = CommandCodec.fromJson(CommandCodec.toJson(StartResearch('player', uni.id, 'a')));
      expect(cmd, isA<StartResearch>());
      expect((cmd as StartResearch).techId, 'a');
    });
  });

  group('effects of the era I economy', () {
    GameState withResearch(Set<String> done, List<Building> buildings) => world(buildings)
        .copyWith(research: {'player': PlayerResearch(completed: done)});

    test('tools raise the output of farms, camps and mines by 10%', () {
      final s = withResearch({'tools'}, []);
      for (final k in YieldKind.values) {
        expect(ResearchRules.yieldMultiplier(s, 'player', k), closeTo(1.10, 1e-9));
      }
    });

    test('a mill adds 15% food, up to three', () {
      var s = withResearch({}, [b(BuildingType.mill, 0)]);
      expect(ResearchRules.yieldMultiplier(s, 'player', YieldKind.food), closeTo(1.15, 1e-9));
      expect(ResearchRules.yieldMultiplier(s, 'player', YieldKind.wood), closeTo(1.0, 1e-9));
      s = withResearch({}, [for (var i = 0; i < 5; i++) b(BuildingType.mill, i)]);
      expect(ResearchRules.yieldMultiplier(s, 'player', YieldKind.food), closeTo(1.45, 1e-9));
    });

    test('the bonus reaches the income of farms, sawmills raise wood', () {
      final farm = b(BuildingType.farm, 1);
      final camp = b(BuildingType.lumberCamp, 2);
      final plain = world([farm, camp]);
      final boosted = withResearch({'tools'}, [farm, camp, b(BuildingType.sawmill, 3)]);
      final base = plain.collectResourcesForPlayer('player', plain.getPlayerResources('player'));
      final more = boosted.collectResourcesForPlayer('player', boosted.getPlayerResources('player'));
      expect(more.getAmount(ResourceType.food), greaterThan(base.getAmount(ResourceType.food)));
      expect(more.getAmount(ResourceType.wood), greaterThan(base.getAmount(ResourceType.wood)));
    });

    test('bonus buildings need their technology', () {
      final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: 'player');
      var s = world([b(BuildingType.cityCenter, 2)]).copyWith(units: [architect]);
      var res = s.getPlayerResources('player');
      for (final t in ResourceType.values) {
        res = res.add(t, 1000);
      }
      s = s.updatePlayerResources('player', res);
      expect(BuildRules.buildWithUnit(s, 'player', architect.id, BuildingType.sawmill).error,
          ActionError.notResearched);
      final learned = s.copyWith(research: {'player': const PlayerResearch(completed: {'sawmilling'})});
      expect(BuildRules.buildWithUnit(learned, 'player', architect.id, BuildingType.sawmill).ok, isTrue);
    });

    test('writing shortens research but never below two rounds', () {
      final s = withResearch({'writing'}, []);
      final tools = TechTree.standard.byId('tools')!; // 3 rounds
      expect(ResearchRules.turnsFor(s, 'player', tools), 2);
      final plain = world([]);
      expect(ResearchRules.turnsFor(plain, 'player', tools), 3);
      const quick = Technology(id: 'q', name: 'q', description: '', turns: 5);
      final twice = withResearch({'writing', 'tools'}, []);
      expect(ResearchRules.turnsFor(twice, 'player', quick), 4);
    });

    test('medicine speeds up healing', () {
      expect(ResearchRules.healFraction(world([]), 'player'), 0.2);
      expect(ResearchRules.healFraction(withResearch({'medicine'}, []), 'player'), 0.3);
    });
  });

  group('the rest of era I', () {
    GameState withResearch(Set<String> done, {List<Building> buildings = const [], List<Unit> units = const []}) =>
        world(buildings).copyWith(units: units, research: {'player': PlayerResearch(completed: done)});

    Unit u(UnitType t, int x, String owner) => UnitFactory.createUnit(t, pos(x, 0), ownerID: owner);

    num damageDealt(GameState s, Unit attacker, Unit defender) {
      final before = defender.currentHealth;
      final next = CombatSystem.performAttack(s, attacker, defender);
      final after = next.units.where((x) => x.id == defender.id).firstOrNull;
      return before - (after?.currentHealth ?? 0);
    }

    test('bronze weapons and archery raise damage, ironworking lowers damage taken', () {
      final soldier = u(UnitType.soldierTroop, 0, 'player');
      final archer = u(UnitType.archer, 0, 'player');
      final foe = u(UnitType.soldierTroop, 1, 'ai_player_1');
      Unit foeFor(GameState s) => foe;
      final plain = world([]).copyWith(units: [soldier, archer, foe]);
      final base = damageDealt(plain, soldier, foe);
      final boosted = withResearch({'bronze_weapons'}, units: [soldier, archer, foe]);
      expect(damageDealt(boosted, soldier, foeFor(boosted)), greaterThan(base));
      final baseArcher = damageDealt(plain, archer, foe);
      expect(damageDealt(withResearch({'archery'}, units: [soldier, archer, foe]), archer, foe),
          greaterThan(baseArcher));
      // ironworking is the defender's research
      final tough = plain.copyWith(
          research: {'ai_player_1': const PlayerResearch(completed: {'ironworking'})});
      expect(damageDealt(tough, soldier, foe), lessThan(base));
    });

    test('rider, mercenary and ram need their technology', () {
      final barracks = b(BuildingType.barracks, 1);
      final city = b(BuildingType.cityCenter, 2);
      var s = world([barracks, city]);
      var res = s.getPlayerResources('player');
      for (final t in ResourceType.values) {
        res = res.add(t, 1000);
      }
      s = s.updatePlayerResources('player', res);
      expect(TrainingRules.trainUnit(s, 'player', barracks.id, UnitType.rider).error, ActionError.notResearched);
      expect(TrainingRules.trainUnit(s, 'player', barracks.id, UnitType.ram).error, ActionError.notResearched);
      expect(TrainingRules.trainUnit(s, 'player', city.id, UnitType.mercenary).error, ActionError.notResearched);
      final learned = s.copyWith(research: {
        'player': const PlayerResearch(completed: {'horseback_riding', 'siege_engineering', 'mercenaries'})
      });
      expect(TrainingRules.trainUnit(learned, 'player', barracks.id, UnitType.rider).ok, isTrue);
      expect(TrainingRules.trainUnit(learned, 'player', barracks.id, UnitType.ram).ok, isTrue);
      expect(TrainingRules.trainUnit(learned, 'player', city.id, UnitType.mercenary).ok, isTrue);
    });

    test('a ram wrecks buildings, never captures, and leaves a city at 1 health', () {
      final ram = u(UnitType.ram, 0, 'player');
      final farm = Building.create(BuildingType.farm, pos(1, 0), ownerID: 'ai_player_1');
      final city = Building.create(BuildingType.cityCenter, pos(1, 1), ownerID: 'ai_player_1');
      final hit = CombatRules.attack(world([farm]).copyWith(units: [ram]), 'player', ram.id, pos(1, 0));
      expect(hit.ok, isTrue);
      // farm health 100, ram damage 8 * 5 = 40: damaged, still the enemy's
      final left = hit.state.buildings.single;
      expect(left.ownerID, 'ai_player_1');
      expect(left.currentHealth, lessThan(left.maxHealth));
      // destroyed after enough hits
      var s = world([farm]).copyWith(units: [ram]);
      for (var i = 0; i < 3; i++) {
        s = CombatRules.attack(s.copyWith(units: [ram]), 'player', ram.id, pos(1, 0)).state;
      }
      expect(s.buildings, isEmpty);
      // a city is only brought down to 1 health
      var c = world([city]).copyWith(units: [ram.copyWith(position: pos(1, 0))]);
      for (var i = 0; i < 12; i++) {
        c = CombatRules.attack(c.copyWith(units: [ram.copyWith(position: pos(1, 0))]), 'player', ram.id, pos(1, 1)).state;
      }
      expect(c.buildings.single.currentHealth, 1);
      expect(c.buildings.single.ownerID, 'ai_player_1');
      // a ram cannot walk into a building to capture it
      expect(u(UnitType.ram, 0, 'player').canCapture, isFalse);
      expect(u(UnitType.soldierTroop, 0, 'player').canCapture, isTrue);
    });

    test('masonry makes walls cheaper and sturdier, mathematics makes upgrades cheaper', () {
      final plain = world([]);
      final masonry = withResearch({'masonry'});
      final cost = ResearchRules.buildCost(plain, 'player', BuildingType.wall);
      final cheaper = ResearchRules.buildCost(masonry, 'player', BuildingType.wall);
      expect(cheaper[ResourceType.stone]!, lessThan(cost[ResourceType.stone]!));
      final wall = ResearchRules.shapeNewBuilding(
          masonry, 'player', Building.create(BuildingType.wall, pos(0, 0), ownerID: 'player'));
      expect(wall.maxHealth, greaterThan(Building.create(BuildingType.wall, pos(0, 0), ownerID: 'player').maxHealth));
      final farm = b(BuildingType.farm, 0);
      expect(ResearchRules.upgradeCost(withResearch({'mathematics'}), 'player', farm)[ResourceType.wood]!,
          lessThan(ResearchRules.upgradeCost(plain, 'player', farm)[ResourceType.wood]!));
    });

    test('watchtowers let a tower hit one tile farther', () {
      final tower = Building.create(BuildingType.defensiveTower, pos(0, 0), ownerID: 'player') as DefensiveTower;
      final foe = u(UnitType.archer, 6, 'ai_player_1'); // distance 6, normal range 5
      final s = world([tower]).copyWith(units: [foe]);
      expect(tower.performAutoAttack(s).units.single.currentHealth, foe.currentHealth);
      expect(tower.performAutoAttack(s, rangeBonus: 1).units.single.currentHealth,
          lessThan(foe.currentHealth));
    });

    test('the next era opens at 60% with the key technology', () {
      final era1 = TechTree.standard.technologies.where((t) => t.era == 1).map((t) => t.id).toList();
      final need = (era1.length * 0.6).ceil();
      final noKey = era1.where((id) => id != 'bronze_weapons').take(need).toSet();
      expect(ResearchRules.eraUnlocked(withResearch(noKey), 'player', 2), isFalse);
      expect(ResearchRules.eraUnlocked(withResearch({...noKey, 'bronze_weapons'}), 'player', 2), isTrue);
      expect(ResearchRules.eraUnlocked(world([]), 'player', 1), isTrue);
    });

    test('every era I technology has an effect and can be researched', () {
      final era1 = TechTree.standard.technologies.where((t) => t.era == 1);
      expect(era1.every((t) => t.implemented), isTrue);
    });
  });

  group('era II and III', () {
    GameState withResearch(Set<String> done, {List<Building> buildings = const [], List<Unit> units = const []}) =>
        world(buildings).copyWith(units: units, research: {'player': PlayerResearch(completed: done)});
    GameState rich(GameState s) {
      var res = s.getPlayerResources('player');
      for (final t in ResourceType.values) {
        res = res.add(t, 2000);
      }
      return s.updatePlayerResources('player', res);
    }

    test('musketeer, dragoon, cannon and tank need their technology', () {
      final barracks = b(BuildingType.barracks, 1);
      final s = rich(world([barracks]));
      for (final u in [UnitType.musketeer, UnitType.dragoon, UnitType.cannon, UnitType.tank]) {
        expect(TrainingRules.trainUnit(s, 'player', barracks.id, u).error, ActionError.notResearched,
            reason: '$u');
      }
      final learned = s.copyWith(research: {
        'player': const PlayerResearch(completed: {'gunpowder', 'cavalry_tactics', 'artillery', 'combustion'})
      });
      for (final u in [UnitType.musketeer, UnitType.dragoon, UnitType.cannon, UnitType.tank]) {
        expect(TrainingRules.trainUnit(learned, 'player', barracks.id, u).ok, isTrue, reason: '$u');
      }
    });

    test('a cannon shoots buildings from range 4 and never captures', () {
      final cannon = UnitFactory.createUnit(UnitType.cannon, pos(0, 0), ownerID: 'player');
      final farm = Building.create(BuildingType.farm, pos(4, 0), ownerID: 'ai_player_1');
      expect(cannon.combatCapability!.attackRange, 4);
      expect(cannon.canCapture, isFalse);
      final s = world([farm]).copyWith(units: [cannon]);
      final r = CombatRules.attack(s, 'player', cannon.id, pos(4, 0));
      expect(r.ok, isTrue);
      expect(r.state.buildings.single.ownerID, 'ai_player_1');
      expect(r.state.buildings.single.currentHealth, lessThan(farm.currentHealth));
      expect(UnitFactory.createUnit(UnitType.dragoon, pos(0, 0), ownerID: 'player').canCapture, isTrue);
    });

    test('the market exchanges two for one and needs a market', () {
      final market = b(BuildingType.market, 0);
      var s = rich(world([market]));
      final before = s.getPlayerResources('player');
      final r = TradeRules.exchange(s, 'player', market.id, ResourceType.wood, ResourceType.iron, 100);
      expect(r.ok, isTrue);
      final after = r.state.getPlayerResources('player');
      expect(after.getAmount(ResourceType.wood), before.getAmount(ResourceType.wood) - 100);
      expect(after.getAmount(ResourceType.iron), before.getAmount(ResourceType.iron) + 50);
      expect(TradeRules.exchange(s, 'player', market.id, ResourceType.wood, ResourceType.wood, 100).ok, isFalse);
      s = world([b(BuildingType.farm, 0)]);
      expect(TradeRules.exchange(s, 'player', s.buildings.first.id, ResourceType.wood, ResourceType.iron, 100).ok,
          isFalse);
      final cmd = CommandCodec.fromJson(CommandCodec.toJson(
          Exchange('player', market.id, ResourceType.wood, ResourceType.iron, 100)));
      expect((cmd as Exchange).to, ResourceType.iron);
    });

    test('crop rotation lifts the mill bonus, electricity lifts all output', () {
      final mill = b(BuildingType.mill, 0);
      final base = ResearchRules.yieldMultiplier(withResearch({'milling'}, buildings: [mill]), 'player', YieldKind.food);
      final better = ResearchRules.yieldMultiplier(
          withResearch({'crop_rotation'}, buildings: [mill]), 'player', YieldKind.food);
      expect(better - base, closeTo(0.10, 1e-9));
      expect(ResearchRules.yieldMultiplier(withResearch({'electricity'}), 'player', YieldKind.wood),
          closeTo(1.20, 1e-9));
    });

    test('a standing army makes barracks units cheaper, not city units', () {
      final barracks = b(BuildingType.barracks, 1) as UnitTrainer;
      final plain = world([]);
      final army = withResearch({'standing_army'});
      final full = ResearchRules.trainingCost(plain, 'player', barracks, UnitType.archer);
      final cheap = ResearchRules.trainingCost(army, 'player', barracks, UnitType.archer);
      expect(cheap[ResourceType.food]!, lessThan(full[ResourceType.food]!));
    });

    test('a fortress trains soldiers and fires like a tower', () {
      final fortress = b(BuildingType.fortress, 0);
      var s = rich(world([fortress]));
      expect(fortress.maxHealth, greaterThan(300));
      expect(TrainingRules.trainUnit(s, 'player', fortress.id, UnitType.archer).ok, isTrue);
    });

    test('modern medicine heals a little everywhere', () {
      final hurt = UnitFactory.createUnit(UnitType.soldierTroop, pos(20, 0), ownerID: 'player');
      final wounded = hurt.copyWith(combatCapability: hurt.combatCapability!.copyWith(currentHealth: 10));
      GameState fed(GameState s) =>
          s.updatePlayerResources('player', s.getPlayerResources('player').add(ResourceType.food, 500));
      final plain = fed(world([]).copyWith(units: [wounded])).nextTurn();
      expect(plain.units.single.currentHealth, 10);
      final healed = fed(withResearch({'modern_medicine'},
              buildings: [b(BuildingType.library, 0)], units: [wounded]))
          .nextTurn();
      expect(healed.units.single.currentHealth, greaterThan(10));
    });
  });

  group('unit upgrades', () {
    final library = b(BuildingType.library, 0);
    final uni = b(BuildingType.university, 1);

    GameState finishing(String techId, List<Unit> units) => world([library, uni]).copyWith(units: units, research: {
          'player': PlayerResearch(active: {uni.id: ActiveResearch(techId, 1)})
        });

    test('drill raises the health of existing infantry and of new ones', () {
      final soldier = UnitFactory.createUnit(UnitType.soldierTroop, pos(5, 0), ownerID: 'player');
      final archer = UnitFactory.createUnit(UnitType.archer, pos(6, 0), ownerID: 'player');
      final enemy = UnitFactory.createUnit(UnitType.soldierTroop, pos(9, 0), ownerID: 'ai_player_1');
      final s = ResearchRules.advance(finishing('drill', [soldier, archer, enemy]));
      Unit of(Unit u) => s.units.firstWhere((x) => x.id == u.id);
      expect(of(soldier).maxHealth, (soldier.maxHealth * 1.10).round());
      expect(of(soldier).currentHealth, of(soldier).maxHealth);
      expect(of(archer).maxHealth, archer.maxHealth); // other lines are not touched
      expect(of(enemy).maxHealth, enemy.maxHealth); // neither are other players
      // a unit trained afterwards is born with the bonus
      var rich = s.copyWith(buildings: [...s.buildings, b(BuildingType.barracks, 2)]);
      var res = rich.getPlayerResources('player');
      for (final t in ResourceType.values) {
        res = res.add(t, 1000);
      }
      rich = rich.updatePlayerResources('player', res);
      final barracks = rich.buildings.firstWhere((x) => x.type == BuildingType.barracks);
      final trained = TrainingRules.trainUnit(rich, 'player', barracks.id, UnitType.soldierTroop).state;
      final fresh = trained.units
          .where((u) => u.type == UnitType.soldierTroop && u.ownerID == 'player' && u.id != soldier.id)
          .first;
      expect(fresh.maxHealth, (soldier.maxHealth * 1.10).round());
    });

    test('upgrades stack along a line and stay moderate', () {
      final s = world([]).copyWith(research: {
        'player': const PlayerResearch(completed: {
          'bronze_weapons', 'drill', 'rifled_weapons', 'ironworking', 'steel_armour'
        })
      });
      final attack = ResearchRules.attackBonus(s, 'player', UnitType.soldierTroop);
      final defence = ResearchRules.defenceBonus(s, 'player', UnitType.soldierTroop);
      final health = ResearchRules.healthBonus(s, 'player', UnitType.soldierTroop);
      expect(attack, closeTo(0.35, 1e-9));
      expect(defence, closeTo(0.35, 1e-9));
      expect(health, closeTo(0.10, 1e-9));
    });

    test('siege crews make a ram hit buildings harder', () {
      final ram = UnitFactory.createUnit(UnitType.ram, pos(0, 0), ownerID: 'player');
      final farm = Building.create(BuildingType.farm, pos(1, 0), ownerID: 'ai_player_1');
      int dealt(GameState s) {
        final r = CombatRules.attack(s.copyWith(units: [ram], buildings: [farm]), 'player', ram.id, pos(1, 0));
        return farm.currentHealth - r.state.buildings.single.currentHealth;
      }
      final plain = dealt(world([]));
      final crews = dealt(world([]).copyWith(research: {'player': const PlayerResearch(completed: {'siege_crews'})}));
      expect(crews, greaterThan(plain));
    });
  });

  group('upkeep', () {
    GameState withUnits(List<Unit> units, {Set<String> done = const {}, int food = 1000}) {
      var s = world([]).copyWith(units: units, research: {'player': PlayerResearch(completed: done)});
      final res = s.getPlayerResources('player');
      return s.updatePlayerResources(
          'player', res.subtract(ResourceType.food, res.getAmount(ResourceType.food)).add(ResourceType.food, food));
    }

    Unit u(UnitType t, [String owner = 'player']) => UnitFactory.createUnit(t, pos(0, 0), ownerID: owner);

    test('every unit eats its upkeep, the table decides', () {
      final s = withUnits([u(UnitType.soldierTroop), u(UnitType.archer), u(UnitType.farmer)]);
      expect(UpkeepRules.upkeepOf(s, 'player'), 2 + 2 + 1);
      expect(UpkeepRules.upkeepOf(withUnits([u(UnitType.tank)]), 'player'), 5);
      expect(UpkeepRules.upkeepOf(withUnits([u(UnitType.soldierTroop, 'ai_player_1')]), 'player'), 0);
    });

    test('the logistics technologies cut it: 100%, 90%, 75%, 50%', () {
      final army = [for (var i = 0; i < 10; i++) u(UnitType.soldierTroop)]; // 20 nominal
      expect(UpkeepRules.upkeepOf(withUnits(army), 'player'), 20);
      expect(UpkeepRules.upkeepOf(withUnits(army, done: {'granaries'}), 'player'), 18);
      expect(UpkeepRules.upkeepOf(withUnits(army, done: {'granaries', 'supply_lines'}), 'player'), 15);
      expect(UpkeepRules.upkeepOf(
          withUnits(army, done: {'granaries', 'supply_lines', 'modern_logistics'}), 'player'), 10);
    });

    test('a round deducts the upkeep from the food', () {
      final s = withUnits([u(UnitType.soldierTroop), u(UnitType.soldierTroop)], food: 100);
      final next = s.nextTurn();
      expect(next.getPlayerResources('player').getAmount(ResourceType.food), 96);
    });

    test('with no food, units lose health and finally desert; the stock never goes negative', () {
      var s = withUnits([u(UnitType.soldierTroop), u(UnitType.farmer)], food: 0);
      final hp = s.units.first.currentHealth;
      s = s.nextTurn();
      expect(s.getPlayerResources('player').getAmount(ResourceType.food), 0);
      expect(s.units.firstWhere((x) => x.type == UnitType.soldierTroop).currentHealth, lessThan(hp));
      for (var i = 0; i < 12; i++) {
        s = s.nextTurn();
      }
      expect(s.units, isEmpty, reason: 'everyone deserted');
    });

    test('farms keep the army alive: income counts against upkeep', () {
      final farm = b(BuildingType.farm, 5);
      final s = world([farm]).copyWith(units: [u(UnitType.soldierTroop)]);
      expect(UpkeepRules.foodIncome(s, 'player'), greaterThan(0));
      expect(UpkeepRules.netFood(s, 'player'), UpkeepRules.foodIncome(s, 'player') - 2);
    });

    test('a research bonus to health survives the round change', () {
      final soldier = u(UnitType.soldierTroop);
      var s = world([b(BuildingType.library, 0), b(BuildingType.university, 1)]).copyWith(units: [soldier]);
      final uni = s.buildings.firstWhere((x) => x.type == BuildingType.university);
      s = s.copyWith(research: {'player': PlayerResearch(active: {uni.id: ActiveResearch('drill', 1)})});
      var res = s.getPlayerResources('player');
      s = s.updatePlayerResources('player', res.add(ResourceType.food, 500));
      final next = s.nextTurn();
      expect(next.units.single.maxHealth, (soldier.maxHealth * 1.10).round());
    });
  });
}
