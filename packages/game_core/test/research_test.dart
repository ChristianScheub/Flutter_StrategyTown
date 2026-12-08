import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

const tree = TechTree([
  Technology(id: 'a', name: 'A', description: '', turns: 2),
  Technology(id: 'b', name: 'B', description: '', turns: 3, requires: ['a']),
  Technology(id: 'c', name: 'C', description: '', turns: 1),
]);

Position pos(int x, int y) => Position(x: x, y: y);

GameState world(List<Building> buildings) => GameState.empty().copyWith(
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
      expect(ResearchRules.startResearch(s, 'player', uni.id, 'bombers').error,
          ActionError.notAvailableYet);
      expect(ResearchRules.available(s, 'player').every((t) => t.implemented), isTrue);
    });
  });

  group('library', () {
    test('only one library per player', () {
      final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: 'player');
      var s = world([b(BuildingType.library, 5)]).copyWith(units: [architect]);
      var res = s.getPlayerResources('player');
      for (final t in ResourceType.values) {
        res = res.add(t, 1000);
      }
      s = s.updatePlayerResources('player', res);
      final r = BuildRules.buildWithUnit(s, 'player', architect.id, BuildingType.library);
      expect(r.error, ActionError.alreadyBuilt);
    });

    test('an architect can build a university, several of them', () {
      final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: 'player');
      var s = world([b(BuildingType.university, 5)]).copyWith(units: [architect]);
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
      var s = world([]).copyWith(units: [architect]);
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
}
