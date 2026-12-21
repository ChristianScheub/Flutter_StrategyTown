import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// Era VI, the Digital Age (arsenal concept, stage 3): the ten technologies of the economy, the science branch and `robotics`.
/// Written relative to what is merged: the era also holds the technologies that later stages add, so every check names the ten of
/// this stage or derives what it asserts from the tree, and no count of the whole era is typed (the last stage pins 41).

/// The ten of stage 3 with the branch and the `requires` of 6.3.
const stageThree = <String, (TechBranch, List<String>)>{
  'computers': (TechBranch.science, ['radar']),
  'networks': (TechBranch.science, ['computers']),
  'artificial_intelligence': (TechBranch.science, ['networks']),
  'automation': (TechBranch.economy, ['computers']),
  'precision_agriculture': (TechBranch.economy, ['automation', 'crop_rotation']),
  'smart_grid': (TechBranch.economy, ['automation', 'electricity']),
  'smart_logistics': (TechBranch.economy, ['automation', 'modern_logistics']),
  'additive_manufacturing': (TechBranch.economy, ['automation', 'deep_mining']),
  'vertical_farming': (TechBranch.economy, ['precision_agriculture']),
  'robotics': (TechBranch.land, ['automation']),
};

Set<String> upToEra(int era) => {for (final t in TechTree.standard.technologies) if (t.era <= era) t.id};

/// 'player' with a city, a library, a university and plenty of everything.
GameState world({Set<String> mine = const {}}) {
  final s = GameState.empty().copyWith(
    buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 0, y: 0), ownerID: 'player'),
      Building.create(BuildingType.library, const Position(x: 1, y: 0), ownerID: 'player'),
      Building.create(BuildingType.university, const Position(x: 2, y: 0), ownerID: 'player'),
    ],
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
    research: {'player': PlayerResearch(completed: mine)},
  );
  var res = ResourcesCollection.empty();
  for (final t in ResourceType.values) {
    res = res.add(t, 100000000);
  }
  return s.updatePlayerResources('player', res);
}

String universityOf(GameState s) => s.buildings.firstWhere((b) => b.type == BuildingType.university).id;

