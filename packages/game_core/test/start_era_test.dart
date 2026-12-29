import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import '../tool/start_era.dart';
import 'package:game_ai/internals.dart';

/// `--start-era N` and `--tech ids` of the measuring tools (arsenal concept, stage 0, PR 0.3e).

GameState twoPlayers({bool library = true}) => GameState.empty().copyWith(
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      buildings: [
        Building.create(BuildingType.cityCenter, const Position(x: 0, y: 0), ownerID: 'player'),
        Building.create(BuildingType.cityCenter, const Position(x: 20, y: 0), ownerID: 'ai_player'),
        if (library) Building.create(BuildingType.library, const Position(x: 1, y: 0), ownerID: 'player'),
      ],
      turn: 5,
    );

void main() {
  CentralAi.install();
  group('the options', () {
    test('without --start-era and --tech there is no seed', () {
      expect(SeededResearch.fromArgs(const []), isNull);
      expect(SeededResearch.fromArgs(const ['--turns', '100', '--fog']), isNull);
    });

    test('--start-era 4 is EraPresets.techsFor(4)', () {
      final seed = SeededResearch.fromArgs(const ['--start-era', '4'])!;
      expect(seed.techs, EraPresets.techsFor(4));
      expect(seed.description, 'start era 4');
      // Every technology of the eras below, and a part of era 4 (one short of the share that opens era 5).
      for (final t in TechTree.standard.technologies.where((t) => t.era < 4)) {
        expect(seed.techs, contains(t.id));
      }
      expect(seed.techs.where((id) => TechTree.standard.byId(id)!.era == 4), isNotEmpty);
      expect(seed.techs.where((id) => TechTree.standard.byId(id)!.era == 5), isEmpty);
    });

    test('--start-era 1 seeds nothing', () {
      expect(SeededResearch.fromArgs(const ['--start-era', '1'])!.techs, isEmpty);
    });

    test('--tech takes the technologies and everything they require', () {
      final seed = SeededResearch.fromArgs(const ['--tech', 'combustion'])!;
      Set<String> need(String id) => {id, for (final r in TechTree.standard.byId(id)!.requires) ...need(r)};
      expect(seed.techs, need('combustion'));
      expect(seed.techs.length, greaterThan(1), reason: 'combustion requires other technologies');
      expect(SeededResearch.fromArgs(const ['--tech', 'tools'])!.techs, {'tools'}, reason: 'a first technology requires nothing');
    });

    test('both together are the union', () {
      final both = SeededResearch.fromArgs(const ['--start-era', '2', '--tech', 'gunpowder'])!;
      expect(both.techs, {...EraPresets.techsFor(2), ...SeededResearch.closureOf(const ['gunpowder'])});
      expect(both.description, 'start era 2, technologies gunpowder');
    });

    test('a wrong era or technology is a FormatException (the tool fails before its first game)', () {
      expect(() => SeededResearch.fromArgs(const ['--start-era', '0']), throwsFormatException);
      expect(() => SeededResearch.fromArgs(const ['--start-era', '9']), throwsFormatException);
      expect(() => SeededResearch.fromArgs(const ['--start-era', 'x']), throwsFormatException);
      expect(() => SeededResearch.fromArgs(const ['--tech', 'no_such_technology']), throwsFormatException);
    });
  });

  group('seeding', () {
    final seed = SeededResearch.fromArgs(const ['--start-era', '4'])!;

    test('every player in the game gets the technologies, with or without a library', () {
      final s = seed.seed(twoPlayers());
      for (final id in s.activePlayerIds) {
        expect(s.researchOf(id).completed, containsAll(EraPresets.techsFor(4)), reason: id);
      }
      expect(s.activePlayerIds, isNotEmpty);
    });

    test('what a player already has and what runs stays; the same state comes back when nobody lacks a technology', () {
      var s = twoPlayers();
      s = s.copyWith(research: {
        'player': PlayerResearch(completed: {...EraPresets.techsFor(4), 'rotorcraft_like_extra'}, mastery: const {MasteryLine.infantry: 2}),
      });
      final seeded = seed.seed(s);
      expect(seeded.researchOf('player').completed, contains('rotorcraft_like_extra'));
      expect(seeded.researchOf('player').mastery, {MasteryLine.infantry: 2});
      expect(seed.seed(seeded), same(seeded));
    });

    test('the library rule: a player without a library forgets the technologies at the end of the round, and gets them again', () {
      var s = seed.seed(twoPlayers());
      s = ResearchRules.advance(s);
      expect(s.researchOf('player').completed, containsAll(EraPresets.techsFor(4)), reason: 'with a library it keeps them');
      expect(s.researchOf('ai_player').completed, isEmpty, reason: 'without a library everything is forgotten');
      s = seed.seed(s);
      expect(s.researchOf('ai_player').completed, containsAll(EraPresets.techsFor(4)));
    });
  });

  test('--start-era 4: every player starts with the technologies of era 4, and research goes on (a rich player completes one more)', () {
    final seed = SeededResearch.fromArgs(const ['--start-era', '4'])!;
    var s = twoPlayers().copyWith(buildings: [
      ...twoPlayers().buildings,
      Building.create(BuildingType.university, const Position(x: 2, y: 0), ownerID: 'player'),
    ]);
    s = seed.seed(s);
    for (final id in s.playerManager.playerIds) {
      expect(s.researchOf(id).completed, containsAll(EraPresets.techsFor(4)), reason: 'at the start: $id');
    }
    var rich = s.getPlayerResources('player');
    for (final t in ResourceType.values) {
      rich = rich.add(t, Resource.maxAmount - rich.getAmount(t));
    }
    s = s.updatePlayerResources('player', rich);
    // An era 4 technology that the seed does not have and whose requirements it has.
    final next = TechTree.standard.technologies.firstWhere((t) =>
        t.era == 4 && t.implemented && !seed.techs.contains(t.id) && t.requires.every(seed.techs.contains));
    final university = s.buildings.firstWhere((b) => b.ownerID == 'player' && b.type == BuildingType.university);
    final started = executeCommand(s, StartResearch('player', university.id, next.id));
    expect(started.ok, isTrue, reason: '${started.error}');
    s = started.state;
    for (var round = 0; round < 40 && !s.researchOf('player').completed.contains(next.id); round++) {
      s = ResearchRules.advance(seed.seed(s));
    }
    expect(s.researchOf('player').completed, containsAll({...EraPresets.techsFor(4), next.id}));
  });

  test('--start-era 3 in a game of two computer players: they start with the technologies of era 3 and research goes on', () {
    CentralPlayers.verbose = false;
    GameRng.seed(7);
    final seed = SeededResearch.fromArgs(const ['--start-era', '3'])!;
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2);
    final notifier = c.read(gameStateProvider.notifier);
    final ctl = c.read(gameControllerProvider);
    for (var round = 0; round < 100; round++) {
      notifier.updateState(seed.seed(c.read(gameStateProvider)));
      if (round == 0) {
        final s = c.read(gameStateProvider);
        for (final id in s.playerManager.playerIds) {
          expect(s.researchOf(id).completed, containsAll(EraPresets.techsFor(3)), reason: 'at the start: $id');
        }
      }
      ctl.endTurn();
    }
    final s = c.read(gameStateProvider);
    final most = s.playerManager.playerIds.map((id) => s.researchOf(id).completed.length).reduce((a, b) => a > b ? a : b);
    expect(most, greaterThan(EraPresets.techsFor(3).length), reason: 'a player with a library and a university researched more');
  });
}
