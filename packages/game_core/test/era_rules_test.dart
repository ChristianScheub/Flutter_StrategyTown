import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// The era table of the five eras, by technology id (the owner's table).
const eraTable = {
  1: ['tools', 'sawmilling', 'milling', 'quarrying', 'granaries', 'writing', 'mathematics', 'medicine', 'bronze_weapons', 'archery', 'horseback_riding', 'masonry'],
  2: ['ironworking', 'mercenaries', 'siege_engineering', 'watchtowers', 'standing_army', 'drill', 'steel_armour', 'composite_bows', 'cavalry_charge', 'siege_crews', 'fortification', 'crop_rotation', 'deep_mining', 'hydraulics'],
  3: ['gunpowder', 'cavalry_tactics', 'artillery', 'trade', 'supply_lines', 'engineering', 'forestry', 'shipbuilding', 'fishing', 'navigation', 'harbour_defences'],
  4: ['electricity', 'modern_logistics', 'rifled_weapons', 'sharpshooters', 'cavalry_doctrine', 'heavy_ordnance', 'combustion', 'steel_hulls', 'naval_mines', 'minesweeping', 'naval_supremacy'],
  5: ['flight', 'fighters', 'bombers', 'anti_air', 'radar', 'air_transport', 'paratroopers', 'maritime_patrol', 'armoured_warfare', 'modern_medicine', 'air_defence_at_sea'],
};

Set<String> upToEra(int era) => {for (final t in TechTree.standard.technologies) if (t.era <= era) t.id};

/// Two players, a human 'player' and the computer player 'ai_player', each with a library.
GameState world({Set<String> mine = const {}, Set<String> theirs = const {}, List<Unit> units = const [], List<Building> extra = const []}) {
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
          Building.create(BuildingType.cityCenter, pos(7, 6), ownerID: 'player'),
          Building.create(BuildingType.cityCenter, pos(-7, -6), ownerID: 'ai_player'),
          Building.create(BuildingType.library, pos(7, 7), ownerID: 'player'),
          Building.create(BuildingType.library, pos(-7, -7), ownerID: 'ai_player'),
          ...extra,
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        research: {'player': PlayerResearch(completed: mine), 'ai_player': PlayerResearch(completed: theirs)},
      );
}