void main() {
  setUp(() => GameRng.seed(1));
  final tree = TechTree.standard;
  final eraSix = [for (final t in tree.technologies) if (t.era == 6) t];

  group('the technologies of era VI of stage 3', () {
    test('the ten exist, in era VI, in the branch and with the requirements of 6.3', () {
      for (final e in stageThree.entries) {
        final t = tree.byId(e.key);
        expect(t, isNotNull, reason: e.key);
        expect(t!.era, 6, reason: e.key);
        expect(t.branch, e.value.$1, reason: e.key);
        expect(t.requires, e.value.$2, reason: e.key);
        expect(t.implemented, isTrue, reason: e.key);
      }
      expect(eraSix.map((t) => t.id), containsAll(stageThree.keys));
    });

    test('they sit at the end of the tree, after every technology of eras I to V, in the order of the file', () {
      final ids = [for (final t in tree.technologies) t.id];
      final firstOfSix = ids.indexOf(eraSix.first.id);
      expect(tree.technologies.take(firstOfSix).every((t) => t.era <= 5), isTrue, reason: 'eras I to V come first, in their own order');
      expect(tree.technologies.skip(firstOfSix).every((t) => t.era == 6), isTrue);
      expect(ids.toSet().length, ids.length, reason: 'no id twice');
      expect(ids.sublist(firstOfSix, firstOfSix + stageThree.length), stageThree.keys.toList(), reason: 'the first ten of era VI are those of stage 3');
    });

    test('every economy technology of era VI is of this stage: the six of 6.3', () {
      final economy = {for (final t in eraSix) if (t.branch == TechBranch.economy) t.id};
      expect(economy, {for (final e in stageThree.entries) if (e.value.$1 == TechBranch.economy) e.key});
      expect(economy.length, 6);
    });

    test('the effects of 6.3', () {
      Technology t(String id) => tree.byId(id)!;
      expect(t('computers').researchTurnsSaved, 1);
      expect(t('networks').researchTurnsSaved, 1);
      expect(t('artificial_intelligence').yieldBonus, {YieldKind.food: 0.10, YieldKind.wood: 0.10, YieldKind.minerals: 0.10});
      expect(t('automation').trainDiscount, 0.10);
      expect(t('precision_agriculture').yieldBonus, {YieldKind.food: 0.10});
      expect(t('smart_grid').yieldBonus, {YieldKind.wood: 0.10, YieldKind.minerals: 0.10});
      expect(t('smart_logistics').upkeepDiscount, 0.10);
      expect(t('additive_manufacturing').upgradeDiscount, 0.10);
      expect(t('vertical_farming').bonusBuildingBoost, {YieldKind.food: 0.10});
      expect(t('robotics').healthBonus.values.toSet(), {0.10});
    });

    test('robotics names every armed land type of the unit table and nothing else (the list is compared with the table)', () {
      bool armed(UnitType type) =>
          type != UnitType.commander &&
          type != UnitType.virtualTower &&
          (UnitFactory.createUnit(type, const Position(x: 0, y: 0), ownerID: 'a').combatCapability?.attackValue ?? 0) > 0;
      final expected = {for (final type in UnitType.values) if (UnitSpecs.of(type).domain == UnitDomain.land && armed(type)) type};
      expect(expected, isNotEmpty);
      expect(tree.byId('robotics')!.healthBonus.keys.toSet(), expected,
          reason: 'a land unit that is added to the unit table joins the map of robotics in the pull request that adds it (6.3 rule 3)');
      // They are the types of the land lines of the mastery (the paratrooper is a land unit of the air line).
      for (final type in expected) {
        expect(MasteryRules.lineOf(type), isNotNull, reason: type.name);
      }
    });
  });

  group('the time, the cost and the opening of the era', () {
    test('the times lie in the band 14 to 18, and the base times of this stage span 11 to 14', () {
      final bases = [for (final e in stageThree.keys) tree.byId(e)!.baseTurns];
      expect(bases.reduce((a, b) => a < b ? a : b), 11);
      expect(bases.reduce((a, b) => a > b ? a : b), 14);
      for (final t in eraSix) {
        expect(t.turns, inInclusiveRange(14, 18), reason: t.id);
        expect(t.baseTurns, inInclusiveRange(11, 14), reason: '${t.id}: a later technology keeps its base time inside the range, so no time moves');
      }
      expect(tree.byId('automation')!.turns, 14, reason: 'the shortest of the era');
      expect(tree.byId('artificial_intelligence')!.turns, 18, reason: 'the longest of the era');
    });

    test('a technology costs its base cost times 1500 in wood, stone and iron, and nothing else', () {
      for (final t in eraSix) {
        if (t.chapterCostShare > 0) {
          expect(t.id, anyOf('agi_1', 'agi_2'));
          expect(t.baseCost, isEmpty);
          expect(t.cost.keys.toSet(), {ResourceType.wood, ResourceType.stone, ResourceType.iron});
          continue; // agi_cost_test checks both full chapter payments.
        }
        expect(t.baseCost.keys.toSet(), {ResourceType.wood, ResourceType.stone, ResourceType.iron}, reason: t.id);
        for (final c in t.baseCost.entries) {
          expect(c.value, greaterThan(0), reason: '${t.id} ${c.key}');
          expect(t.cost[c.key], c.value * 1500, reason: '${t.id} ${c.key}');
          expect(t.cost[c.key]!, lessThan(Resource.maxAmount ~/ 100), reason: t.id);
        }
      }
    });

    test('era VI opens with the share of era V and radar, and a player with everything of eras I to V stands in it', () {
      final five = [for (final t in tree.technologies) if (t.era == 5) t.id];
      final need = (five.length * TechTree.eraProgress).ceil();
      final others = five.where((id) => id != 'radar').toList();
      expect(ResearchRules.eraUnlocked(world(mine: {...others.take(need)}), 'player', 6), isFalse, reason: 'no radar');
      expect(ResearchRules.eraUnlocked(world(mine: {'radar', ...others.take(need - 2)}), 'player', 6), isFalse, reason: 'one short');
      expect(ResearchRules.eraUnlocked(world(mine: {'radar', ...others.take(need - 1)}), 'player', 6), isTrue);
      expect(EraRules.eraOf(world(mine: upToEra(5)), 'player'), 6);
      expect(EraRules.eraOf(world(mine: upToEra(4)), 'player'), 5);
      // The era has no key technology: there is no era after it, so the whole tree is the top.
      expect(TechTree.eraKeys.containsKey(6), isFalse);
      expect(EraRules.eraOf(world(mine: {for (final t in tree.technologies) t.id}), 'player'), 6);
    });

    test('computers and nuclear propulsion start the era with all prior research', () {
      final s = world(mine: upToEra(5));
      expect(ResearchRules.available(s, 'player').where((t) => t.era == 6).map((t) => t.id), ['computers', 'nuclear_propulsion']);
      final next = ResearchRules.available(world(mine: {...upToEra(5), 'computers'}), 'player').where((t) => t.era == 6).map((t) => t.id).toSet();
      expect(next, containsAll(['networks', 'automation']));
      expect(next, isNot(contains('precision_agriculture')), reason: 'it needs automation');
    });

    test('the era is closed before its gate, and a research of it can be started and paid once the gate is open', () {
      final closed = world(mine: upToEra(4));
      expect(ResearchRules.available(closed, 'player').where((t) => t.era == 6), isEmpty);
      final refused = ResearchRules.startResearch(closed, 'player', universityOf(closed), 'computers');
      expect(refused.error, ActionError.eraLocked);
      final open = world(mine: upToEra(5));
      final started = ResearchRules.startResearch(open, 'player', universityOf(open), 'computers');
      expect(started.ok, isTrue);
      final tech = TechTree.standard.byId('computers')!;
      expect(started.state.researchOf('player').active.values.single.techId, 'computers');
      expect(started.state.researchOf('player').active.values.single.turnsLeft, ResearchRules.turnsFor(open, 'player', tech),
          reason: 'the saving of writing and no more: computers itself saves a round only once it is done');
      for (final c in tech.cost.entries) {
        expect(open.getPlayerResources('player').getAmount(c.key) - started.state.getPlayerResources('player').getAmount(c.key), c.value);
      }
    });
  });

  group('what a seeded start finds in the era', () {
    test('techsFor(6) holds the whole of eras I to V and a closed part of era VI, below the share that would open a next era', () {
      final set = EraPresets.techsFor(6);
      expect(set, containsAll(upToEra(5)));
      final inSix = set.where((id) => tree.byId(id)!.era == 6).toSet();
      expect(inSix, isNotEmpty);
      expect(inSix.length, lessThanOrEqualTo((eraSix.length * TechTree.eraProgress).ceil() - 1));
      // Closed under `requires`.
      for (final id in set) {
        for (final r in tree.byId(id)!.requires) {
          expect(set, contains(r), reason: '$id needs $r');
        }
      }
      expect(EraRules.eraOf(world(mine: set), 'player'), 6);
    });

    test('techsFor(5) stands in era V and not in VI; the whole tree is era VI', () {
      expect(EraRules.eraOf(world(mine: EraPresets.techsFor(5)), 'player'), 5);
      expect(EraRules.eraOf(world(mine: {for (final t in tree.technologies) t.id}), 'player'), 6);
    });

    test('the era VI technologies of a start come in tree order, so the room is filled by the first of them', () {
      final set = EraPresets.techsFor(6);
      final inSix = [for (final t in eraSix) if (set.contains(t.id)) t.id];
      expect(inSix.first, 'computers');
    });
  });

  group('the free level of an era', () {
    test('entering era VI adds no level to the main range, so it gives no free level', () {
      final s = world(mine: upToEra(5));
      expect(EraRules.eraOf(s, 'player'), 6);
      final settled = MasteryRules.settleGifts(s, 'player');
      final r = settled.researchOf('player');
      expect(r.giftEra, MasteryRules.giftEras);
      expect(r.giftsPending, MasteryRules.giftEras - 1, reason: 'one for each of the eras II to V, none for VI');
      // The same again: nothing more.
      expect(MasteryRules.settleGifts(settled, 'player').researchOf('player').giftsPending, r.giftsPending);
    });
  });
}
