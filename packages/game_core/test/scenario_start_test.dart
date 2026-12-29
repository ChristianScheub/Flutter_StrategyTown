// The scenario start (concept PR 3b): the kit that starts Europe (the differential tests prove it equals the old start), the
// pieces it is made of, `GameStarter`, and a scenario on a second map with grouped factions, which only data makes different.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

import 'support/fixture_world.dart';
import 'support/games.dart';
import 'package:game_ai/internals.dart';

Future<Uint8List> _fixtureFiles(String key) async => File('test/fixtures/$key').readAsBytesSync();

ProviderContainer _container({MapBytesLoader? loader}) {
  final c = ProviderContainer(overrides: [if (loader != null) mapBytesLoaderProvider.overrideWithValue(loader)]);
  addTearDown(c.dispose);
  return c;
}

/// A scenario on the 64 x 64 fixture world: two factions, each made of two regions, a capital and one city each.
final _fixtureScenario = Scenario(
  id: 'fixture_test',
  title: 'Fixture',
  start: SiteStart(
    mapId: FixtureWorld.mapId,
    regions: FixtureWorld.layerAId,
    defaultFaction: 'N',
    cities: const CityCount.byStrength([], otherwise: 1),
    factions: const [
      Faction(id: 'N', name: 'North', regions: ['NW', 'NE']),
      Faction(id: 'S', name: 'South', regions: ['SW', 'SE']),
    ],
  ),
);

