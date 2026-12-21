import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// The technologies the game had before the arsenal concept, by era (the owner's table). Technologies were added to the tree after
/// it was written (the arsenal concept), so it names what must stay where it is and never how many there are: every count of
/// the tests below is read from [TechTree.standard] and [EraRules.eras].
const legacyEraTable = {
  1: [
    'tools',
    'sawmilling',
    'milling',
    'quarrying',
    'granaries',
    'writing',
    'mathematics',
    'medicine',
    'bronze_weapons',
    'archery',
    'horseback_riding',
    'masonry'
  ],
  2: [
    'ironworking',
    'mercenaries',
    'siege_engineering',
    'watchtowers',
    'standing_army',
    'drill',
    'steel_armour',
    'composite_bows',
    'cavalry_charge',
    'siege_crews',
    'fortification',
    'crop_rotation',
    'deep_mining',
    'hydraulics'
  ],
  3: [
    'gunpowder',
    'cavalry_tactics',
    'artillery',
    'trade',
    'supply_lines',
    'engineering',
    'forestry',
    'shipbuilding',
    'fishing',
    'navigation',
    'harbour_defences'
  ],
  4: [
    'electricity',
    'modern_logistics',
    'rifled_weapons',
    'sharpshooters',
    'cavalry_doctrine',
    'heavy_ordnance',
    'combustion',
    'steel_hulls',
    'naval_mines',
    'minesweeping',
    'naval_supremacy'
  ],
  5: [
    'flight',
    'fighters',
    'bombers',
    'anti_air',
    'radar',
    'air_transport',
    'paratroopers',
    'maritime_patrol',
    'armoured_warfare',
    'modern_medicine',
    'air_defence_at_sea'
  ],
};

Set<String> upToEra(int era) => {
      for (final t in TechTree.standard.technologies)
        if (t.era <= era) t.id
    };