void main() {
  setUp(() => GameRng.seed(1));
  final tree = TechTree.standard;

  group('five eras', () {
    test('every technology is in the era of the table, 12/14/11/11/11 of them', () {
      expect(tree.technologies.length, 59);
      for (final e in eraTable.entries) {
        for (final id in e.value) {
          expect(tree.byId(id)!.era, e.key, reason: id);
        }
      }
      expect({for (final e in eraTable.values) ...e}.length, 59);
      expect([for (var e = 1; e <= 5; e++) tree.technologies.where((t) => t.era == e).length], [12, 14, 11, 11, 11]);
      expect(tree.maxEra, 5);
    });

    test('no technology needs one of a later era', () {
      for (final t in tree.technologies) {
        for (final r in t.requires) {
          expect(tree.byId(r)!.era, lessThanOrEqualTo(t.era), reason: '${t.id} needs $r');
        }
      }
    });

    test('the key technologies belong to their eras, and the table names them', () {
      expect(TechTree.eraKeys, {1: 'bronze_weapons', 2: 'ironworking', 3: 'engineering', 4: 'electricity', 5: 'radar'});
      for (final e in TechTree.eraKeys.entries) {
        expect(tree.byId(e.value)!.era, e.key);
      }
      expect(EraRules.eras.map((e) => e.name), ['Antiquity', 'Middle Ages', 'Gunpowder Age', 'Industrialisation', 'Modern']);
      expect(EraRules.eras.map((e) => e.roman), ['I', 'II', 'III', 'IV', 'V']);
    });

    test('an era opens at 60% of the one before with its key technology', () {
      for (var era = 2; era <= 5; era++) {
        final before = tree.technologies.where((t) => t.era == era - 1).map((t) => t.id).toList();
        final key = TechTree.eraKeys[era - 1]!;
        final need = (before.length * TechTree.eraProgress).ceil();
        final others = before.where((id) => id != key);
        final enough = others.take(need).toSet();
        // The earlier eras may be left out: only the previous one counts.
        expect(ResearchRules.eraUnlocked(world(mine: enough), 'player', era), isFalse, reason: 'no key, era $era');
        expect(ResearchRules.eraUnlocked(world(mine: {...others.take(need - 2), key}), 'player', era), isFalse,
            reason: 'one short, era $era');
        expect(ResearchRules.eraUnlocked(world(mine: {...others.take(need - 1), key}), 'player', era), isTrue,
            reason: 'key and $need, era $era');
      }
    });

    test('the era of a player is the highest that is open to it', () {
      expect(EraRules.eraOf(world(), 'player'), 1);
      for (var era = 2; era <= 5; era++) {
        // All of the eras below researched: the next one is open.
        expect(EraRules.eraOf(world(mine: upToEra(era - 1)), 'player'), era, reason: 'eras below $era done');
      }
      expect(EraRules.eraOf(world(mine: upToEra(5)), 'player'), 5);
      // Nothing is in a sixth era, so there is none.
      expect(EraRules.eraOf(world(mine: upToEra(5)), 'ai_player'), 1);
    });

    test('the era of a technology is a field: another tree with a seventh era still works', () {
      const odd = TechTree([
        Technology(id: 'x', name: 'x', description: '', turns: 2, era: 1),
        Technology(id: 'y', name: 'y', description: '', turns: 2, era: 7, requires: ['x']),
      ]);
      expect(odd.maxEra, 7);
      final s = world(mine: {'x'});
      expect(EraRules.eraOf(s, 'player', tree: odd), 1, reason: 'era 7 needs era 6, which has no technologies');
    });
  });

  group('costs and durations', () {
    test('a technology costs its base cost times the factor of its era', () {
      const factor = {1: 1, 2: 3, 3: 20, 4: 200, 5: 150};
      for (final t in tree.technologies) {
        for (final c in t.baseCost.entries) {
          expect(t.cost[c.key], c.value * factor[t.era]!, reason: '${t.id} ${c.key}');
        }
        expect(t.cost.keys, t.baseCost.keys);
      }
      expect(EraRules.plannedCostFactorVI, 1500);
    });

    test('no cost reaches the limit of the stores, and the arithmetic stops at it', () {
      for (final t in tree.technologies) {
        for (final v in t.cost.values) {
          expect(v, lessThan(Resource.maxAmount ~/ 100), reason: t.id);
        }
      }
      expect(EraRules.scaledAmount(Resource.maxAmount, 5), Resource.maxAmount);
      expect(EraRules.scaledAmount(4000000, 4), 800000000);
      expect(EraRules.scaledAmount(7000000, 4), Resource.maxAmount);
    });

    test('the research time lies in the band of the era, and keeps its order', () {
      for (final era in EraRules.eras) {
        final techs = tree.technologies.where((t) => t.era == era.number).toList();
        for (final t in techs) {
          expect(t.turns, inInclusiveRange(era.minTurns, era.maxTurns), reason: t.id);
        }
        // Monotone: a technology that took longer before does not take less.
        for (final a in techs) {
          for (final b in techs) {
            if (a.baseTurns <= b.baseTurns) expect(a.turns, lessThanOrEqualTo(b.turns), reason: '${a.id} ${b.id}');
          }
        }
        expect(techs.map((t) => t.turns).reduce((a, b) => a < b ? a : b), era.minTurns);
        expect(techs.map((t) => t.turns).reduce((a, b) => a > b ? a : b), era.maxTurns);
      }
      expect([for (final e in EraRules.eras) '${e.minTurns}-${e.maxTurns}'], ['3-6', '6-9', '8-12', '10-14', '12-16']);
    });

    test('a technology of a tree of your own keeps what it says', () {
      const t = Technology(id: 'q', name: 'q', description: '', turns: 5, cost: {ResourceType.wood: 10}, era: 4);
      expect(t.turns, 5);
      expect(t.cost, {ResourceType.wood: 10});
    });

    test('writing is one round faster for everything after it, never below 2', () {
      final s = world(mine: {'writing'});
      final gun = tree.byId('gunpowder')!;
      expect(ResearchRules.turnsFor(world(), 'player', gun), gun.turns);
      expect(ResearchRules.turnsFor(s, 'player', gun), gun.turns - 1);
      final tools = tree.byId('tools')!;
      expect(ResearchRules.turnsFor(s, 'player', tools), tools.turns - 1);
    });
  });

  group('score, events and doctrines keep their meaning', () {
    test('the research score counts the five eras at 50 points each', () {
      final s = world(mine: upToEra(3));
      final stats = StatsService.of(s, 'player');
      expect(stats.era, 4);
      expect(StatsService.maxEra, 5);
      expect(stats.score[ScoreCategory.research], stats.technologies * StatsService.pointsPerTechnology + 3 * StatsService.pointsPerEra);
    });

    test('the full events need era III (trade); the dam (hydraulics) is researched one era earlier', () {
      final early = world(mine: upToEra(1)).copyWith(turn: 30);
      expect(EventRules.remediesOpen(early, 'player'), isFalse);
      expect(EventRules.remediesOpen(early.copyWith(research: {'player': PlayerResearch(completed: upToEra(2))}), 'player'), isTrue);
      expect(tree.byId('trade')!.era, EraRules.remediesEra);
      expect(tree.byId('hydraulics')!.era, EraRules.remediesEra - 1);
    });
  });

  group('the dam in era II', () {
    test('hydraulics needs masonry and mathematics, both of era I, and is not a naval technology', () {
      final h = tree.byId('hydraulics')!;
      expect(h.era, 2);
      expect(h.requires, ['masonry', 'mathematics']);
      expect(h.branch, TechBranch.defence);
      for (final r in h.requires) {
        expect(tree.byId(r)!.era, 1);
      }
    });

    test('the era II gate is 60% of 14 technologies: 9, plus ironworking', () {
      final era2 = tree.technologies.where((t) => t.era == 2).map((t) => t.id).toList();
      expect(era2.length, 14);
      final nine = <String>{...upToEra(1), ...era2.where((id) => id != 'ironworking').take(8), 'ironworking'};
      expect(ResearchRules.eraUnlocked(world(mine: nine), 'player', 3), isTrue);
      final eight = <String>{...upToEra(1), ...era2.where((id) => id != 'ironworking').take(7), 'ironworking'};
      expect(ResearchRules.eraUnlocked(world(mine: eight), 'player', 3), isFalse);
    });

    test('the doctrine threshold is derived: the technologies of eras I to III plus 3, which is 40 today', () {
      final early = tree.technologies.where((t) => t.era <= 3).length;
      expect(early, 12 + 14 + 11, reason: 'eras I to III hold 37 technologies today');
      expect(EraRules.skyAndSeaTechs, early + 3);
      expect(EraRules.skyAndSeaTechs, 40, reason: 'stage 0 changes nothing: the value of the raw constant it replaces');
      expect(EraRules.skyAndSeaEras, 3);
      expect(EraRules.skyAndSeaMargin, 3);
    });

    test('the dam can be researched in era II, with its prerequisites, and not in era I', () {
      final h = tree.byId('hydraulics')!;
      // Era II is closed until 60% of era I plus bronze_weapons are researched.
      final inOne = world(mine: {'masonry', 'mathematics', 'quarrying', 'writing', 'tools'});
      expect(ResearchRules.eraUnlocked(inOne, 'player', 2), isFalse);
      expect(ResearchRules.available(inOne, 'player').map((t) => t.id), isNot(contains('hydraulics')));
      final inTwo = world(mine: upToEra(1));
      expect(ResearchRules.eraUnlocked(inTwo, 'player', h.era), isTrue);
      expect(ResearchRules.available(inTwo, 'player').map((t) => t.id), contains('hydraulics'));
      // Without its prerequisites it is not available even in era II.
      final noMath = world(mine: upToEra(1).difference({'mathematics', 'medicine'}));
      expect(ResearchRules.available(noMath, 'player').map((t) => t.id), isNot(contains('hydraulics')));
      expect(EraRules.costOf(h).values.fold(0, (a, b) => a + b), 1260);
      expect(EraRules.turnsOf(h), 9);
    });
  });
}
