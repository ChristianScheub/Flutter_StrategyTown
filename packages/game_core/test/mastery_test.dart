import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/tactics.dart';
import 'package:game_core/src/models/combat/combat_system.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

Set<String> upToEra(int era) => {
      for (final t in TechTree.standard.technologies)
        if (t.era <= era) t.id
    };

/// 'player' (human) and 'ai_player' with a library and [universities] universities each.
GameState world({
  Set<String> mine = const {},
  Map<MasteryLine, int> mastery = const {},
  int universities = 2,
  List<Unit> units = const [],
  List<Building> extra = const [],
  bool library = true,
  int resources = 100000000,
}) {
  assert(resources >= 0);
  var map = TileMap(seed: 1);
  for (var x = -8; x <= 8; x++) {
    for (var y = -8; y <= 8; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: units,
        buildings: [
          Building.create(BuildingType.cityCenter, pos(7, 6),
              ownerID: 'player'),
          Building.create(BuildingType.cityCenter, pos(-7, -6),
              ownerID: 'ai_player'),
          if (library)
            Building.create(BuildingType.library, pos(7, 7), ownerID: 'player'),
          for (var i = 0; i < universities; i++)
            Building.create(BuildingType.university, pos(5 - i, 5),
                ownerID: 'player'),
          ...extra,
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        research: {'player': PlayerResearch(completed: mine, mastery: mastery)},
      );
  var res = ResourcesCollection.empty();
  for (final t in ResourceType.values) {
    res = res.add(t, resources);
  }
  return s.updatePlayerResources('player', res);
}

String uni(GameState s, int i) => s.buildings
    .where((b) => b.ownerID == 'player' && b.type == BuildingType.university)
    .toList()[i]
    .id;

GameState tick(GameState s, [int n = 1]) {
  for (var i = 0; i < n; i++) {
    s = ResearchRules.advance(s);
  }
  return s;
}

GameState buy(GameState s, MasteryLine line, {int? level}) {
  final r = MasteryRules.buy(s, 'player', line, level: level);
  expect(r.ok, isTrue, reason: '${line.name}: ${r.error}');
  return r.state;
}

void main() {
  setUp(() => GameRng.seed(1));

  group('lines and the unit table', () {
    test('every fighting unit type has a line, civilians have none', () {
      expect(MasteryRules.lineOf(UnitType.soldierTroop), MasteryLine.infantry);
      expect(MasteryRules.lineOf(UnitType.mercenary), MasteryLine.infantry);
      expect(MasteryRules.lineOf(UnitType.archer), MasteryLine.ranged);
      expect(MasteryRules.lineOf(UnitType.musketeer), MasteryLine.ranged);
      expect(MasteryRules.lineOf(UnitType.rider), MasteryLine.cavalry);
      expect(MasteryRules.lineOf(UnitType.knight), MasteryLine.cavalry);
      expect(MasteryRules.lineOf(UnitType.dragoon), MasteryLine.cavalry);
      expect(MasteryRules.lineOf(UnitType.ram), MasteryLine.siege);
      expect(MasteryRules.lineOf(UnitType.cannon), MasteryLine.siege);
      expect(MasteryRules.lineOf(UnitType.virtualTower),
          MasteryLine.fortification);
      expect(MasteryRules.lineOf(UnitType.tank), MasteryLine.armour);
      expect(MasteryRules.lineOf(UnitType.warship), MasteryLine.navy);
      expect(MasteryRules.lineOf(UnitType.fighter), MasteryLine.air);
      for (final t in [
        UnitType.settler,
        UnitType.farmer,
        UnitType.lumberjack,
        UnitType.miner,
        UnitType.architect,
        UnitType.commander
      ]) {
        expect(MasteryRules.lineOf(t), isNull, reason: t.name);
      }
      // Every unit with a combat value is in a line (but the commander).
      for (final t in UnitType.values) {
        final spec = UnitSpecs.of(t);
        if (spec.attack > 0 && t != UnitType.commander)
          expect(MasteryRules.lineOf(t), isNotNull, reason: t.name);
      }
      // The machine-gun team, the anti-tank gun and the mobile flak join the ranged line (arsenal concept, 6.3: the order of UnitType),
      // the pikeman the infantry line and the tank destroyer the armour line.
      expect(MasteryRules.unitsOf(MasteryLine.ranged), [
        UnitType.archer,
        UnitType.musketeer,
        UnitType.machineGunTeam,
        UnitType.antiTankGun,
        UnitType.mobileFlak
      ]);
      expect(MasteryRules.unitsOf(MasteryLine.infantry), [
        UnitType.soldierTroop,
        UnitType.mercenary,
        UnitType.pikeman,
        UnitType.specialForces,
        UnitType.marines,
        UnitType.legionary,
        UnitType.partisan,
        UnitType.motorizedInfantry
      ]);
      // Stage 12: the heavy tank, the light tank and the mechanised infantry join the armour line (6.3: they are `armour` units), the
      // rocket launcher and the self-propelled gun the siege line, the marines the infantry line and the carrier the navy line.
      expect(MasteryRules.unitsOf(MasteryLine.siege), [
        UnitType.ram,
        UnitType.cannon,
        UnitType.rocketLauncher,
        UnitType.selfPropelledGun,
        UnitType.catapult,
        UnitType.howitzer,
        UnitType.gasArtillery
      ]);
    });

    test(
        'only units that fight are in a line: no unarmed boat or plane in navy and air',
        () {
      const unarmed = [
        UnitType.scoutBoat,
        UnitType.fishingBoat,
        UnitType.minelayer,
        UnitType.minesweeper,
        UnitType.scoutPlane,
        UnitType.transportPlane,
      ];
      for (final t in unarmed) {
        expect(
            UnitFactory.createUnit(t, pos(0, 0), ownerID: 'player')
                .isCombatUnit,
            isFalse,
            reason: t.name);
        expect(MasteryRules.lineOf(t), isNull, reason: t.name);
        for (final l in MasteryLine.values) {
          expect(MasteryRules.unitsOf(l), isNot(contains(t)),
              reason: '${l.name}: ${t.name}');
        }
      }
      // And the other way round: every unit of a line fights (the tower is no unit that can be built).
      for (final t in UnitType.values) {
        if (MasteryRules.lineOf(t) == null || t == UnitType.virtualTower)
          continue;
        expect(
            UnitFactory.createUnit(t, pos(0, 0), ownerID: 'player')
                .isCombatUnit,
            isTrue,
            reason: t.name);
      }
      expect(
          MasteryRules.unitsOf(MasteryLine.navy),
          unorderedEquals([
            UnitType.warship,
            UnitType.cruiser,
            UnitType.galleon,
            UnitType.flakCruiser,
            UnitType.submarine,
            UnitType.destroyer,
            UnitType.nuclearSubmarine,
            UnitType.carrier,
            UnitType.galley,
          ]));
      expect(
          MasteryRules.unitsOf(MasteryLine.air),
          unorderedEquals([
            UnitType.fighter,
            UnitType.bomber,
            UnitType.patrolBomber,
            UnitType.paratrooper,
            UnitType.attackHelicopter,
            UnitType.stealthFighter,
            UnitType.stealthBomber,
            UnitType.airship,
            UnitType.jetFighter,
            UnitType.jetBomber,
            UnitType.heavyBomber,
            UnitType.strikeFighter,
            UnitType.aswHelicopter
          ]));
      // The status lists the same units, so the screens count only these.
      final s = world();
      expect(MasteryRules.status(s, 'player', MasteryLine.navy).units,
          isNot(contains(UnitType.fishingBoat)));
      expect(MasteryRules.status(s, 'player', MasteryLine.air).units,
          isNot(contains(UnitType.transportPlane)));
    });

    test('all eight lines can be bought, armour, navy and air too', () {
      final s = world();
      for (final l in MasteryLine.values) {
        expect(MasteryRules.info(l).available, isTrue, reason: l.name);
        expect(MasteryRules.status(s, 'player', l).canBuy, isTrue,
            reason: l.name);
        expect(MasteryRules.giftLines(s, 'player'), contains(l),
            reason: l.name);
      }
      expect(MasteryRules.unitsOf(MasteryLine.armour), [
        UnitType.tank,
        UnitType.tankDestroyer,
        UnitType.heavyTank,
        UnitType.lightTank,
        UnitType.mechanizedInfantry,
        UnitType.armouredCar
      ]);
      expect(
          MasteryRules.unitsOf(MasteryLine.navy), contains(UnitType.warship));
      expect(MasteryRules.unitsOf(MasteryLine.air), contains(UnitType.fighter));
      // The new lines take a university like the others and finish after their rounds.
      for (final l in [MasteryLine.armour, MasteryLine.navy, MasteryLine.air]) {
        final bought = tick(buy(s, l), 5);
        expect(bought.researchOf('player').levelOf(l), 1, reason: l.name);
      }
    });
  });

  group('bonuses', () {
    test('+8% per level up to 10, +2% per tail level', () {
      expect(MasteryRules.shareAt(0), 0);
      expect(MasteryRules.shareAt(1), closeTo(0.08, 1e-12));
      expect(MasteryRules.shareAt(10), closeTo(0.80, 1e-12));
      expect(MasteryRules.shareAt(11), closeTo(0.82, 1e-12));
      expect(MasteryRules.shareAt(30), closeTo(1.20, 1e-12));
    });

    test('mastery is added to the technology bonus in one sum', () {
      // Bronze weapons (+15%) and a level 3 of infantry (+24%).
      final s =
          world(mine: {'bronze_weapons'}, mastery: {MasteryLine.infantry: 3});
      expect(ResearchRules.attackBonus(s, 'player', UnitType.soldierTroop),
          closeTo(0.15 + 0.24, 1e-12));
      expect(ResearchRules.healthBonus(s, 'player', UnitType.soldierTroop),
          closeTo(0.24, 1e-12));
      // Another line is not touched, a player without mastery neither.
      expect(ResearchRules.attackBonus(s, 'player', UnitType.archer), 0);
      expect(
          ResearchRules.attackBonus(s, 'ai_player', UnitType.soldierTroop), 0);
      // The sum changes with the level at once (no stale cache).
      final more = s.copyWith(research: {
        'player':
            s.researchOf('player').copyWith(mastery: {MasteryLine.infantry: 4})
      });
      expect(ResearchRules.attackBonus(more, 'player', UnitType.soldierTroop),
          closeTo(0.15 + 0.32, 1e-12));
    });

    test('technologies and mastery together stop at +150% attack', () {
      final all = {for (final t in TechTree.standard.technologies) t.id};
      final tech = ResearchRules.techAttackBonus(
          world(mine: all), 'player', UnitType.soldierTroop);
      expect(tech, closeTo(0.35, 1e-12));
      final s = world(mine: all, mastery: {MasteryLine.infantry: 30});
      expect(ResearchRules.attackBonus(s, 'player', UnitType.soldierTroop),
          MasteryRules.attackCap);
      // Just below the cap the sum is exact: 35% + level 10 (80%) = 115%.
      final s10 = world(mine: all, mastery: {MasteryLine.infantry: 10});
      expect(ResearchRules.attackBonus(s10, 'player', UnitType.soldierTroop),
          closeTo(1.15, 1e-12));
      // Health has no cap: the technologies (drill, and robotics of era VI) and the whole of the mastery (level 30: 120%).
      final techHealth = ResearchRules.techHealthBonus(
          world(mine: all), 'player', UnitType.soldierTroop);
      expect(techHealth, closeTo(0.1 + 0.1, 1e-12),
          reason: 'drill +10% and robotics +10%');
      expect(ResearchRules.healthBonus(s, 'player', UnitType.soldierTroop),
          closeTo(techHealth + 1.2, 1e-12));
    });

    test(
        'fortification is the tower damage, siege adds damage against buildings',
        () {
      final s =
          world(mastery: {MasteryLine.fortification: 5, MasteryLine.siege: 5});
      final r = s.researchOf('player');
      expect(ResearchRules.attackBonus(s, 'player', UnitType.virtualTower),
          closeTo(0.4, 1e-12));
      expect(MasteryRules.towerHealthBonus(r), closeTo(0.4, 1e-12));
      expect(MasteryRules.wallHealthBonus(r), closeTo(0.4, 1e-12));
      expect(MasteryRules.buildingDamageBonus(r), closeTo(0.4, 1e-12));
      expect(MasteryRules.effectAt(MasteryLine.fortification, 5).towerDamage,
          closeTo(0.4, 1e-12));
      expect(MasteryRules.effectAt(MasteryLine.infantry, 5).towerDamage, 0);
    });
  });

  group('costs and durations', () {
    int total(Map<ResourceType, int> c) => c.values.fold(0, (a, b) => a + b);

    test(
        'the cost is the base x3 per era x1.25 per level, then x1.08 in the tail',
        () {
      Map<ResourceType, int> inf(int l) =>
          MasteryRules.costOf(MasteryLine.infantry, l);
      expect(inf(1), {
        ResourceType.wood: 140,
        ResourceType.stone: 100,
        ResourceType.iron: 110
      });
      expect(inf(2), {
        ResourceType.wood: 175,
        ResourceType.stone: 125,
        ResourceType.iron: 138
      });
      expect(inf(3), {
        ResourceType.wood: 656,
        ResourceType.stone: 469,
        ResourceType.iron: 516
      });
      expect(inf(10), {
        ResourceType.wood: 84490,
        ResourceType.stone: 60350,
        ResourceType.iron: 66385
      });
      expect(inf(11), {
        ResourceType.wood: 91249,
        ResourceType.stone: 65178,
        ResourceType.iron: 71696
      });
      expect(inf(30), {
        ResourceType.wood: 393808,
        ResourceType.stone: 281284,
        ResourceType.iron: 309421
      });
      // The other lines start at their technology's cost.
      expect(MasteryRules.costOf(MasteryLine.ranged, 1)[ResourceType.iron], 90);
      expect(
          MasteryRules.costOf(MasteryLine.cavalry, 1)[ResourceType.wood], 150);
      expect(
          MasteryRules.costOf(MasteryLine.siege, 1)[ResourceType.stone], 110);
      expect(
          MasteryRules.costOf(MasteryLine.fortification, 1)[ResourceType.stone],
          200);
      // Every level costs more than the one before; a level of the tail 8% more.
      for (final i in MasteryRules.lines) {
        for (var l = 2; l <= 30; l++) {
          expect(total(MasteryRules.costOf(i.line, l)),
              greaterThan(total(MasteryRules.costOf(i.line, l - 1))),
              reason: '${i.name} $l');
        }
      }
      expect(total(inf(21)) / total(inf(20)), closeTo(1.08, 0.001));
    });

    test(
        'totals: level 10 about 3 rounds of a computer player at round 226, level 30 about 1 million',
        () {
      final inf10 = total(MasteryRules.costOf(MasteryLine.infantry, 10));
      expect(inf10, 211225);
      expect(
          inf10 / 73000,
          inInclusiveRange(
              1.0, 3.5)); // computer player income 73k at round 226
      expect(total(MasteryRules.costOf(MasteryLine.infantry, 30)),
          inInclusiveRange(500000, 1500000));
      var tenLevels = 0;
      for (var l = 1; l <= 10; l++) {
        tenLevels += total(MasteryRules.costOf(MasteryLine.infantry, l));
      }
      expect(tenLevels, 483099);
      // Nothing comes near the store limit.
      for (final i in MasteryRules.lines) {
        for (var l = 1; l <= 30; l++) {
          for (final v in MasteryRules.costOf(i.line, l).values) {
            expect(v, lessThan(Resource.maxAmount ~/ 100));
          }
        }
      }
    });

    test(
        'durations: 5 to 6 rounds in the first era up to 12 to 14 in the last, 12 to 14 in the tail',
        () {
      expect([for (var l = 1; l <= 10; l++) MasteryRules.baseTurnsOf(l)],
          [5, 6, 7, 8, 8, 10, 10, 12, 12, 14]);
      expect([for (var l = 11; l <= 16; l++) MasteryRules.baseTurnsOf(l)],
          [12, 13, 14, 12, 13, 14]);
      for (var l = 11; l <= 30; l++) {
        expect(MasteryRules.baseTurnsOf(l), inInclusiveRange(12, 14));
      }
    });

    test('writing and the great library shorten a level, never below 2 rounds',
        () {
      final plain = world();
      expect(MasteryRules.turnsFor(plain, 'player', 1), 5);
      final writing = world(mine: {'writing'});
      final saved = ResearchRules.turnsSaved(writing, 'player');
      expect(saved, greaterThan(0));
      expect(MasteryRules.turnsFor(writing, 'player', 1), 5 - saved);
      expect(MasteryRules.turnsFor(writing, 'player', 14), 12 - saved);
    });
  });

  group('caps by era', () {
    test('two levels per era, 2 to 10', () {
      expect([for (var e = 1; e <= 5; e++) MasteryRules.eraCap(e)],
          [2, 4, 6, 8, 10]);
      expect([for (var l = 1; l <= 10; l++) MasteryRules.tierOf(l)],
          [1, 1, 2, 2, 3, 3, 4, 4, 5, 5]);
      for (var era = 1; era <= 5; era++) {
        final s = world(mine: upToEra(era - 1));
        expect(EraRules.eraOf(s, 'player'), era);
        var cur = s;
        for (var l = 1; l <= MasteryRules.eraCap(era); l++) {
          cur = buy(cur, MasteryLine.infantry);
          cur = tick(cur, 14);
          expect(cur.researchOf('player').levelOf(MasteryLine.infantry), l);
        }
        expect(MasteryRules.status(cur, 'player', MasteryLine.infantry).blocker,
            era == 5 ? isNull : ActionError.masteryCapReached);
        expect(MasteryRules.buy(cur, 'player', MasteryLine.infantry).error,
            era == 5 ? isNull : ActionError.masteryCapReached);
      }
    });

    test('a level takes its rounds, the bonus comes when it is done', () {
      var s = buy(world(), MasteryLine.infantry);
      expect(ResearchRules.attackBonus(s, 'player', UnitType.soldierTroop), 0);
      s = tick(s, 4);
      expect(s.researchOf('player').levelOf(MasteryLine.infantry), 0);
      s = tick(s);
      expect(s.researchOf('player').levelOf(MasteryLine.infantry), 1);
      expect(ResearchRules.attackBonus(s, 'player', UnitType.soldierTroop),
          closeTo(0.08, 1e-12));
      expect(s.researchOf('player').masteryActive, isEmpty);
    });
  });

  group('the tail', () {
    test('levels 11 to 30 need level 10, have no era cap and stop at 30', () {
      // Era I only: level 10 is not reachable by buying, the tail is not either.
      final low = world(mastery: {MasteryLine.infantry: 9});
      expect(
          MasteryRules.buy(low, 'player', MasteryLine.infantry, level: 11)
              .error,
          ActionError.masteryTailNeedsTen);
      expect(
          MasteryRules.buy(low, 'player', MasteryLine.infantry, level: 12)
              .error,
          ActionError.masteryTailNeedsTen);
      expect(MasteryRules.buy(low, 'player', MasteryLine.infantry).error,
          ActionError.masteryCapReached);
      // At level 10 the next level is bought in era I already.
      var s = world(mastery: {MasteryLine.infantry: 10});
      expect(EraRules.eraOf(s, 'player'), 1);
      expect(MasteryRules.status(s, 'player', MasteryLine.infantry).canBuy,
          isTrue);
      expect(
          MasteryRules.buy(s, 'player', MasteryLine.infantry, level: 12).error,
          ActionError.masteryWrongLevel);
      s = buy(s, MasteryLine.infantry, level: 11);
      expect(s.researchOf('player').masteryActive.values.single.level, 11);
      s = tick(s, 12);
      expect(s.researchOf('player').levelOf(MasteryLine.infantry), 11);
      expect(ResearchRules.attackBonus(s, 'player', UnitType.soldierTroop),
          closeTo(0.82, 1e-12));
      final top = world(mastery: {MasteryLine.infantry: 30});
      expect(MasteryRules.buy(top, 'player', MasteryLine.infantry).error,
          ActionError.masteryMaxLevel);
      expect(MasteryRules.status(top, 'player', MasteryLine.infantry).nextLevel,
          isNull);
    });
  });

  group('the universities are shared with the technologies', () {
    test(
        'a level and a technology each take one university; with all busy nothing starts',
        () {
      var s = world();
      s = buy(s, MasteryLine.infantry);
      expect(ResearchRules.startResearch(s, 'player', uni(s, 0), 'tools').error,
          ActionError.universityBusy);
      final r = ResearchRules.startResearch(s, 'player', uni(s, 1), 'tools');
      expect(r.ok, isTrue);
      s = r.state;
      expect(s.researchOf('player').busyCount, 2);
      final st = MasteryRules.status(s, 'player', MasteryLine.ranged);
      expect(st.blocker, ActionError.universityBusy);
      expect(st.waitRounds, greaterThan(0));
      expect(st.reason, contains('rounds'));
      expect(MasteryRules.buy(s, 'player', MasteryLine.ranged).error,
          ActionError.universityBusy);
      // One round of the shorter work frees nothing yet; when tools (3 rounds) is done the slot is free.
      s = tick(s, 3);
      expect(
          MasteryRules.status(s, 'player', MasteryLine.ranged).canBuy, isTrue);
    });

    test(
        'one level of a line at a time, and nothing without a library or a university',
        () {
      var s = buy(world(), MasteryLine.infantry);
      expect(MasteryRules.buy(s, 'player', MasteryLine.infantry).error,
          ActionError.masteryRunning);
      expect(
          MasteryRules.buy(
                  world(library: false), 'player', MasteryLine.infantry)
              .error,
          ActionError.noLibrary);
      expect(
          MasteryRules.buy(
                  world(universities: 0), 'player', MasteryLine.infantry)
              .error,
          ActionError.noUniversity);
      expect(
          MasteryRules.buy(world(resources: 0), 'player', MasteryLine.infantry)
              .error,
          ActionError.notEnoughResources);
      s = world(resources: 1000);
      final paid = buy(s, MasteryLine.infantry);
      final before = s.getPlayerResources('player');
      final after = paid.getPlayerResources('player');
      expect(
          before.getAmount(ResourceType.wood) -
              after.getAmount(ResourceType.wood),
          140);
      expect(
          before.getAmount(ResourceType.iron) -
              after.getAmount(ResourceType.iron),
          110);
    });

    test('a university that is lost takes its level with it, the money is gone',
        () {
      var s = buy(world(), MasteryLine.infantry);
      s = s.copyWith(buildings: [
        for (final b in s.buildings)
          if (b.id != s.researchOf('player').masteryActive.keys.first) b
      ]);
      s = tick(s, 6);
      expect(s.researchOf('player').levelOf(MasteryLine.infantry), 0);
      expect(s.researchOf('player').masteryActive, isEmpty);
    });
  });

  group('the library', () {
    test(
        'losing the last library forgets the technologies but keeps the levels',
        () {
      var s = world(
          mine: {'bronze_weapons'},
          mastery: {MasteryLine.infantry: 4, MasteryLine.fortification: 2});
      s = buy(s, MasteryLine.ranged);
      s = s.copyWith(buildings: [
        for (final b in s.buildings)
          if (b.type != BuildingType.library) b
      ]);
      s = tick(s);
      final r = s.researchOf('player');
      expect(r.completed, isEmpty);
      expect(r.masteryActive, isEmpty);
      expect(r.levelOf(MasteryLine.infantry), 4);
      expect(r.levelOf(MasteryLine.fortification), 2);
      // The bonus stays: only the technology part is gone.
      expect(ResearchRules.attackBonus(s, 'player', UnitType.soldierTroop),
          closeTo(0.32, 1e-12));
      // Resuming needs a library again.
      expect(MasteryRules.buy(s, 'player', MasteryLine.ranged).error,
          ActionError.noLibrary);
    });

    test('mastery is not a technology: completed holds no mastery id', () {
      var s = buy(world(), MasteryLine.infantry);
      s = tick(s, 6);
      expect(s.researchOf('player').completed, isEmpty);
      expect(s.researchOf('player').toJson()['completed'], isEmpty);
    });
  });

  group('the gift of an era', () {
    test('entering era II to V gives one free level each, kept until chosen',
        () {
      var s = world(mine: {...upToEra(1)}.difference({'bronze_weapons'}));
      s = tick(s);
      expect(s.researchOf('player').giftsPending, 0);
      s = world(mine: upToEra(1));
      expect(EraRules.eraOf(s, 'player'), 2);
      s = tick(s);
      expect(s.researchOf('player').giftsPending, 1);
      expect(s.researchOf('player').giftEra, 2);
      // Not counted twice.
      s = tick(s, 3);
      expect(s.researchOf('player').giftsPending, 1);
      // Choosing is instant, needs no university and no library.
      final busy = buy(buy(s, MasteryLine.ranged), MasteryLine.cavalry);
      expect(busy.researchOf('player').busyCount, 2);
      final r = MasteryRules.chooseGift(busy, 'player', MasteryLine.infantry);
      expect(r.ok, isTrue);
      expect(r.state.researchOf('player').levelOf(MasteryLine.infantry), 1);
      expect(r.state.researchOf('player').giftsPending, 0);
      expect(
          MasteryRules.chooseGift(r.state, 'player', MasteryLine.infantry)
              .error,
          ActionError.noEraGift);
    });

    test(
        'a jump over eras gives one level for each, the gift respects cap and unknown lines',
        () {
      var s = tick(world(mine: upToEra(2)));
      expect(EraRules.eraOf(s, 'player'), 3);
      expect(s.researchOf('player').giftsPending, 2);
      // Armour, navy and air take a gift like any line (the result is not kept).
      for (final l in [MasteryLine.armour, MasteryLine.navy, MasteryLine.air]) {
        final g = MasteryRules.chooseGift(s, 'player', l);
        expect(g.ok, isTrue, reason: l.name);
        expect(g.state.researchOf('player').levelOf(l), 1, reason: l.name);
      }
      for (var i = 0; i < 2; i++) {
        s = MasteryRules.chooseGift(s, 'player', MasteryLine.infantry).state;
      }
      expect(s.researchOf('player').levelOf(MasteryLine.infantry), 2);
      expect(s.researchOf('player').giftsPending, 0);
      // The cap: era III allows 6, a line at 6 takes no gift.
      var capped = world(mine: upToEra(2), mastery: {MasteryLine.infantry: 6});
      capped = tick(capped).copyWith();
      expect(
          MasteryRules.chooseGift(capped, 'player', MasteryLine.infantry).error,
          ActionError.masteryCapReached);
      expect(MasteryRules.giftLines(capped, 'player'),
          isNot(contains(MasteryLine.infantry)));
      expect(MasteryRules.chooseGift(capped, 'player', MasteryLine.ranged).ok,
          isTrue);
      // A level of the line that runs now cannot be taken for free.
      var running = tick(world(mine: upToEra(1)));
      running = buy(running, MasteryLine.infantry);
      expect(
          MasteryRules.chooseGift(running, 'player', MasteryLine.infantry)
              .error,
          ActionError.masteryRunning);
    });

    test('losing the library and finding the era again gives nothing twice',
        () {
      var s = tick(world(mine: upToEra(1)));
      expect(s.researchOf('player').giftsPending, 1);
      s = MasteryRules.chooseGift(s, 'player', MasteryLine.infantry).state;
      final lost = tick(s.copyWith(buildings: [
        for (final b in s.buildings)
          if (b.type != BuildingType.library) b
      ]));
      expect(lost.researchOf('player').giftEra, 2);
      var back = lost.copyWith(buildings: [
        ...lost.buildings,
        Building.create(BuildingType.library, pos(7, 7), ownerID: 'player')
      ]);
      back = back.copyWith(research: {
        'player': back.researchOf('player').copyWith(completed: upToEra(1))
      });
      back = tick(back);
      expect(back.researchOf('player').giftsPending, 0);
      expect(back.researchOf('player').levelOf(MasteryLine.infantry), 1);
    });
  });

  group('units and buildings that exist', () {
    test(
        'health of existing and new units follows the level (additive with technologies)',
        () {
      final soldier = UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 0),
          ownerID: 'player');
      final archer =
          UnitFactory.createUnit(UnitType.archer, pos(1, 0), ownerID: 'player');
      var s = world(units: [soldier, archer]);
      final base = soldier.combatCapability!.maxHealth;
      s = buy(s, MasteryLine.infantry);
      s = tick(s, 5);
      final now = s.units.firstWhere((u) => u.id == soldier.id);
      expect(now.combatCapability!.maxHealth, (base * 1.08).round());
      expect(
          now.combatCapability!.currentHealth, now.combatCapability!.maxHealth);
      expect(
          s.units
              .firstWhere((u) => u.id == archer.id)
              .combatCapability!
              .maxHealth,
          archer.combatCapability!.maxHealth);
      // A new unit is shaped from the base with the sum.
      final fresh = ResearchRules.shapeNewUnit(
          s,
          'player',
          UnitFactory.createUnit(UnitType.soldierTroop, pos(2, 0),
              ownerID: 'player'));
      expect(fresh.combatCapability!.maxHealth, (base * 1.08).round());
    });

    test(
        'armour, navy and air: their units follow the level, unarmed boats and planes and other lines do not',
        () {
      final tank =
          UnitFactory.createUnit(UnitType.tank, pos(0, 0), ownerID: 'player');
      final warship = UnitFactory.createUnit(UnitType.warship, pos(1, 0),
          ownerID: 'player');
      final fighter = UnitFactory.createUnit(UnitType.fighter, pos(2, 0),
          ownerID: 'player');
      final para = UnitFactory.createUnit(UnitType.paratrooper, pos(3, 0),
          ownerID: 'player');
      final fishing = UnitFactory.createUnit(UnitType.fishingBoat, pos(4, 0),
          ownerID: 'player');
      final transport = UnitFactory.createUnit(
          UnitType.transportPlane, pos(5, 0),
          ownerID: 'player');
      final soldier = UnitFactory.createUnit(UnitType.soldierTroop, pos(6, 0),
          ownerID: 'player');
      final units = [tank, warship, fighter, para, fishing, transport, soldier];
      final lines = {
        MasteryLine.armour: [tank],
        MasteryLine.navy: [warship],
        MasteryLine.air: [fighter, para],
      };
      for (final e in lines.entries) {
        var s = world(units: units);
        final line = e.key;
        s = tick(buy(s, line), 5);
        Unit now(Unit u) => s.units.firstWhere((x) => x.id == u.id);
        for (final unit in e.value) {
          final base = unit.combatCapability!.maxHealth;
          // The unit of the line is 8% tougher and hits 8% harder ...
          expect(now(unit).combatCapability!.maxHealth, (base * 1.08).round(),
              reason: '${line.name}: ${unit.type.name}');
          expect(now(unit).combatCapability!.currentHealth,
              now(unit).combatCapability!.maxHealth,
              reason: unit.type.name);
          expect(ResearchRules.attackBonus(s, 'player', unit.type),
              closeTo(0.08, 1e-12),
              reason: '${line.name}: ${unit.type.name}');
          // ... and a new one starts with the bonus.
          final fresh = ResearchRules.shapeNewUnit(s, 'player',
              UnitFactory.createUnit(unit.type, pos(7, 0), ownerID: 'player'));
          expect(fresh.combatCapability!.maxHealth, (base * 1.08).round(),
              reason: '${line.name}: ${unit.type.name}');
        }
        // Nobody else changes: other lines, and the boat and the plane without weapons.
        for (final other in units.where((u) => !e.value.contains(u))) {
          expect(now(other).maxHealth, other.maxHealth,
              reason: '${line.name}: ${other.type.name}');
          expect(ResearchRules.attackBonus(s, 'player', other.type), 0,
              reason: '${line.name}: ${other.type.name}');
        }
        for (final t in [UnitType.fishingBoat, UnitType.transportPlane]) {
          final fresh = ResearchRules.shapeNewUnit(s, 'player',
              UnitFactory.createUnit(t, pos(7, 0), ownerID: 'player'));
          expect(fresh.maxHealth,
              UnitFactory.createUnit(t, pos(7, 0), ownerID: 'player').maxHealth,
              reason: '${line.name}: ${t.name}');
        }
      }
    });

    test('fortification: towers and walls get tougher, new ones start tougher',
        () {
      final tower = Building.create(BuildingType.defensiveTower, pos(0, 0),
          ownerID: 'player');
      final wall =
          Building.create(BuildingType.wall, pos(1, 0), ownerID: 'player');
      final other = Building.create(BuildingType.defensiveTower, pos(2, 0),
          ownerID: 'ai_player');
      var s = world(extra: [tower, wall, other]);
      s = tick(buy(s, MasteryLine.fortification), 5);
      Building of(String id) => s.buildings.firstWhere((b) => b.id == id);
      expect(of(tower.id).maxHealth, (tower.maxHealth * 1.08).round());
      expect(of(tower.id).currentHealth, of(tower.id).maxHealth);
      expect(of(wall.id).maxHealth, (wall.maxHealth * 1.08).round());
      expect(of(other.id).maxHealth, other.maxHealth);
      final fresh = ResearchRules.shapeNewBuilding(
          s,
          'player',
          Building.create(BuildingType.defensiveTower, pos(3, 0),
              ownerID: 'player'));
      expect(fresh.maxHealth, (tower.maxHealth * 1.08).round());
      final freshWall = ResearchRules.shapeNewBuilding(s, 'player',
          Building.create(BuildingType.wall, pos(4, 0), ownerID: 'player'));
      expect(freshWall.maxHealth, (wall.maxHealth * 1.08).round());
    });
  });

  group('fights', () {
    Unit mk(UnitType t, int x, int y, String owner) =>
        UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

    int dealt(GameState s, Unit attacker, Unit defender) =>
        defender.currentHealth -
        CombatSystem.performAttack(s, attacker, defender)
            .units
            .firstWhere((u) => u.id == defender.id)
            .currentHealth;

    test(
        'mastery raises the real damage, and the computer players expect exactly that damage',
        () {
      for (final level in [0, 1, 4, 10, 30]) {
        final a = mk(UnitType.soldierTroop, 0, 0, 'player');
        final d = mk(UnitType.knight, 0, 1, 'ai_player');
        final s = world(
            mine: {'bronze_weapons'},
            mastery: {if (level > 0) MasteryLine.infantry: level},
            units: [a, d]);
        final real = dealt(s, a, d);
        expect(Tactics(s, 'ai_player').damage(a, d).round(), real,
            reason: 'level $level');
        final real2 = CombatRules.attack(s, 'player', a.id, d.position);
        expect(real2.ok, isTrue);
        expect(
            d.currentHealth -
                real2.state.units.firstWhere((u) => u.id == d.id).currentHealth,
            real,
            reason: 'level $level');
      }
      final a = mk(UnitType.soldierTroop, 0, 0, 'player');
      final d = mk(UnitType.knight, 0, 1, 'ai_player');
      final plain = dealt(world(units: [a, d]), a, d);
      final strong = dealt(
          world(mastery: {MasteryLine.infantry: 10}, units: [a, d]), a, d);
      expect(strong, greaterThan(plain));
    });

    test(
        'small levels are not lost in the rounding for strong attackers, and a level never lowers the damage',
        () {
      // The fight formula rounds the damage to whole numbers (unchanged): for a
      // weak hit +8% and +16% can land on the same number, so what counts is that
      // the damage never falls with the level and that ten levels are clearly more.
      final tank = mk(UnitType.tank, 0, 0, 'player');
      final d = mk(UnitType.soldierTroop, 0, 1, 'ai_player');
      var last = 0;
      final seen = <int>{};
      for (var l = 0; l <= 10; l++) {
        final s = world(
            mastery: {if (l > 0) MasteryLine.armour: l}, units: [tank, d]);
        final dmg = dealt(s, tank, d);
        expect(dmg, greaterThanOrEqualTo(last), reason: 'level $l');
        last = dmg;
        seen.add(dmg);
      }
      expect(seen.length, greaterThan(4));
      final soldier = mk(UnitType.soldierTroop, 0, 0, 'player');
      final k = mk(UnitType.knight, 0, 1, 'ai_player');
      var prev = 0;
      for (var l = 0; l <= 10; l++) {
        final dmg = dealt(
            world(
                mastery: {if (l > 0) MasteryLine.infantry: l},
                units: [soldier, k]),
            soldier,
            k);
        expect(dmg, greaterThanOrEqualTo(prev), reason: 'infantry $l');
        prev = dmg;
      }
      expect(prev, greaterThan(dealt(world(units: [soldier, k]), soldier, k)));
    });

    test(
        'siege damage against buildings: walls and buildings, towers too (the tower shoots the ram first)',
        () {
      final ram = mk(UnitType.ram, 0, 0, 'player');
      int lost(Building target, Map<MasteryLine, int> m) {
        final r = CombatRules.attack(
            world(mastery: m, units: [ram], extra: [target]),
            'player',
            ram.id,
            target.position);
        expect(r.ok, isTrue);
        return target.currentHealth -
            (r.state.buildings
                    .where((b) => b.id == target.id)
                    .firstOrNull
                    ?.currentHealth ??
                0);
      }

      for (final type in [BuildingType.barracks, BuildingType.defensiveTower]) {
        final b = Building.create(type, pos(0, 1), ownerID: 'ai_player');
        expect(lost(b, {MasteryLine.siege: 5}), greaterThan(lost(b, {})),
            reason: type.name);
      }
    });

    test('the attack bonus cap holds in a fight too', () {
      final a = mk(UnitType.soldierTroop, 0, 0, 'player');
      final d = mk(UnitType.knight, 0, 1, 'ai_player');
      final all = {for (final t in TechTree.standard.technologies) t.id};
      final capped = dealt(
          world(mine: all, mastery: {MasteryLine.infantry: 30}, units: [a, d]),
          a,
          d);
      final ten = dealt(
          world(mine: all, mastery: {MasteryLine.infantry: 28}, units: [a, d]),
          a,
          d);
      expect(capped, ten); // both over the cap
    });

    test('siege: the line adds damage against buildings on top of the attack',
        () {
      final ram = mk(UnitType.ram, 0, 0, 'player');
      final target = Building.create(BuildingType.barracks, pos(0, 1),
          ownerID: 'ai_player');
      GameState hit(Map<MasteryLine, int> m) {
        final s = world(mastery: m, units: [ram], extra: [target]);
        final r = CombatRules.attack(s, 'player', ram.id, target.position);
        expect(r.ok, isTrue);
        return r.state;
      }

      int lost(GameState s) =>
          target.currentHealth -
          (s.buildings
                  .where((b) => b.id == target.id)
                  .firstOrNull
                  ?.currentHealth ??
              0);
      final none = lost(hit({}));
      final five = lost(hit({MasteryLine.siege: 5}));
      final base = ram.combatCapability!.attackValue * ram.spec.buildingDamage;
      expect(none, base);
      // +40% attack and +40% against buildings, added: x1.8.
      expect(five, (base * 1.8).round());
      // Infantry mastery does nothing to a ram.
      expect(lost(hit({MasteryLine.infantry: 5})), none);
    });

    test('fortification: a tower shoots harder at units and at buildings', () {
      final tower = Building.create(BuildingType.defensiveTower, pos(0, 0),
          ownerID: 'player') as DefensiveTower;
      final enemy = mk(UnitType.knight, 0, 2, 'ai_player');
      final wall =
          Building.create(BuildingType.wall, pos(0, 3), ownerID: 'ai_player');
      int unitHit(Map<MasteryLine, int> m) => tower.damageTo(
          world(mastery: m, units: [enemy], extra: [tower]), enemy);
      expect(unitHit({MasteryLine.fortification: 5}), greaterThan(unitHit({})));
      expect(unitHit({MasteryLine.infantry: 5}), unitHit({}));
      int wallLoss(Map<MasteryLine, int> m) {
        final s = world(mastery: m, extra: [tower, wall]);
        final after = tower.performAutoAttack(s);
        return wall.currentHealth -
            after.buildings.firstWhere((b) => b.id == wall.id).currentHealth;
      }

      final plain = wallLoss({});
      expect(plain, tower.attackValue);
      expect(wallLoss({MasteryLine.fortification: 5}),
          (tower.attackValue * 1.4).round());
    });
  });

  group('state and commands', () {
    test('JSON round trip, written only when not the default', () {
      expect(const PlayerResearch().toJson().keys,
          unorderedEquals(['completed', 'active']));
      var s = world(
          mine: upToEra(1),
          mastery: {MasteryLine.infantry: 3, MasteryLine.fortification: 12});
      s = tick(s);
      s = buy(s, MasteryLine.ranged);
      final r = s.researchOf('player');
      expect(r.giftsPending, 1);
      final json = r.toJson();
      expect(json['mastery'], {'infantry': 3, 'fortification': 12});
      expect(json['giftEra'], 2);
      expect(json['giftsPending'], 1);
      expect(PlayerResearch.fromJson(json), r);
      final whole = GameState.fromJson(s.toJson());
      expect(whole.researchOf('player'), r);
      // Old saves without the fields still load.
      final old = PlayerResearch.fromJson({
        'completed': ['tools'],
        'active': <String, dynamic>{}
      });
      expect(old.mastery, isEmpty);
      expect(old.giftEra, 1);
    });

    test('BuyMastery and ChooseEraGift are commands with a JSON form', () {
      var s = tick(world(mine: upToEra(1)));
      final cmd = BuyMastery('player', 'infantry');
      expect(
          CommandCodec.fromJson(CommandCodec.toJson(cmd)), isA<BuyMastery>());
      final gift = CommandCodec.fromJson(
          CommandCodec.toJson(const ChooseEraGift('player', 'cavalry')));
      expect(gift, isA<ChooseEraGift>());
      expect(
          (CommandCodec.fromJson(CommandCodec.toJson(
                  const BuyMastery('player', 'siege', level: 1))) as BuyMastery)
              .level,
          1);
      final r = executeCommand(s, gift);
      expect(r.ok, isTrue);
      expect(r.state.researchOf('player').levelOf(MasteryLine.cavalry), 1);
      final bought = executeCommand(r.state, cmd);
      expect(bought.ok, isTrue);
      expect(bought.state.researchOf('player').masteryActive, hasLength(1));
      expect(executeCommand(s, const BuyMastery('player', 'bogus')).error,
          ActionError.masteryLocked);
      expect(executeCommand(s, const BuyMastery('player', 'air')).ok, isTrue);
    });

    test(
        'the query lists every line with level, cap, cost, duration and reason',
        () {
      final s = world(mine: upToEra(2), mastery: {MasteryLine.infantry: 2});
      final all = MasteryRules.overview(s, 'player');
      expect(all.map((e) => e.line), MasteryLine.values);
      final inf = all.first;
      expect(inf.level, 2);
      expect(inf.eraCap, 6);
      expect(inf.nextLevel, 3);
      expect(inf.nextCost, MasteryRules.costOf(MasteryLine.infantry, 3));
      expect(inf.nextTurns, 7 - ResearchRules.turnsSaved(s, 'player'));
      expect(inf.canBuy, isTrue);
      expect(inf.effect.attack, closeTo(0.16, 1e-12));
      expect(inf.nextEffect.attack, closeTo(0.24, 1e-12));
      expect(inf.effectText, '+8% attack and health of infantry units');
      expect(all[MasteryLine.fortification.index].effectText,
          contains('tower damage'));
      expect(all[MasteryLine.siege.index].effectText,
          contains('against buildings'));
      expect(
          MasteryRules.effectText(MasteryLine.infantry, 11), startsWith('+2%'));
      expect(all[MasteryLine.air.index].canBuy, isTrue);
      expect(MasteryRules.effectText(MasteryLine.navy, 1),
          '+8% attack and health of navy units');
      expect(MasteryRules.effectText(MasteryLine.navy, 2),
          '+8% attack and health of navy units, +1 hangar seat per carrier');
      expect(all[MasteryLine.air.index].effectText,
          '+8% attack and health of air units');
      expect(all[MasteryLine.air.index].units, contains(UnitType.fighter));
    });
  });
}