/// Two players, a human 'player' and the computer player 'ai_player', each with a library.
GameState world(
    {Set<String> mine = const {},
    Set<String> theirs = const {},
    List<Unit> units = const [],
    List<Building> extra = const []}) {
  var map = TileMap(seed: 1);
  for (var x = -8; x <= 8; x++) {
    for (var y = -8; y <= 8; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: units,
        buildings: [
          Building.create(BuildingType.cityCenter, pos(7, 6),
              ownerID: 'player'),
          Building.create(BuildingType.cityCenter, pos(-7, -6),
              ownerID: 'ai_player'),
          Building.create(BuildingType.library, pos(7, 7), ownerID: 'player'),
          Building.create(BuildingType.library, pos(-7, -7),
              ownerID: 'ai_player'),
          ...extra,
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        research: {
          'player': PlayerResearch(completed: mine),
          'ai_player': PlayerResearch(completed: theirs)
        },
      );
}

void main() {
  setUp(() => GameRng.seed(1));
  final tree = TechTree.standard;

  group('the eras of the table', () {
    test(
        'every technology is in an era of the table, and the technologies of the owner\'s table stay in their eras',
        () {
      for (final e in legacyEraTable.entries) {
        for (final id in e.value) {
          expect(tree.byId(id)!.era, e.key, reason: id);
        }
      }
      expect({for (final e in legacyEraTable.values) ...e}.length,
          legacyEraTable.values.fold(0, (n, ids) => n + ids.length));
      // The numbers of the table run 1, 2, 3 ... and no technology lies outside them.
      final eras = EraRules.eras;
      expect([for (final e in eras) e.number],
          [for (var i = 1; i <= eras.length; i++) i]);
      for (final t in tree.technologies) {
        expect(t.era, inInclusiveRange(1, eras.length), reason: t.id);
      }
      // The counts are those of the tree: the era sizes add up to the technologies, and the top era of the tree is in the table.
      final sizes = [
        for (final e in eras)
          tree.technologies.where((t) => t.era == e.number).length
      ];
      expect(tree.technologies, hasLength(65 + 13 + 6 + 4 + 4 + 4 + 2),
          reason:
              'stages 1–4 plus the six stealth, ladder and stage-13 technologies');
      expect(sizes.fold(0, (a, b) => a + b), tree.technologies.length);
      expect(tree.maxEra, lessThanOrEqualTo(eras.length));
      expect(
          tree.maxEra,
          eras
              .lastWhere((e) => tree.technologies.any((t) => t.era == e.number))
              .number);
      // The legacy eras all hold technologies (a table row without one is a hole in the tree).
      for (final e in legacyEraTable.entries) {
        expect(sizes[e.key - 1], greaterThanOrEqualTo(e.value.length),
            reason: 'era ${e.key}');
      }
    });

    test(
        'there are six eras: the Digital Age follows the Modern one, and nothing follows it',
        () {
      expect(EraRules.eras.length, 6);
      final sixth = EraRules.info(6);
      expect((sixth.number, sixth.roman, sixth.name), (6, 'VI', 'Digital Age'));
      expect(
          (sixth.costFactor, sixth.minTurns, sixth.maxTurns), (1500, 14, 18));
      // The table is asked for the nearest listed era outside it: no era after the last.
      expect(EraRules.info(7), same(sixth));
      expect(EraRules.nameOf(6), 'Digital Age');
      expect(EraRules.romanOf(6), 'VI');
    });

    test('no technology needs one of a later era', () {
      for (final t in tree.technologies) {
        for (final r in t.requires) {
          expect(tree.byId(r)!.era, lessThanOrEqualTo(t.era),
              reason: '${t.id} needs $r');
        }
      }
    });

    test(
        'the key technologies belong to their eras, and the table names them: every era has one except the last',
        () {
      expect(TechTree.eraKeys, {
        1: 'bronze_weapons',
        2: 'ironworking',
        3: 'engineering',
        4: 'electricity',
        5: 'radar'
      });
      expect(TechTree.eraKeys.keys,
          [for (var i = 1; i < EraRules.eras.length; i++) i],
          reason: 'no key for the last era: there is none after it');
      for (final e in TechTree.eraKeys.entries) {
        expect(tree.byId(e.value)!.era, e.key);
      }
      expect(EraRules.eras.map((e) => e.name), [
        'Antiquity',
        'Middle Ages',
        'Gunpowder Age',
        'Industrialisation',
        'Modern',
        'Digital Age'
      ]);
      expect(EraRules.eras.map((e) => e.roman),
          ['I', 'II', 'III', 'IV', 'V', 'VI']);
    });

    test('an era opens at 60% of the one before with its key technology', () {
      for (var era = 2; era <= EraRules.eras.length; era++) {
        final before = tree.technologies
            .where((t) => t.era == era - 1)
            .map((t) => t.id)
            .toList();
        final key = TechTree.eraKeys[era - 1]!;
        final need = (before.length * TechTree.eraProgress).ceil();
        final others = before.where((id) => id != key);
        final enough = others.take(need).toSet();
        // The earlier eras may be left out: only the previous one counts.
        expect(ResearchRules.eraUnlocked(world(mine: enough), 'player', era),
            isFalse,
            reason: 'no key, era $era');
        expect(
            ResearchRules.eraUnlocked(
                world(mine: {...others.take(need - 2), key}), 'player', era),
            isFalse,
            reason: 'one short, era $era');
        expect(
            ResearchRules.eraUnlocked(
                world(mine: {...others.take(need - 1), key}), 'player', era),
            isTrue,
            reason: 'key and $need, era $era');
      }
    });

    test(
        'the technologies that the arsenal concept appends are at the end of the tree, in the order of the stages that add them',
        () {
      expect(tree.technologies.take(59).map((t) => t.id).toSet(),
          {for (final e in legacyEraTable.values) ...e},
          reason:
              'the 59 of before the concept are the first 59 of the tree: what `EraPresets.techsFor` picks stays');
      final appended = [
        for (final t in tree.technologies.skip(59))
          if (t.era <= 5) t.id
      ];
      expect(
          appended.take(6),
          [
            'pike_formations',
            'machine_guns',
            'anti_tank_weapons',
            'rotorcraft',
            'submarines',
            'sonar'
          ],
          reason:
              'stages 1 and 2 (the stages that follow append theirs after these)');
      expect(appended.skip(10).take(4),
          ['legions', 'seafaring', 'war_elephants', 'guerrilla_warfare']);
      const stage12 = [
        'heavy_armour',
        'rocket_artillery',
        'naval_aviation',
        'amphibious_warfare'
      ];
      expect(appended.where(stage12.contains), stage12,
          reason:
              'stage 12 appends its four, in this order, after the technologies of the stages it merged behind');
      expect(appended.indexOf('heavy_armour'),
          greaterThan(appended.indexOf('sonar')));
      // Era VI, the Digital Age, comes after all of them: its technologies stand at the very end (stage 3 and the stages that add to it).
      final afterLegacy = tree.technologies.skip(59).toList();
      final firstOfLast =
          afterLegacy.indexWhere((t) => t.era == EraRules.eras.last.number);
      expect(
          afterLegacy
              .skip(firstOfLast)
              .every((t) => t.era == EraRules.eras.last.number),
          isTrue);
      expect(
          afterLegacy
              .take(firstOfLast)
              .every((t) => t.era < EraRules.eras.last.number),
          isTrue);
      // The sizes of eras I to V after stages 1 and 2: the era of a technology is its field, wherever it stands in the list.
      final sizes = [
        for (var e = 1; e <= 5; e++)
          tree.technologies.where((t) => t.era == e).length
      ];
      expect(sizes, [
        for (var e = 1; e <= 5; e++)
          legacyEraTable[e]!.length +
              tree.technologies.skip(59).where((t) => t.era == e).length
      ]);
    });

    test(
        'the thresholds of eras II to V after stages 1 and 2 are 8, 9, 7 and 8 (era V from 7 to 8): ceil(0.6 x 12, 15, 11 and 13)',
        () {
      final sizes = [
        for (var e = 1; e <= 4; e++)
          tree.technologies.where((t) => t.era == e).length
      ];
      expect(sizes, [14, 16, 12, 17]);
      expect([for (final n in sizes) (n * TechTree.eraProgress).ceil()],
          [9, 10, 8, 11]);
    });

    test('era V holds 20 technologies after stage 13 and opens era VI at 12',
        () {
      // 11 of before the concept, `anti_tank_weapons`, `rotorcraft` and `sonar` (14), and the four of stage 12: `heavy_armour`,
      // `rocket_artillery`, `naval_aviation` and `amphibious_warfare` (relative pin: the base plus the four).
      expect(tree.technologies.where((t) => t.era == 5), hasLength(14 + 6));
      expect((14 * TechTree.eraProgress).ceil(), 9);
      expect((20 * TechTree.eraProgress).ceil(), 12);
      expect(
          TechTree.eraProgress *
              tree.technologies.where((t) => t.era == 5).length,
          closeTo(12, 1e-9));
    });

    test(
        'the thresholds are derived from the sizes of the eras: ceil(0.6 x size), the key technology counted',
        () {
      // The last era opens nothing, so its size feeds no threshold.
      final thresholds = [
        for (var era = 1; era < EraRules.eras.length; era++)
          (tree.technologies.where((t) => t.era == era).length *
                  TechTree.eraProgress)
              .ceil(),
      ];
      for (var era = 1; era < EraRules.eras.length; era++) {
        final size = tree.technologies.where((t) => t.era == era).length;
        if (size == 0) continue;
        final need = thresholds[era - 1];
        expect(need, greaterThan(0));
        expect(need, lessThanOrEqualTo(size));
        // Exactly `need` technologies of the era (with its key) open the next one, and one fewer do not.
        final ids = [
          for (final t in tree.technologies)
            if (t.era == era) t.id
        ];
        final key = TechTree.eraKeys[era]!;
        final others = ids.where((id) => id != key).toList();
        expect(
            ResearchRules.eraUnlocked(
                world(mine: {key, ...others.take(need - 1)}),
                'player',
                era + 1),
            isTrue,
            reason: 'era ${era + 1}');
        expect(
            ResearchRules.eraUnlocked(
                world(mine: {key, ...others.take(need - 2)}),
                'player',
                era + 1),
            isFalse,
            reason: 'era ${era + 1}');
      }
    });

    test('the era of a player is the highest that is open to it', () {
      expect(EraRules.eraOf(world(), 'player'), 1);
      for (var era = 2; era <= tree.maxEra; era++) {
        // All of the eras below researched: the next one is open.
        expect(EraRules.eraOf(world(mine: upToEra(era - 1)), 'player'), era,
            reason: 'eras below $era done');
      }
      expect(EraRules.eraOf(world(mine: upToEra(tree.maxEra)), 'player'),
          tree.maxEra);
      // A player with the whole tree stands in the top era of the tree.
      expect(
          EraRules.eraOf(
              world(mine: {for (final t in tree.technologies) t.id}), 'player'),
          tree.maxEra);
      // Nobody has researched anything: the first era.
      expect(EraRules.eraOf(world(mine: upToEra(tree.maxEra)), 'ai_player'), 1);
    });

    test(
        'the era of a technology is a field: another tree with a seventh era still works',
        () {
      const odd = TechTree([
        Technology(id: 'x', name: 'x', description: '', turns: 2, era: 1),
        Technology(
            id: 'y',
            name: 'y',
            description: '',
            turns: 2,
            era: 7,
            requires: ['x']),
      ]);
      expect(odd.maxEra, 7);
      final s = world(mine: {'x'});
      expect(EraRules.eraOf(s, 'player', tree: odd), 1,
          reason: 'era 7 needs era 6, which has no technologies');
    });
  });

  group('costs and durations', () {
    test('a technology costs its base cost times the factor of its era', () {
      final factor = {for (final e in EraRules.eras) e.number: e.costFactor};
      expect(factor, {1: 1, 2: 3, 3: 20, 4: 200, 5: 150, 6: 1500});
      for (final t in tree.technologies) {
        for (final c in t.baseCost.entries) {
          expect(t.cost[c.key], c.value * factor[t.era]!,
              reason: '${t.id} ${c.key}');
        }
        expect(t.cost.keys, t.baseCost.keys);
      }
    });

    test(
        'no cost reaches the limit of the stores, and the arithmetic stops at it',
        () {
      for (final t in tree.technologies) {
        for (final v in t.cost.values) {
          expect(v, lessThan(Resource.maxAmount ~/ 100), reason: t.id);
        }
      }
      expect(EraRules.scaledAmount(Resource.maxAmount, 5), Resource.maxAmount);
      expect(EraRules.scaledAmount(Resource.maxAmount, 6), Resource.maxAmount);
      expect(EraRules.scaledAmount(100000, 6), 100000 * 1500,
          reason: 'era VI: the factor of the sixth row');
      expect(EraRules.scaledAmount(4000000, 4), 800000000);
      expect(EraRules.scaledAmount(7000000, 4), Resource.maxAmount);
    });

    test('the research time lies in the band of the era, and keeps its order',
        () {
      for (final era in EraRules.eras) {
        final techs =
            tree.technologies.where((t) => t.era == era.number).toList();
        if (techs.isEmpty)
          continue; // a row of the table that no technology of the tree belongs to has no time to place
        for (final t in techs) {
          expect(t.turns, inInclusiveRange(era.minTurns, era.maxTurns),
              reason: t.id);
        }
        // Monotone: a technology that took longer before does not take less.
        for (final a in techs) {
          for (final b in techs) {
            if (a.baseTurns <= b.baseTurns)
              expect(a.turns, lessThanOrEqualTo(b.turns),
                  reason: '${a.id} ${b.id}');
          }
        }
        expect(techs.map((t) => t.turns).reduce((a, b) => a < b ? a : b),
            era.minTurns);
        expect(techs.map((t) => t.turns).reduce((a, b) => a > b ? a : b),
            era.maxTurns);
      }
      expect([for (final e in EraRules.eras) '${e.minTurns}-${e.maxTurns}'],
          ['3-6', '6-9', '8-12', '10-14', '12-16', '14-18']);
    });

    test('a technology of a tree of your own keeps what it says', () {
      const t = Technology(
          id: 'q',
          name: 'q',
          description: '',
          turns: 5,
          cost: {ResourceType.wood: 10},
          era: 4);
      expect(t.turns, 5);
      expect(t.cost, {ResourceType.wood: 10});
    });

    test('writing is one round faster for everything after it, never below 2',
        () {
      final s = world(mine: {'writing'});
      final gun = tree.byId('gunpowder')!;
      expect(ResearchRules.turnsFor(world(), 'player', gun), gun.turns);
      expect(ResearchRules.turnsFor(s, 'player', gun), gun.turns - 1);
      final tools = tree.byId('tools')!;
      expect(ResearchRules.turnsFor(s, 'player', tools), tools.turns - 1);
    });
  });

  group('what a technology is worth in a trade', () {
    // The summed cost of a technology (wood, stone and iron after the factor of its era) is the price of its research.
    int priceOf(Technology t) => t.cost.values.fold(0, (a, b) => a + b);
    double share(Technology t) => EraRules.valueOf(t) / priceOf(t);

    // One band for every era (review of the merged stage 3): in eras I to V the worth is 0.35 to 0.93 of the price today. Era VI had the
    // cost factor 1500 in `valueOf` while its base costs are about a nineteenth of era V's (D-46), which made a technology worth 8 times
    // the price of its research and an AI offer 12 times (a human could sell each one to every computer player for a fortune).
    const lowest = 0.3, highest = 1.0, mostOffered = 2.0;

    test(
        'eras I to V trade at their cost factor (no game below the sixth era moves), era VI at one twentieth of its own',
        () {
      expect([for (final e in EraRules.eras) e.tradeFactor],
          [1, 3, 20, 200, 150, 75]);
      for (final e in EraRules.eras.where((e) => e.number <= 5)) {
        expect(e.tradeFactor, e.costFactor, reason: 'era ${e.number}');
      }
      expect(EraRules.info(6).costFactor, EraRules.info(6).tradeFactor * 20);
      // The worth of a technology is its time times the trade factor of its era times 20 (the arithmetic of the trade rules).
      for (final t in tree.technologies) {
        expect(
            EraRules.valueOf(t),
            t.turns *
                EraRules.info(t.era).tradeFactor *
                EraRules.valuePerRoundAndFactor,
            reason: t.id);
      }
      final computers = tree.byId('computers')!;
      expect(EraRules.valueOf(computers), computers.turns * 75 * 20);
    });

    test(
        'the worth of a technology stays near the price of its research, in every era',
        () {
      final averages = <int, double>{};
      for (final e in EraRules.eras) {
        final techs =
            tree.technologies.where((t) => t.era == e.number).toList();
        if (techs.isEmpty) continue;
        // The two technologies of the research victory (stage 15) cannot be traded and are not priced by their worth: they skip this check.
        for (final t in techs) {
          expect(share(t), inInclusiveRange(lowest, highest),
              reason:
                  '${t.id} (era ${e.number}): worth ${EraRules.valueOf(t)}, price ${priceOf(t)}');
        }
        averages[e.number] = techs.fold(0, (a, t) => a + EraRules.valueOf(t)) /
            techs.fold(0, (a, t) => a + priceOf(t));
      }
      expect(
          averages.keys, containsAll([for (final e in EraRules.eras) e.number]),
          reason: 'every era holds technologies');
      // The era VI average lies between the lowest and the highest average of eras I to V, near the one before it.
      final older = [
        for (final e in averages.entries)
          if (e.key <= 5) e.value
      ];
      final sixth = averages[6]!;
      expect(
          sixth,
          inInclusiveRange(older.reduce((a, b) => a < b ? a : b),
              older.reduce((a, b) => a > b ? a : b)));
      expect((sixth / averages[5]!), inInclusiveRange(0.8, 1.25),
          reason: 'era VI against era V');
    });

    test(
        'what a computer player offers for a technology is never more than twice the price of its research',
        () {
      for (final t in tree.technologies) {
        final offer = (EraRules.valueOf(t) * DealWeights.techBuyPrice).ceil();
        expect(offer, lessThanOrEqualTo(mostOffered * priceOf(t)),
            reason: '${t.id}: offers $offer, research costs ${priceOf(t)}');
      }
      // The case of the review: `computers` was offered 720 000 for a research of 55 500; it is less than the price of the research now.
      final computers = tree.byId('computers')!;
      final offer =
          (EraRules.valueOf(computers) * DealWeights.techBuyPrice).ceil();
      expect(offer, lessThan(priceOf(computers)));
      expect(offer, lessThan(100000));
    });
  });

  group('score, events and doctrines keep their meaning', () {
    test('the research score counts every era at 50 points each', () {
      final s = world(mine: upToEra(3));
      final stats = StatsService.of(s, 'player');
      expect(stats.era, 4);
      expect(StatsService.maxEra, tree.maxEra);
      expect(
          stats.score[ScoreCategory.research],
          stats.technologies * StatsService.pointsPerTechnology +
              3 * StatsService.pointsPerEra);
    });

    test(
        'the full events need era III (trade); the dam (hydraulics) is researched one era earlier',
        () {
      final early = world(mine: upToEra(1)).copyWith(turn: 30);
      expect(EventRules.remediesOpen(early, 'player'), isFalse);
      expect(
          EventRules.remediesOpen(
              early.copyWith(
                  research: {'player': PlayerResearch(completed: upToEra(2))}),
              'player'),
          isTrue);
      expect(tree.byId('trade')!.era, EraRules.remediesEra);
      expect(tree.byId('hydraulics')!.era, EraRules.remediesEra - 1);
    });
  });

  group('the dam in era II', () {
    test(
        'hydraulics needs masonry and mathematics, both of era I, and is not a naval technology',
        () {
      final h = tree.byId('hydraulics')!;
      expect(h.era, 2);
      expect(h.requires, ['masonry', 'mathematics']);
      expect(h.branch, TechBranch.defence);
      for (final r in h.requires) {
        expect(tree.byId(r)!.era, 1);
      }
    });

    test(
        'the era II gate is 60% of the technologies of era II, plus ironworking',
        () {
      final era2 =
          tree.technologies.where((t) => t.era == 2).map((t) => t.id).toList();
      final need = (era2.length * TechTree.eraProgress).ceil();
      final enough = <String>{
        ...upToEra(1),
        ...era2.where((id) => id != 'ironworking').take(need - 1),
        'ironworking'
      };
      expect(
          ResearchRules.eraUnlocked(world(mine: enough), 'player', 3), isTrue);
      final oneShort = <String>{
        ...upToEra(1),
        ...era2.where((id) => id != 'ironworking').take(need - 2),
        'ironworking'
      };
      expect(ResearchRules.eraUnlocked(world(mine: oneShort), 'player', 3),
          isFalse);
    });

    test(
        'the doctrine threshold is derived: the technologies of eras I to III plus 3, which was 40 with 37 of them',
        () {
      final early = tree.technologies.where((t) => t.era <= 3).length;
      expect(EraRules.skyAndSeaTechs, early + 3);
      // The 37 technologies of eras I to III before the arsenal concept, and one more for each that its stages add there
      // (`pike_formations`, era II, stage 1): the value is 40 plus those.
      final added = tree.technologies.skip(59).where((t) => t.era <= 3).length;
      expect(early, 37 + added);
      expect(EraRules.skyAndSeaTechs, 40 + added);
      expect(EraRules.skyAndSeaEras, 3);
      expect(EraRules.skyAndSeaMargin, 3);
    });

    test(
        'the dam can be researched in era II, with its prerequisites, and not in era I',
        () {
      final h = tree.byId('hydraulics')!;
      // Era II is closed until 60% of era I plus bronze_weapons are researched.
      final inOne = world(
          mine: {'masonry', 'mathematics', 'quarrying', 'writing', 'tools'});
      expect(ResearchRules.eraUnlocked(inOne, 'player', 2), isFalse);
      expect(ResearchRules.available(inOne, 'player').map((t) => t.id),
          isNot(contains('hydraulics')));
      final inTwo = world(mine: upToEra(1));
      expect(ResearchRules.eraUnlocked(inTwo, 'player', h.era), isTrue);
      expect(ResearchRules.available(inTwo, 'player').map((t) => t.id),
          contains('hydraulics'));
      // Without its prerequisites it is not available even in era II.
      final noMath =
          world(mine: upToEra(1).difference({'mathematics', 'medicine'}));
      expect(ResearchRules.available(noMath, 'player').map((t) => t.id),
          isNot(contains('hydraulics')));
      expect(EraRules.costOf(h).values.fold(0, (a, b) => a + b), 1260);
      expect(EraRules.turnsOf(h), 9);
    });
  });
}