void main() {
  CentralAi.install();
  setUp(WorldCatalog.reset);
  tearDown(WorldCatalog.reset);

  group('what moved from the data into the scenario', () {
    test('the number of cities of a country comes from its strength: the same numbers as the table of the map had', () {
      final start = europe2020.start as SiteStart;
      for (final n in europeNations) {
        expect(start.cities.of(n.gdp), n.cities, reason: n.name);
      }
    });

    test('one faction per region, in the order of the layer', () {
      final layer = Maps.layerOf(Maps.europeModern);
      final factions = Factions.perRegion(layer);
      expect([for (final f in factions) f.id], [for (final n in europeNations) n.id]);
      expect([for (final f in factions) f.name], [for (final n in europeNations) n.name]);
      expect(factions.first.regions, [europeNations.first.id]);
    });

    test('the territory of a faction is the land of its regions', () {
      final layer = Maps.layerOf(Maps.europeModern);
      final territory = FactionTerritory(layer, Factions.perRegion(layer));
      for (var x = -296; x < 296; x += 7) {
        for (var y = -258; y < 258; y += 11) {
          expect(territory.factionIndexAt(x, y), EuropeRaster.instance.nationIndexAt(x, y), reason: '$x,$y');
        }
      }
    });
  });

  group('the Europe start through the kit', () {
    test('records the scenario, the region layer and the faction of every player', () {
      final s = startScenario(nation: 'FRA').live;
      expect(s.scenario?.id, 'europe_2020');
      expect(s.scenario?.regions, Maps.europeModern);
      expect(s.scenario?.factionOf.length, europeNations.length);
      expect(s.scenario?.factionOf[ScenarioStart.humanId], 'FRA');
      expect(s.scenario?.factionOf['ai_player_1'], europeNations.first.id);
      expect(s.map.mapId, 'europe');
    });

    test('plays the faction of the set-up, and the default faction for none or an unknown one', () {
      for (final nation in [null, 'XXX']) {
        final c = _container();
        final outcome = c.read(gameStarterProvider).startNow(europe2020, const GameSetup(), faction: nation);
        expect(outcome, isA<GameStarted>());
        expect(c.read(gameStateProvider).scenario?.factionOf[ScenarioStart.humanId], 'DEU', reason: '$nation');
      }
    });

    test('looks at the capital of the human faction', () {
      final c = _container();
      final outcome = c.read(gameStarterProvider).startNow(europe2020, const GameSetup(), faction: 'FRA') as GameStarted;
      final s = c.read(gameStateProvider);
      expect(outcome.focus, s.cameraPosition);
      expect(outcome.focus, s.buildings.firstWhere((b) => b.ownerID == ScenarioStart.humanId && b.type == BuildingType.cityCenter).position);
    });

    test('is the same game for the same seed, and builds it without a notifier', () {
      final plan = europe2020.resolve(const GameSetup(), faction: 'POL');
      GameRng.seed(3);
      final a = ScenarioStart.build(plan, worldSeed: 3);
      GameRng.seed(3);
      final b = ScenarioStart.build(plan, worldSeed: 3);
      expect(jsonEncode(a.state.toJson()), jsonEncode(b.state.toJson()));
      expect(AiSeat.tableOf(a.state).length, europeNations.length - 1);
    });

    test('the catalog finds a scenario by its id', () {
      expect(ScenarioCatalog.byId('europe_2020'), same(europe2020));
      expect(ScenarioCatalog.byId('nowhere'), isNull);
    });
  });

  group('a scenario on another map: only data differs', () {
    late ProviderContainer c;
    setUp(() async {
      await Maps.ensureLoaded(FixtureWorld.mapId, layerId: FixtureWorld.layerAId, loader: _fixtureFiles);
      c = _container();
    });

    test('starts with the factions it names, each with its capital and its cities on the land of its own regions', () {
      final outcome = c.read(gameStarterProvider).startNow(_fixtureScenario, const GameSetup(levels: ['easy']), faction: 'S');
      expect(outcome, isA<GameStarted>(), reason: outcome is StartFailed ? '${outcome.error}\n${outcome.trace}' : '');
      final s = c.read(gameStateProvider);
      expect(s.playerManager.humanPlayers.single.name, 'South');
      expect(s.playerManager.aiPlayers.single.name, 'North');
      final territory = FactionTerritory(s.regionLayer!, _fixtureScenario.start is SiteStart ? (_fixtureScenario.start as SiteStart).factions! : []);
      for (final b in s.buildings.where((b) => b.type == BuildingType.cityCenter)) {
        final wanted = b.ownerID == ScenarioStart.humanId ? 1 : 0; // South is faction 1, North faction 0
        expect(territory.factionIndexAt(b.position.x, b.position.y), wanted, reason: '${b.ownerID} at ${b.position}');
      }
      expect(s.buildings.where((b) => b.ownerID == ScenarioStart.humanId && b.type == BuildingType.cityCenter).length, 2, reason: 'capital and one city');
      expect(s.scenario?.regions, FixtureWorld.layerAId);
    });

    test('a second region layer on the same terrain gives its own factions and its own city names', () async {
      await Maps.ensureLoaded(FixtureWorld.mapId, layerId: FixtureWorld.layerBId, loader: _fixtureFiles);
      final onB = Scenario(
        id: 'fixture_test_b',
        title: 'Fixture, layer B',
        start: SiteStart(
          mapId: FixtureWorld.mapId,
          regions: FixtureWorld.layerBId,
          defaultFaction: 'WE',
          cities: const CityCount.byStrength([], otherwise: 0),
        ),
      );
      final outcome = c.read(gameStarterProvider).startNow(onB, const GameSetup(), faction: 'EA');
      expect(outcome, isA<GameStarted>(), reason: outcome is StartFailed ? '${outcome.error}\n${outcome.trace}' : '');
      final s = c.read(gameStateProvider);
      expect(s.map.mapId, FixtureWorld.mapId);
      expect(s.scenario?.regions, FixtureWorld.layerBId);
      expect(s.playerManager.humanPlayers.single.name, 'East');
      expect(s.playerManager.aiPlayers.single.name, 'West');
      final area = CityArea.of(s);
      expect({for (final city in area.cities) area.nameOf(city.id)}, {'West Town', 'East Town'}, reason: 'the names of layer B, not those of layer A');
      expect(s.regionLayer!.id, FixtureWorld.layerBId);
    });

    test('a faction of two regions has the cities at the sites of both', () {
      c.read(gameStarterProvider).startNow(_fixtureScenario, const GameSetup(), faction: 'N');
      final s = c.read(gameStateProvider);
      final cities = s.buildings.where((b) => b.ownerID == ScenarioStart.humanId && b.type == BuildingType.cityCenter).toList();
      expect(cities.length, 2);
      final names = CityArea.of(s).cities.map((city) => CityArea.of(s).nameOf(city.id)).toSet();
      expect(names, containsAll(['Northwest City', 'Northeast City']), reason: 'the region layer names them');
    });

    test('the computer players play the first rounds without errors', () {
      c.read(gameStarterProvider).startNow(_fixtureScenario, const GameSetup(levels: ['easy']), faction: 'N');
      CentralPlayers.verbose = false;
      final ctl = c.read(gameControllerProvider);
      for (var i = 0; i < 3; i++) {
        ctl.endTurn();
      }
      expect(c.read(gameStateProvider).turn, greaterThan(1));
    });
  });

  group('GameStarter', () {
    test('adopts the game: the empty state first, the generation raised, the profiles installed', () {
      final c = _container();
      final seen = <int>[];
      c.listen(gameStateProvider, (_, s) => seen.add(s.playerManager.playerCount));
      final outcome = c.read(gameStarterProvider).startNow(europe2020, const GameSetup(levels: ['hardRules']));
      expect(outcome, isA<GameStarted>());
      expect(seen, [0, europeNations.length]);
      expect(c.read(gameGenerationProvider), 1);
      final n = c.read(gameStateProvider.notifier);
      expect(n.centralPlayers.profileOf(c.read(gameStateProvider), 'ai_player_1').level, AiDifficulty.hardRules);
    });

    test('start loads what the scenario needs, calls onBuilding between loading and building, and returns when it is done', () async {
      final c = _container();
      final events = <String>[];
      final outcome = await c.read(gameStarterProvider).start(europe2020, const GameSetup(), onBuilding: () async {
        events.add('building, players: ${c.read(gameStateProvider).playerManager.playerCount}');
      });
      expect(outcome, isA<GameStarted>());
      expect(events, ['building, players: 0']);
      expect(c.read(gameStateProvider).playerManager.playerCount, europeNations.length);
    });

    test('a second start while one is running does nothing', () async {
      final c = _container();
      final starter = c.read(gameStarterProvider);
      final first = starter.start(europe2020, const GameSetup(), onBuilding: () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      final second = await starter.start(europe2020, const GameSetup());
      expect(second, isA<StartBusy>());
      expect(await first, isA<GameStarted>());
      expect(await starter.start(europe2020, const GameSetup()), isA<GameStarted>(), reason: 'free again');
    });

    test('a map that is not there is a failed start, and the game before stays', () async {
      final c = _container();
      final starter = c.read(gameStarterProvider);
      await starter.start(europe2020, const GameSetup());
      final before = c.read(gameStateProvider);
      final broken = Scenario(id: 'broken', title: 'Broken', start: SiteStart(mapId: 'mars', regions: 'mars_1', defaultFaction: 'X', cities: const CityCount.byStrength([], otherwise: 1)));
      final outcome = await starter.start(broken, const GameSetup());
      expect(outcome, isA<StartFailed>().having((o) => o.error, 'error', isA<StateError>()), reason: 'no loader is set: it was asked for the file');
      expect(c.read(gameStateProvider), before);
    });

    test('a loaded game: the map files it names are loaded first, then the game, and its players play on its levels', () async {
      await Maps.ensureLoaded(FixtureWorld.mapId, layerId: FixtureWorld.layerAId, loader: _fixtureFiles);
      final saved = GameState.empty().copyWith(
        map: TileMap.fixed(FixtureWorld.mapId, seed: 2),
        scenario: const ScenarioState(id: 'fixture_test', regions: FixtureWorld.layerAId),
        aiLevels: {'ai_player_1': 'medium'},
      );
      final text = jsonEncode(saved.toJson());
      WorldCatalog.reset(); // another process: nothing is loaded
      final c = _container(loader: _fixtureFiles);
      final outcome = await c.read(gameStarterProvider).loadText(text);
      expect(outcome, isA<GameStarted>(), reason: outcome is StartFailed ? '${outcome.error}' : '');
      expect(c.read(gameStateProvider).regionLayer?.id, FixtureWorld.layerAId);
      expect(c.read(gameStateProvider.notifier).centralPlayers.profileOf(c.read(gameStateProvider), 'ai_player_1').level, AiDifficulty.medium);
      expect(c.read(gameGenerationProvider), 1);
    });

    test('a loaded game whose map cannot be loaded is a failed load, and the game before stays', () async {
      final saved = GameState.empty().copyWith(map: TileMap.fixed('europe', seed: 1), scenario: const ScenarioState(id: 'x', regions: 'lost_layer'));
      final c = _container();
      final before = c.read(gameStateProvider);
      final outcome = await c.read(gameStarterProvider).load(saved.toJson());
      expect(outcome, isA<StartFailed>());
      expect(c.read(gameStateProvider), before);
    });

    test('a loaded Europe game needs no files: the map is built in', () async {
      final saved = startScenario(seed: 5).live;
      final c = _container();
      final outcome = await c.read(gameStarterProvider).load(saved.toJson());
      expect(outcome, isA<GameStarted>());
      expect(c.read(gameStateProvider).scenario, saved.scenario);
    });
  });
}
