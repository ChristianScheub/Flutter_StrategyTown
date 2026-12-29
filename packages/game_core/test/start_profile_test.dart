// The start profile of a scenario and of a faction: eras (the research seed), city presets (what stands in a start city),
// start alliances and wars, and the alliance limit (concept 6.2.1 to 6.2.3, PR 8). Europe 2020 and the free game are
// unchanged by all of it (their own tests and `determinism_check` say so).
import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import 'support/games.dart';

void main() {
  CentralAi.install();
  group('EraPresets', () {
    test('a start in era 1 knows nothing', () {
      expect(EraPresets.techsFor(1), isEmpty);
    });

    for (var era = 2; era <= TechTree.standard.maxEra; era++) {
      group('era $era', () {
        final techs = EraPresets.techsFor(era);

        test('is closed under requires', () {
          for (final id in techs) {
            expect(techs, containsAll(TechTree.standard.byId(id)!.requires), reason: id);
          }
        });

        test('knows every technology of the eras before, the ones not built yet too', () {
          for (final t in TechTree.standard.technologies.where((t) => t.era < era)) {
            expect(techs, contains(t.id));
          }
        });

        test('stands in its era: the next one is not open', () {
          final state = _withResearch(techs);
          expect(EraRules.eraOf(state, 'p'), era);
        });

        test('knows the key technology of the era and some more of the era, but less than the next era needs', () {
          final ofEra = [for (final t in TechTree.standard.technologies) if (t.era == era) t.id];
          // The last era has no key technology of its own (there is no era after it).
          if (TechTree.eraKeys[era] != null) expect(techs.where(ofEra.contains), contains(TechTree.eraKeys[era]));
          expect(techs.where(ofEra.contains).length, lessThan((ofEra.length * TechTree.eraProgress).ceil()));
          for (final id in techs) {
            expect(TechTree.standard.byId(id)!.era, lessThanOrEqualTo(era), reason: id);
          }
        });
      });
    }
  });

  group('StartProfile', () {
    test('an unset field takes the base', () {
      const base = StartProfile(era: 2, cities: CityPreset.medieval, resourcesPerExtraCity: 0.25);
      final own = const StartProfile(era: 3).over(base);
      expect(own.era, 3);
      expect(own.cities, same(CityPreset.medieval));
      expect(own.resourcesPerExtraCity, 0.25);
      expect(const StartProfile().over(base).era, 2);
    });

    test('the kit\'s standard is the first preset of Europe 2020 (Europe 2020 itself builds up by the strength of its countries)', () {
      const s = StartProfile();
      expect(s.eraOrFirst, 1);
      expect(s.cityPresetFor(0), same(CityPreset.modern));
      expect(s.perExtraCity, 0.5);
    });
  });

  group('LandPreset: the land built up beyond the cities', () {
    test('the radius of the claim of an outpost follows from its level (1 up to level 4, 2 from 5, 3 from 10)', () {
      expect(const LandPreset(fillLevel: 1).fillRadius, 1);
      expect(const LandPreset(fillLevel: 4).fillRadius, 1);
      expect(const LandPreset().fillRadius, 2);
      expect(const LandPreset(fillLevel: 10).fillRadius, 3);
    });

    test('a profile says nothing about the land unless it names a preset, and over takes it from the nearest profile', () {
      expect(StartProfile.standard.land, isNull);
      expect(const StartProfile().over(StartProfile.standard).land, isNull);
      const land = LandPreset(fillLevel: 2);
      expect(const StartProfile(land: land).over(StartProfile.standard).land, same(land));
      expect(const StartProfile().over(const StartProfile(land: land)).land, same(land));
      const own = LandPreset(borderWall: false, fillLevel: 0);
      expect(const StartProfile(land: own).over(const StartProfile(land: land)).land, same(own));
    });
  });

  group('CityPresets: the build-up by the strength of a faction', () {
    const small = CityPreset(cityLevel: 3, capitalLevel: 5, housing: 2, capitalHousing: 3, farms: 1, lumberCamps: 1, mines: 0);
    const large = CityPreset(cityLevel: 3, capitalLevel: 5, housing: 3, capitalHousing: 4, farms: 6, lumberCamps: 4, mines: 2, wallRing: true, harbours: 1);
    const table = CityPresets.byStrength([(1000, large)], otherwise: small);

    test('the strongest tier the strength reaches, else the other preset', () {
      expect(table.of(5000), same(large));
      expect(table.of(1000), same(large), reason: 'a tier is reached at its threshold');
      expect(table.of(999), same(small));
      expect(table.of(0), same(small));
    });

    test('the presets of the kit have no walls and no harbours: they are as they were', () {
      for (final p in [CityPreset.modern, CityPreset.medieval, CityPreset.village]) {
        expect(p.wallRing, isFalse);
        expect(p.harbours, 0);
      }
    });

    test('a profile with a table builds up by the strength; a preset of its own comes first', () {
      const byTable = StartProfile(citiesByStrength: table);
      expect(byTable.cityPresetFor(2000), same(large));
      expect(byTable.cityPresetFor(10), same(small));
      expect(StartProfile(cities: CityPreset.village, citiesByStrength: table).cityPresetFor(2000), same(CityPreset.village));
      expect(const StartProfile().cityPresetFor(2000), same(CityPreset.modern), reason: 'neither: the standard');
    });

    test('over: the nearest profile that says how the cities are built decides', () {
      const byTable = StartProfile(citiesByStrength: table);
      const own = StartProfile(cities: CityPreset.village);
      // A table over the standard stays a table (the standard\'s single preset is not taken).
      expect(byTable.over(StartProfile.standard).cityPresetFor(2000), same(large));
      // A faction with a preset of its own over a scenario with a table.
      expect(own.over(byTable).cityPresetFor(2000), same(CityPreset.village));
      // A faction with nothing over a scenario with a table.
      expect(const StartProfile().over(byTable).cityPresetFor(2000), same(large));
      // A faction with a table over a scenario with a single preset.
      expect(byTable.over(own).cityPresetFor(2000), same(large));
    });
  });

  group('a scenario with its own profile', () {
    final europe = europe2020.start as SiteStart;
    final medieval = Scenario(
      id: 'europe_test_medieval',
      title: 'Europe, test',
      start: europe,
      profile: const StartProfile(era: 2, cities: CityPreset.medieval),
      alliances: const [Alliance(['DEU', 'FRA', 'POL', 'ESP'])],
      wars: const [War(['TUR', 'GRC'])],
      allianceLimit: 4,
    );
    final lateTurkey = Scenario(
      id: 'europe_test_late',
      title: 'Europe, test',
      start: SiteStart(
        mapId: europe.mapId,
        regions: europe.regions,
        defaultFaction: 'DEU',
        cities: europe.cities,
        factions: [
          for (final f in Factions.perRegion(Maps.layerOf(europe.regions)))
            f.id == 'TUR' ? Faction(id: f.id, name: f.name, regions: f.regions, profile: const StartProfile(era: 3)) : f,
        ],
      ),
      profile: const StartProfile(era: 2, cities: CityPreset.medieval),
    );

    late GameState s;
    late GameState late;
    setUpAll(() {
      CentralPlayers.verbose = false;
      resetGlobals(seed: 5);
      final c = ProviderContainer();
      expect(c.read(gameStarterProvider).startNow(medieval, const GameSetup(levels: ['easy']), faction: 'DEU'), isA<GameStarted>());
      s = c.read(gameStateProvider);
      c.dispose();
      resetGlobals(seed: 5);
      final c2 = ProviderContainer();
      expect(c2.read(gameStarterProvider).startNow(lateTurkey, const GameSetup(levels: ['easy']), faction: 'DEU'), isA<GameStarted>());
      late = c2.read(gameStateProvider);
      c2.dispose();
    });

    String idOf(GameState g, String faction) => g.scenario!.factionOf.entries.firstWhere((e) => e.value == faction).key;

    test('every faction starts in the era of the profile, with the research of it', () {
      for (final id in s.playerManager.playerIds) {
        expect(s.researchOf(id).completed, EraPresets.techsFor(2), reason: id);
        expect(EraRules.eraOf(s, id), 2, reason: id);
        expect(s.researchOf(id).giftEra, 2, reason: '$id gets no free mastery level at the end of the first round');
      }
    });

    test('a faction\'s own profile wins over the scenario\'s', () {
      final turkey = idOf(late, 'TUR');
      expect(EraRules.eraOf(late, turkey), 3);
      expect(late.researchOf(turkey).completed, EraPresets.techsFor(3));
      expect(EraRules.eraOf(late, idOf(late, 'DEU')), 2);
    });

    test('the cities have what the preset puts on their core: a library (and the capital a university where its core has room)', () {
      for (final id in s.playerManager.playerIds) {
        final mine = s.buildings.where((b) => b.ownerID == id).toList();
        final cities = mine.where((b) => b.type == BuildingType.cityCenter).toList();
        expect(mine.where((b) => b.type == BuildingType.library), isNotEmpty, reason: '$id: a library keeps the research');
        expect(mine.where((b) => b.type == BuildingType.library).length, lessThanOrEqualTo(cities.length), reason: id);
      }
      // A big country has room for the capital's university.
      final deu = idOf(s, 'DEU');
      expect(s.buildings.where((b) => b.ownerID == deu && b.type == BuildingType.university), isNotEmpty);
    });

    test('a player has at most three libraries, and a core without room for the extras does not make a village', () {
      for (final id in s.playerManager.playerIds) {
        expect(s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.library).length, lessThanOrEqualTo(3), reason: id);
      }
      // The same cities stand as villages as with the modern preset: only the housing decides.
      resetGlobals(seed: 5);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final modern = Scenario(id: 'europe_test_modern', title: 'M', start: europe, profile: const StartProfile(era: 2));
      c.read(gameStarterProvider).startNow(modern, const GameSetup(levels: ['easy']), faction: 'DEU');
      final m = c.read(gameStateProvider);
      List<int> levels(GameState g) => [for (final b in g.buildings.where((b) => b.type == BuildingType.cityCenter)) b.level]..sort();
      expect(levels(s), levels(m));
    });

    test('a start in a later era without a library forgets its research at the end of the first round (the author gives the libraries)', () {
      resetGlobals(seed: 5);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final noLibrary = Scenario(id: 'europe_test_nolib', title: 'N', start: europe, profile: const StartProfile(era: 3));
      c.read(gameStarterProvider).startNow(noLibrary, const GameSetup(levels: ['easy']), faction: 'DEU');
      final g = c.read(gameStateProvider);
      expect(g.researchOf(ScenarioStart.humanId).completed, EraPresets.techsFor(3));
      expect(ResearchRules.advance(g).researchOf(ScenarioStart.humanId).completed, isEmpty);
    });

    test('the research is kept at the end of a round (the library holds it)', () {
      var state = s;
      state = ResearchRules.advance(state);
      for (final id in state.playerManager.playerIds) {
        expect(state.researchOf(id).completed, EraPresets.techsFor(2), reason: id);
      }
    });

    test('the start alliance and the start war stand from the first round', () {
      final d = s.diplomacy;
      final deu = idOf(s, 'DEU'), fra = idOf(s, 'FRA'), pol = idOf(s, 'POL'), esp = idOf(s, 'ESP');
      expect(d.status(deu, fra), DiplomaticStatus.alliance);
      expect(d.status(pol, esp), DiplomaticStatus.alliance);
      expect(d.groupOf(deu), containsAll([fra, pol, esp]));
      expect(d.status(idOf(s, 'TUR'), idOf(s, 'GRC')), DiplomaticStatus.war);
      expect(d.status(idOf(s, 'ITA'), idOf(s, 'AUT')), DiplomaticStatus.peace, reason: 'everybody else is at peace');
    });

    test('the limit is what an alliance proposal is checked against', () {
      final deu = idOf(s, 'DEU'), ita = idOf(s, 'ITA');
      // DEU stands in an alliance of four; limit 4: one more would make five.
      expect(DiplomacyRules.propose(s, ita, deu, ProposalKind.alliance).error, ActionError.groupTooBig);
      // Two others may ally under the limit of four, and not under a limit of one.
      final other = idOf(s, 'AUT');
      expect(DiplomacyRules.propose(s, ita, other, ProposalKind.alliance).error, isNot(ActionError.groupTooBig));
      final strict = s.copyWith(scenario: ScenarioState(id: s.scenario!.id, regions: s.scenario!.regions, factionOf: s.scenario!.factionOf, allianceLimit: 1));
      expect(DiplomacyRules.propose(strict, ita, other, ProposalKind.alliance).error, ActionError.groupTooBig);
    });

    test('the alliance limit is the scenario\'s, else the game\'s', () {
      expect(s.scenario!.allianceLimit, 4);
      expect(DiplomacyRules.allianceLimit(s), 4);
      expect(DiplomacyRules.allianceLimit(startScenario().live), Diplomacy.maxAlliance);
      expect(DiplomacyRules.allianceLimit(startFree().live), Diplomacy.maxAlliance);
    });

    test('the computer players play the first rounds without errors', () {
      resetGlobals(seed: 5);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(gameStarterProvider).startNow(medieval, const GameSetup(levels: ['easy']), faction: 'DEU'), isA<GameStarted>());
      for (var i = 0; i < 3; i++) {
        c.read(gameStateProvider.notifier).nextTurn();
      }
      expect(c.read(gameStateProvider).turn, 4);
    });
  });

  group('the village preset', () {
    test('starts villages: level 2, no housing, a farm and a lumber camp each', () {
      final villages = Scenario(id: 'europe_test_villages', title: 'Villages', start: europe2020.start, profile: const StartProfile(cities: CityPreset.village));
      resetGlobals(seed: 5);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(gameStarterProvider).startNow(villages, const GameSetup(levels: ['easy']), faction: 'DEU'), isA<GameStarted>());
      final g = c.read(gameStateProvider);
      final cities = g.buildings.where((b) => b.type == BuildingType.cityCenter);
      expect(cities, isNotEmpty);
      expect(cities.every((b) => b.level == 2), isTrue);
      expect(g.buildings.where((b) => b.type == BuildingType.housing), isEmpty);
      expect(g.buildings.where((b) => b.type == BuildingType.farm), isNotEmpty);
    });
  });

  group('Europe 2020 starts in the modern age, with no seed of its own', () {
    test('every country knows the eras before the fifth and has a library, and no alliance rule is set', () {
      final g = startScenario().live;
      final known = EraPresets.techsFor(5);
      for (final id in g.playerManager.playerIds) {
        if (!g.buildings.any((b) => b.ownerID == id)) continue;
        expect(g.researchOf(id).completed, containsAll(known), reason: id);
        expect(g.buildings.where((b) => b.ownerID == id && b.type == BuildingType.library), isNotEmpty, reason: id);
      }
      expect(g.diplomacy.relations, isEmpty);
      expect(g.scenario!.allianceLimit, isNull);
    });
  });
}

/// A game with one player `p` that knows [techs].
GameState _withResearch(Set<String> techs) =>
    GameState.empty().copyWith(research: {'p': PlayerResearch(completed: techs)});
