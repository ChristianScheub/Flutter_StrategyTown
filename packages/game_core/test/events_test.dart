import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/combat/combat_system.dart';
import 'package:game_core/src/models/game/player.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:game_core/src/models/units/civilian/unit_base_classes.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

Building farm(int x, int y, {String owner = 'h'}) => Building.create(BuildingType.farm, pos(x, y), ownerID: owner);

Unit unit(UnitType t, int x, int y, {String owner = 'h'}) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

/// A human 'h' with a city at the origin and an AI 'c' far away; events on.
GameState world({
  int turn = 70,
  EventFrequency frequency = EventFrequency.normal,
  List<Building> extra = const [],
  List<Unit> units = const [],
  int seed = 3,
}) {
  return GameState.empty().copyWith(
    map: TileMap(seed: seed),
    playerManager: PlayerManager(players: {
      'h': Player.human(id: 'h', name: 'H', resources: ResourcesCollection.initial()),
      'c': Player.ai(id: 'c', name: 'C', resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: 'h',
    turn: turn,
    eventFrequency: frequency,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'h'),
      Building.create(BuildingType.cityCenter, pos(200, 0), ownerID: 'c'),
      ...extra,
    ],
    units: units,
  );
}

GameState withFood(GameState s, String p, int food) {
  final r = s.getPlayerResources(p);
  return s.updatePlayerResources(p, r.subtract(ResourceType.food, r.getAmount(ResourceType.food)).add(ResourceType.food, food));
}

int foodOf(GameState s, String p) => s.getPlayerResources(p).getAmount(ResourceType.food);

Unit? find(GameState s, String id) => GameState.unitById(s.units, id);

GameState run(GameState s, GameCommand c) {
  final r = executeCommand(s, c);
  expect(r.ok, isTrue, reason: '${c.type}: ${r.error}');
  return r.state;
}

void main() {
  setUp(() => GameRng.seed(1));

  group('the schedule', () {
    test('with events off nothing is planned and nothing changes', () {
      final s = world(frequency: EventFrequency.off, extra: [farm(2, 0)]);
      for (var r = 2; r < 200; r++) {
        expect(EventRules.plan(s, r), isNull);
      }
      expect(EventRules.upcoming(s, 'h'), isEmpty);
      final next = s.nextTurn();
      expect(next.events, GameEvents.none);
      expect(identical(EventRules.endOfRound(s), s), isTrue);
    });

    test('the same world gives the same schedule, another seed another one', () {
      final a = world(seed: 5), b = world(seed: 5), c = world(seed: 6);
      List<String> plan(GameState s) => [
            for (var r = 2; r < 300; r++)
              if (EventRules.plan(s, r) case final p?) '$r:${p.kind.name}:${p.happens}',
          ];
      expect(plan(a), plan(b));
      expect(plan(a), isNot(plan(c)));
      expect(plan(a), isNotEmpty);
    });

    test('an event happens about as often as the setting says', () {
      double every(EventFrequency f) {
        var events = 0;
        const rounds = 500, seeds = 25;
        for (var seed = 1; seed <= seeds; seed++) {
          final s = world(frequency: f, seed: seed);
          for (var r = 2; r <= rounds; r++) {
            if (EventRules.plan(s, r)?.happens ?? false) events++;
          }
        }
        return rounds * seeds / events;
      }

      expect(every(EventFrequency.rare), inInclusiveRange(22, 40));
      expect(every(EventFrequency.normal), inInclusiveRange(11, 20));
      expect(every(EventFrequency.wild), inInclusiveRange(4, 8));
    });

    test('kinds wait for their first round and heavy events keep their distance', () {
      for (var seed = 1; seed <= 15; seed++) {
        final s = world(frequency: EventFrequency.wild, seed: seed);
        final heavy = <int>[];
        for (var r = 2; r < 300; r++) {
          final p = EventRules.plan(s, r);
          if (p == null) continue;
          expect(r, greaterThanOrEqualTo(EventRules.firstRoundOf(p.kind)));
          if (p.happens && p.kind.isHeavy) heavy.add(r);
        }
        for (var i = 1; i < heavy.length; i++) {
          expect(heavy[i] - heavy[i - 1], greaterThanOrEqualTo(EventRules.heavyGap));
        }
      }
    });

    test('the forecast looks three rounds ahead and is sure one round before', () {
      final s0 = world(frequency: EventFrequency.wild);
      int? start;
      for (var r = 20; r < 200 && start == null; r++) {
        if (EventRules.plan(s0, r)?.kind == EventKind.drought) start = r;
      }
      final s = s0.copyWith(turn: start! - 3);
      final far = EventRules.upcoming(s, 'h').firstWhere((f) => f.start == start);
      expect(far.certain, isFalse);
      final near = EventRules.upcoming(s0.copyWith(turn: start - 1), 'h').firstWhere((f) => f.start == start);
      expect(near.certain, isTrue);
      expect(near.chance, EventRules.chanceOf(EventKind.drought));
    });
  });

  group('drought', () {
    GameState drought(GameState s) => EventRules.forceStart(s, EventKind.drought);

    test('the yield of the farms in the region is 40% lower, on the finished yield', () {
      final base = world(extra: [farm(2, 0), farm(3, 0), farm(4, 0)]);
      final normal = UpkeepRules.foodIncome(base, 'h');
      final dry = drought(base);
      final per = normal ~/ 3;
      expect(UpkeepRules.foodIncome(dry, 'h'), 3 * (per * 0.6).round());
      // The collection of the round agrees with the income shown.
      final before = foodOf(dry, 'h');
      final collected = dry.collectResourcesForPlayer('h', dry.getPlayerResources('h')).getAmount(ResourceType.food);
      expect(collected - before, UpkeepRules.foodIncome(dry, 'h'));
    });

    test('farms outside the region keep their yield', () {
      final base = world(extra: [farm(2, 0), farm(30, 0)]);
      final normal = UpkeepRules.foodIncome(base, 'h');
      final dry = drought(base);
      final per = normal ~/ 2;
      expect(UpkeepRules.foodIncome(dry, 'h'), (per * 0.6).round() + per);
    });

    test('30% of the stock spoils, but five rounds of upkeep stay', () {
      var s = withFood(world(), 'h', 10000);
      expect(foodOf(drought(s), 'h'), 7000);
      // A big army eats: the rest is at least five rounds of upkeep.
      final army = [for (var i = 0; i < 20; i++) unit(UnitType.soldierTroop, i, 5)];
      s = withFood(world(units: army), 'h', 1000);
      final upkeep = UpkeepRules.upkeepOf(s, 'h');
      final left = foodOf(drought(s), 'h');
      expect(left, greaterThanOrEqualTo(5 * upkeep));
      expect(left, lessThanOrEqualTo(1000));
    });

    test('the granary keeps the stock from spoiling', () {
      final s = withFood(world(extra: [Building.create(BuildingType.granary, pos(1, 1), ownerID: 'h')]), 'h', 10000);
      expect(foodOf(drought(s), 'h'), 10000);
      expect(EventRules.spoilEstimate(s, 'h'), 0);
    });

    test('early in the game the drought is mild: -25%, no spoilage, shorter', () {
      var s = withFood(world(turn: 20, extra: [farm(2, 0)]), 'h', 10000);
      final normal = UpkeepRules.foodIncome(s, 'h');
      final dry = drought(s);
      expect(foodOf(dry, 'h'), 10000);
      expect(UpkeepRules.foodIncome(dry, 'h'), (normal * 0.75).round());
      final e = dry.events.effects.firstWhere((x) => x.player == 'h');
      expect(e.mild, isTrue);
      expect(e.end - e.start + 1, EventRules.mildDroughtRounds);
    });

    test('the full drought lasts six rounds, and from era III it is full early too', () {
      final s = world(turn: 70);
      final e = drought(s).events.effects.firstWhere((x) => x.player == 'h');
      expect(e.mild, isFalse);
      expect(e.end - e.start + 1, EventRules.droughtRounds);
      // Round 20, but era III reached: full.
      final tech = TechTree.standard;
      final eraOne = tech.technologies.where((t) => t.era <= 2).map((t) => t.id).toSet();
      final advanced = world(turn: 20).copyWith(research: {'h': PlayerResearch(completed: eraOne)});
      expect(EventRules.remediesOpen(advanced, 'h'), isTrue);
      expect(drought(advanced).events.effects.firstWhere((x) => x.player == 'h').mild, isFalse);
    });

    test('the effect ends on time and the yield is back', () {
      var s = world(extra: [farm(2, 0)]);
      final normal = UpkeepRules.foodIncome(s, 'h');
      s = drought(s);
      final start = s.turn;
      final cut = UpkeepRules.foodIncome(s, 'h');
      expect(cut, lessThan(normal));
      // The round after the last one of the effect: pruned and the income is normal.
      s = s.copyWith(turn: start + EventRules.droughtRounds);
      s = EventRules.endOfRound(s);
      expect(s.events.effects.where((e) => e.kind == EventKind.drought), isEmpty);
      expect(UpkeepRules.foodIncome(s, 'h'), normal);
    });

    test('a choice to buy food is kept, needs a market, and is carried out at the start', () {
      final s0 = world(frequency: EventFrequency.wild, extra: [farm(2, 0)]);
      int? start;
      for (var r = 70; r < 300 && start == null; r++) {
        final p = EventRules.plan(s0, r);
        if (p?.kind == EventKind.drought && p!.happens) start = r;
      }
      var s = s0.copyWith(turn: start! - 1);
      final due = EventRules.pendingDecision(s, 'h');
      expect(due, isNotNull);
      final key = due!.keyFor('h');
      // No market yet.
      expect(executeCommand(s, ChooseEventOption('h', key, 'buyFood')).error, ActionError.noMarket);
      expect(executeCommand(s, ChooseEventOption('h', key, 'nonsense')).error, ActionError.noSuchEvent);
      expect(executeCommand(s, ChooseEventOption('h', 'drought@999|h', 'sitOut')).error, ActionError.noSuchEvent);
      s = s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.market, pos(1, 1), ownerID: 'h')]);
      s = run(s, ChooseEventOption('h', key, 'buyFood'));
      expect(EventRules.pendingDecision(s, 'h'), isNull);
      final before = foodOf(s, 'h');
      final woodBefore = s.getPlayerResources('h').getAmount(ResourceType.wood);
      // The round turns: the drought starts, and the food is bought after what spoils.
      final started = EventRules.endOfRound(s.copyWith(turn: start));
      expect(started.events.effects.any((e) => e.kind == EventKind.drought && e.player == 'h'), isTrue);
      final spoiled = EventRules.spoilEstimate(s, 'h');
      expect(foodOf(started, 'h'), greaterThan(before - spoiled));
      expect(started.getPlayerResources('h').getAmount(ResourceType.wood), lessThan(woodBefore));
    });

    test('without a choice the drought is sat out', () {
      final s0 = withFood(world(frequency: EventFrequency.wild), 'h', 5000);
      final s = EventRules.forceStart(s0, EventKind.drought);
      expect(foodOf(s, 'h'), 3500);
      expect(s.events.choices, isEmpty);
    });

    test('advice names only what can be done, or what is missing if nothing can', () {
      final s0 = world(frequency: EventFrequency.wild, extra: [farm(2, 0)]);
      int? start;
      for (var r = 70; r < 300 && start == null; r++) {
        final p = EventRules.plan(s0, r);
        if (p?.kind == EventKind.drought) start = r;
      }
      final f = EventRules.upcoming(s0.copyWith(turn: start! - 2), 'h').firstWhere((x) => x.kind == EventKind.drought);
      final lone = EventRules.advice(s0, 'h', f);
      expect(lone.every((a) => !a.possible), isTrue, reason: 'nothing possible: the missing things are listed');
      expect(lone.map((a) => a.kind), containsAll([AdviceKind.buildGranary, AdviceKind.useMarket]));
      final withMarket = world(
          frequency: EventFrequency.wild, extra: [Building.create(BuildingType.market, pos(1, 1), ownerID: 'h')]);
      final some = EventRules.advice(withMarket, 'h', f);
      expect(some.map((a) => a.kind), [AdviceKind.useMarket]);
      expect(some.single.possible, isTrue);
    });
  });

  group('rich harvest', () {
    test('+30% on the yield for five rounds in the region', () {
      final base = world(extra: [farm(2, 0), farm(3, 0), farm(60, 0)]);
      final normal = UpkeepRules.foodIncome(base, 'h');
      final per = normal ~/ 3;
      final rich = EventRules.forceStart(base, EventKind.richHarvest);
      expect(UpkeepRules.foodIncome(rich, 'h'), 2 * (per * 1.3).round() + per);
      final e = rich.events.effects.firstWhere((x) => x.player == 'h');
      expect(e.end - e.start + 1, EventRules.harvestRounds);
      expect(foodOf(rich, 'h'), foodOf(base, 'h'));
    });
  });

  group('plague', () {
    GameState plague(GameState s) => EventRules.forceStart(s, EventKind.plague);

    test('units near the army lose 20%, 15% with medicine, 10% with modern medicine, never below 1', () {
      final soldier = unit(UnitType.soldierTroop, 5, 0);
      final far = unit(UnitType.soldierTroop, 40, 40);
      final weak = find(world(units: [soldier]), soldier.id)!;
      expect(weak.maxHealth, greaterThan(10));
      for (final (techs, pct) in [
        (<String>{}, 20),
        ({'medicine'}, 15),
        ({'medicine', 'modern_medicine'}, 10),
      ]) {
        final s = plague(world(units: [soldier, far]).copyWith(research: {'h': PlayerResearch(completed: techs)}));
        final hit = find(s, soldier.id)!;
        expect(hit.currentHealth, soldier.maxHealth - (soldier.maxHealth * pct / 100).round(), reason: 'with $techs');
        expect(find(s, far.id)!.currentHealth, far.maxHealth, reason: 'outside the radius');
      }
    });

    test('a unit with one health point keeps it', () {
      final u = unit(UnitType.soldierTroop, 1, 1);
      final one = u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 1));
      final s = plague(world(units: [one]));
      expect(find(s, one.id)!.currentHealth, 1);
    });

    test('boats and units on a boat are not hurt; the AI player is hit in its own region', () {
      final boat = unit(UnitType.fishingBoat, 1, 0);
      final theirs = unit(UnitType.soldierTroop, 201, 0, owner: 'c');
      final s = plague(world(units: [boat, theirs]));
      expect(find(s, boat.id)!.currentHealth, boat.maxHealth);
      expect(find(s, theirs.id)!.currentHealth, lessThan(theirs.maxHealth));
    });

    test('no recovery away from cities while it runs, more in a city with housing', () {
      GameState hurt(GameState s, Unit u, int health) => s.copyWith(units: [
            for (final x in s.units)
              if (x.id == u.id) x.copyWith(combatCapability: x.combatCapability!.copyWith(currentHealth: health)) else x
          ]);
      // Modern medicine heals anywhere in the field: not during a plague.
      final field = unit(UnitType.soldierTroop, 30, 30);
      final home = unit(UnitType.soldierTroop, 0, 1);
      final research = {'h': const PlayerResearch(completed: {'medicine', 'modern_medicine'})};
      final lib = Building.create(BuildingType.library, pos(-1, -1), ownerID: 'h');
      var s = world(frequency: EventFrequency.off, units: [field, home], extra: [lib]).copyWith(research: research);
      s = hurt(hurt(s, field, 10), home, 10);
      final calm = s.nextTurn();
      expect(find(calm, field.id)!.currentHealth, greaterThan(10), reason: 'modern medicine heals in the field');
      final sick = plague(s);
      // plague() hurts the units inside the region; set them again to compare.
      var p = hurt(hurt(sick, field, 10), home, 10);
      final after = p.nextTurn();
      expect(find(after, field.id)!.currentHealth, 10, reason: 'no healing away from a city in a plague');
      final normalHome = find(calm, home.id)!.currentHealth - 10;
      final sickHome = find(after, home.id)!.currentHealth - 10;
      expect(sickHome, normalHome, reason: 'in a city it heals as ever without housing');
      // With housing in the city: ten points of the share more.
      final housed = world(
          frequency: EventFrequency.off, units: [home], extra: [lib, Building.create(BuildingType.housing, pos(1, 1), ownerID: 'h')])
          .copyWith(research: research);
      var h = hurt(plague(housed), home, 10);
      final housedAfter = h.nextTurn();
      final gain = find(housedAfter, home.id)!.currentHealth - 10;
      expect(gain, greaterThan(sickHome));
      expect(gain, (home.maxHealth * (0.3 + EventRules.plagueHousingBonus)).round());
    });

    test('cities do not grow during a plague', () {
      final s = plague(world(units: [unit(UnitType.soldierTroop, 2, 0)]));
      final city = s.buildings.firstWhere((b) => b.type == BuildingType.cityCenter && b.ownerID == 'h');
      final res = ActionResult.fail(s, ActionError.plague);
      expect(BuildRules.cityUpgradeError(s, 'h', city as CityCenter), res.error);
      final over = s.copyWith(turn: s.turn + EventRules.plagueRounds);
      expect(BuildRules.cityUpgradeError(EventRules.endOfRound(over), 'h', city), isNot(ActionError.plague));
    });
  });

  group('finds', () {
    GameState withLibrary(GameState s) => s.copyWith(buildings: [
          ...s.buildings,
          Building.create(BuildingType.library, pos(1, 1), ownerID: 'h'),
        ]);

    FindSite site(GameState s) => s.events.sites.firstWhere((x) => x.player == 'h');

    test('a ruin lies 14 to 24 tiles from the capital, out of sight, on walkable ground', () {
      for (var seed = 1; seed <= 12; seed++) {
        final s = EventRules.forceStart(world(seed: seed), EventKind.find);
        final r = site(s);
        final d = pos(r.x, r.y).manhattanDistance(pos(0, 0));
        expect(d, inInclusiveRange(EventRules.ruinMin, EventRules.ruinMax));
        expect(s.map.getTile(pos(r.x, r.y)).isWalkable, isTrue);
        expect(r.seen, isFalse);
        expect(EventRules.visibleSites(s, 'h'), isEmpty, reason: 'unexplored');
      }
    });

    test('the same world puts the ruin in the same place, with no id drawn', () {
      final w1 = world(), w2 = world();
      final calls = GameRng.idCalls;
      final a = EventRules.forceStart(w1, EventKind.find);
      final b = EventRules.forceStart(w2, EventKind.find);
      expect(site(a), site(b));
      expect(GameRng.idCalls, calls);
    });

    test('a unit on the ruin finds a technology of its own era, not researched, not running, gap allowed', () {
      var s = withLibrary(EventRules.forceStart(world(), EventKind.find));
      final r = site(s);
      final eraOne = TechTree.standard.technologies.where((t) => t.era == 1 && t.implemented).take(4).map((t) => t.id).toSet();
      s = s.copyWith(research: {'h': PlayerResearch(completed: eraOne, active: const {'u': ActiveResearch('writing', 3)})});
      expect(EventRules.eraOf(s, 'h'), 1);
      final scout = unit(UnitType.rider, r.x, r.y);
      s = s.copyWith(units: [...s.units, scout]);
      s = EventRules.afterCommand(s);
      expect(s.events.sites.where((x) => x.player == 'h'), isEmpty, reason: 'taken');
      final got = s.researchOf('h').completed.difference(eraOne);
      expect(got, hasLength(1));
      final tech = TechTree.standard.byId(got.single)!;
      expect(tech.era, 1);
      expect(tech.implemented, isTrue);
      expect(tech.id, isNot('writing'), reason: 'not the one running');
      final entry = s.events.log.last;
      expect(entry.phase, 'found');
      expect(entry.detail, tech.id);
    });

    test('the gap in the tree is allowed: a technology whose prerequisites are missing', () {
      var seen = false;
      for (var seed = 1; seed <= 30 && !seen; seed++) {
        var s = withLibrary(EventRules.forceStart(world(seed: seed), EventKind.find));
        final r = site(s);
        s = s.copyWith(units: [...s.units, unit(UnitType.rider, r.x, r.y)]);
        s = EventRules.afterCommand(s);
        final id = s.researchOf('h').completed.single;
        final t = TechTree.standard.byId(id)!;
        if (t.requires.any((q) => !s.researchOf('h').completed.contains(q))) seen = true;
      }
      expect(seen, isTrue);
    });

    test('the era is the highest one anything was researched in; none left means lower eras', () {
      final s = world();
      final era2 = TechTree.standard.technologies.firstWhere((t) => t.era == 2);
      final one = s.copyWith(research: {'h': PlayerResearch(completed: {era2.id})});
      expect(EventRules.eraOf(one, 'h'), 2);
      for (var i = 0; i < 20; i++) {
        final pick = EventRules.pickFind(one, 'h', 'ruin_$i')!;
        expect(pick.era, 2);
        expect(pick.id, isNot(era2.id));
      }
    });

    test('without a library the find gives materials instead of a technology', () {
      var s = EventRules.forceStart(world(), EventKind.find);
      final r = site(s);
      final before = s.getPlayerResources('h').getAmount(ResourceType.wood);
      s = s.copyWith(units: [...s.units, unit(UnitType.rider, r.x, r.y)]);
      s = EventRules.afterCommand(s);
      expect(s.researchOf('h').completed, isEmpty);
      expect(s.getPlayerResources('h').getAmount(ResourceType.wood), before + 150);
      expect(s.events.log.last.detail, 'resources');
    });

    test('a ruin that was seen stays known; a ruin of another player is not found by mine', () {
      var s = EventRules.forceStart(world(), EventKind.find);
      final mine = site(s);
      expect(s.events.sites.any((x) => x.player == 'c'), isTrue);
      final c = s.events.sites.firstWhere((x) => x.player == 'c');
      s = s.copyWith(units: [...s.units, unit(UnitType.rider, c.x, c.y)]);
      s = EventRules.afterCommand(s);
      expect(s.events.sites.any((x) => x.id == mine.id), isTrue);
      // A scout comes within sight of mine.
      s = s.copyWith(units: [...s.units, unit(UnitType.rider, mine.x + 5, mine.y)]);
      s = EventRules.afterCommand(s);
      expect(site(s).seen, isTrue);
      expect(EventRules.visibleSites(s, 'h'), hasLength(1));
    });
  });

  group('the magic sword', () {
    FindSite sword(GameState s) => s.events.sites.firstWhere((x) => x.kind == EventKind.sword);

    GameState forced() => EventRules.forceStart(world(), EventKind.sword);

    test('only for human players', () {
      final s = forced();
      expect(s.events.sites.where((x) => x.kind == EventKind.sword).map((x) => x.player), ['h']);
    });

    test('only a commander takes it up', () {
      var s = forced();
      final r = sword(s);
      s = s.copyWith(units: [...s.units, unit(UnitType.rider, r.x, r.y), unit(UnitType.soldierTroop, r.x, r.y)]);
      s = EventRules.afterCommand(s);
      expect(sword(s).carrier, isNull);
      final cmd = unit(UnitType.commander, r.x, r.y);
      s = s.copyWith(units: [...s.units, cmd]);
      s = EventRules.afterCommand(s);
      expect(sword(s).carrier, cmd.id);
      expect(sword(s).until, s.turn + EventRules.swordRounds - 1);
    });

    test('doubles the attack within three tiles of the commander, for 15 rounds', () {
      var s = forced();
      final r = sword(s);
      final cmd = unit(UnitType.commander, r.x, r.y);
      final near = unit(UnitType.soldierTroop, r.x + 3, r.y);
      final far = unit(UnitType.soldierTroop, r.x + 4, r.y);
      final foreign = unit(UnitType.soldierTroop, r.x + 1, r.y, owner: 'c');
      s = s.copyWith(units: [...s.units, cmd, near, far, foreign]);
      s = EventRules.afterCommand(s);
      expect(EventRules.attackFactor(s, cmd), 2.0);
      expect(EventRules.attackFactor(s, near), 2.0);
      expect(EventRules.attackFactor(s, far), 1.0);
      expect(EventRules.attackFactor(s, foreign), 1.0);
      // The damage of one attack doubles.
      final victim = unit(UnitType.soldierTroop, r.x + 4, r.y, owner: 'c');
      final withSword = s.withEveryoneAtWar().copyWith(units: [...s.units, victim]);
      final withoutSword = withSword.copyWith(events: GameEvents.none);
      final hit = CombatSystem.performAttack(withSword, near, victim);
      final plain = CombatSystem.performAttack(withoutSword, near, victim);
      final dealt = victim.currentHealth - find(hit, victim.id)!.currentHealth;
      final base = victim.currentHealth - find(plain, victim.id)!.currentHealth;
      expect(dealt, greaterThan(base));
      expect((dealt / base), closeTo(2.0, 0.35));
      // After 15 rounds it is over.
      var later = s.copyWith(turn: s.turn + EventRules.swordRounds);
      expect(EventRules.attackFactor(later, near), 1.0);
      later = EventRules.endOfRound(later);
      expect(later.events.sites.where((x) => x.kind == EventKind.sword), isEmpty);
    });

    test('when the commander dies the sword stays lying with its time left', () {
      var s = forced();
      final r = sword(s);
      final cmd = unit(UnitType.commander, r.x, r.y);
      s = s.copyWith(units: [...s.units, cmd]);
      s = EventRules.afterCommand(s);
      final comrade = unit(UnitType.soldierTroop, r.x + 1, r.y);
      s = s.copyWith(units: [...s.units, comrade], turn: s.turn + 5);
      expect(EventRules.attackFactor(s, comrade), 2.0);
      s = s.copyWith(units: [for (final u in s.units) if (u.id != cmd.id) u]);
      expect(EventRules.attackFactor(s, comrade), 1.0, reason: 'the bearer is gone');
      s = EventRules.afterCommand(s);
      final lying = sword(s);
      expect(lying.carrier, isNull);
      expect((lying.x, lying.y), (r.x, r.y));
      expect(lying.left, EventRules.swordRounds - 5);
      // Another commander takes it up and has what is left.
      final other = unit(UnitType.commander, r.x, r.y);
      s = s.copyWith(units: [...s.units, other]);
      s = EventRules.afterCommand(s);
      expect(sword(s).carrier, other.id);
      expect(sword(s).until, s.turn + EventRules.swordRounds - 5 - 1);
    });

    test('the sword follows its bearer', () {
      var s = forced();
      final r = sword(s);
      final cmd = unit(UnitType.commander, r.x, r.y);
      s = EventRules.afterCommand(s.copyWith(units: [...s.units, cmd]));
      final moved = cmd.copyWith(position: pos(r.x + 2, r.y + 1));
      s = s.copyWith(units: [for (final u in s.units) if (u.id == cmd.id) moved else u]);
      s = EventRules.afterCommand(s);
      expect((sword(s).x, sword(s).y), (r.x + 2, r.y + 1));
      expect(EventRules.swordOf(s, 'h')?.carrier, cmd.id);
    });
  });

  group('the game stays as it was, and is saved', () {
    test('a state with events survives JSON, and one without the keys loads', () {
      var s = EventRules.forceStart(world(extra: [farm(2, 0)]), EventKind.drought);
      s = EventRules.forceStart(s, EventKind.find);
      s = EventRules.forceStart(s, EventKind.sword);
      s = s.copyWith(events: s.events.copyWith(choices: {'drought@71|h': 'sitOut'}));
      final json = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
      expect(json['eventFrequency'], 'normal');
      final back = GameState.fromJson(json);
      expect(back.eventFrequency, EventFrequency.normal);
      expect(back.events, s.events);
      expect(back.toJson().toString(), s.toJson().toString());
      // A game without events writes no key for them.
      final plain = world(frequency: EventFrequency.off).toJson();
      expect(plain.containsKey('eventFrequency'), isFalse);
      expect(plain.containsKey('events'), isFalse);
      final old = GameState.fromJson(plain);
      expect(old.eventFrequency, EventFrequency.off);
      expect(old.events, GameEvents.none);
    });

    test('the log is left out of the checksum', () {
      final s = EventRules.forceStart(world(), EventKind.drought);
      expect(s.events.log, isNotEmpty);
      final without = s.toJson(withView: false)['events'] as Map<String, dynamic>;
      expect(without.containsKey('log'), isFalse);
      expect((s.toJson()['events'] as Map<String, dynamic>).containsKey('log'), isTrue);
    });

    test('a game with events off is byte for byte what it was', () {
      GameRng.seed(9);
      var a = world(frequency: EventFrequency.off, extra: [farm(2, 0)], units: [unit(UnitType.soldierTroop, 3, 3)]);
      var b = a.copyWith();
      for (var i = 0; i < 60; i++) {
        a = a.nextTurn();
        b = b.nextTurn();
      }
      expect(jsonEncode(a.toJson()), jsonEncode(b.toJson()));
      expect(a.events, GameEvents.none);
      expect(a.toJson().containsKey('events'), isFalse);
      expect(GameRecorder.checksum(a), GameRecorder.checksum(b));
    });

    test('the same game with events on plays out the same twice', () {
      GameState play() {
        var s = world(turn: 2, frequency: EventFrequency.wild, extra: [farm(2, 0), farm(3, 1)], units: [unit(UnitType.soldierTroop, 3, 3)]);
        s = withFood(s, 'h', 100000);
        for (var i = 0; i < 120; i++) {
          s = s.nextTurn();
        }
        return s;
      }

      final a = play(), b = play();
      expect(jsonEncode(a.events.toJson()), jsonEncode(b.events.toJson()));
      expect(foodOf(a, 'h'), foodOf(b, 'h'));
      expect(a.events.log, isNotEmpty);
    });

    test('commands: ChooseEventOption goes through the codec', () {
      const c = ChooseEventOption('h', 'drought@71|h', 'buyFood');
      final json = CommandCodec.toJson(c);
      expect(json['type'], 'chooseEventOption');
      final back = CommandCodec.fromJson(jsonDecode(jsonEncode(json)) as Map<String, dynamic>) as ChooseEventOption;
      expect((back.playerId, back.eventKey, back.option), ('h', 'drought@71|h', 'buyFood'));
      expect(() => CommandCodec.fromJson({'type': 'chooseEventOption', 'playerId': 'h'}), throwsA(isA<CommandParseException>()));
    });
  });
}
