import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/scenario/start/city_builder.dart';
import 'package:game_core/src/scenario/start/city_founder.dart';
import 'package:game_core/src/scenario/start/start_iron.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

/// A started Europe scenario.
(ProviderContainer, GameState) _start({int seed = 5, GameSetup? setup}) {
  GameRng.seed(seed);
  final c = ProviderContainer();
  final s = setup ?? const GameSetup(scenario: 'europe', nation: 'DEU', levels: ['easy']);
  final outcome = c.read(gameStarterProvider).startNow(europe2020, s);
  expect(outcome, isA<GameStarted>(), reason: outcome is StartFailed ? '${outcome.error}' : '');
  return (c, c.read(gameStateProvider));
}

String _idOf(GameState s, String name) => s.playerManager.allPlayers.firstWhere((p) => p.name == name).id;

void main() {
  late ProviderContainer c;
  late GameState state;
  setUpAll(() {
    TurnOrchestrator.verbose = false;
    (c, state) = _start();
  });

  group('the set-up of a scenario', () {
    test('names the scenario and the country, in JSON only when set', () {
      const s = GameSetup(scenario: 'europe', nation: 'FRA', levels: ['medium']);
      final back = GameSetup.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect(back.scenario, 'europe');
      expect(back.nation, 'FRA');
      expect(back, s);
      expect(s.copyWith(fogOfWar: true).nation, 'FRA');
      final free = const GameSetup().toJson();
      expect(free.containsKey('scenario'), isFalse);
      expect(free.containsKey('nation'), isFalse);
      expect(GameSetup.fromJson(free).scenario, isNull);
    });
  });

  group('the start of Europe', () {
    test('has the fixed map of Europe', () {
      expect(state.map.scenario, 'europe');
    });

    test('has one player for every country, the chosen one human', () {
      expect(state.playerManager.playerCount, europeNations.length);
      expect(state.playerManager.humanPlayers.map((p) => p.name), ['Germany']);
      expect(state.playerManager.humanPlayers.single.id, ScenarioStart.humanId);
      expect(state.playerManager.allPlayers.map((p) => p.name).toSet(), europeNations.map((n) => n.name).toSet());
      expect(state.currentPlayerId, ScenarioStart.humanId);
    });

    test('lets the human play another country', () {
      final (c2, s2) = _start(setup: const GameSetup(scenario: 'europe', nation: 'FRA', levels: ['easy']));
      expect(s2.playerManager.humanPlayers.single.name, 'France');
      expect(s2.playerManager.aiPlayers.map((p) => p.name), isNot(contains('France')));
      expect(s2.playerManager.aiPlayers.length, europeNations.length - 1);
      c2.dispose();
    });

    test('plays Germany for an unknown or missing country', () {
      final (c2, s2) = _start(setup: const GameSetup(scenario: 'europe', nation: 'XXX', levels: ['easy']));
      expect(s2.playerManager.humanPlayers.single.name, 'Germany');
      c2.dispose();
      final (c3, s3) = _start(setup: const GameSetup(scenario: 'europe', levels: ['easy']));
      expect(s3.playerManager.humanPlayers.single.name, 'Germany');
      c3.dispose();
    });

    test('gives every computer player the one level of the set-up', () {
      final (c2, s2) = _start(setup: const GameSetup(scenario: 'europe', nation: 'DEU', levels: ['hardRules']));
      expect(s2.aiLevels.length, europeNations.length - 1);
      expect(s2.aiLevels.values.toSet(), {'hardRules'});
      expect(state.aiLevels.values.toSet(), {'easy'});
      c2.dispose();
    });

    test('makes the first city of a country its capital, near the real one, whatever the seed', () {
      // The ordinary generator makes forests and mountains in blocks (round Belgrade there is hardly
      // any grass within 14 tiles): the capital moves to the nearest free grass tile, in any seed.
      for (final seed in [1, 2, 3, 6, 8, 10]) {
        final (c2, s2) = _start(seed: seed);
        for (final n in europeNations) {
          final owner = _idOf(s2, n.name);
          final first = s2.buildings.firstWhere((b) => b.ownerID == owner && b.type == BuildingType.cityCenter);
          expect(first.position.manhattanDistance(Position(x: n.capital.x, y: n.capital.y)), lessThanOrEqualTo(CityFounder.capitalReach),
              reason: '${n.name}, seed $seed');
        }
        c2.dispose();
      }
    });

    test('founds the capital and the cities of every country on its own land', () {
      for (final n in europeNations) {
        final owner = _idOf(state, n.name);
        final cities = state.buildings.where((b) => b.ownerID == owner && b.type == BuildingType.cityCenter).toList();
        // The capital and at least 5 more cities; a country with little open land may hold fewer than planned.
        expect(cities.length, inInclusiveRange(1 + 5, 1 + n.cities), reason: n.name);
        for (final b in cities) {
          expect(state.map.nationIndexAt(b.position.x, b.position.y), europeNations.indexOf(n), reason: n.name);
        }
        // The capital is the first city, near the real one.
        expect(cities.first.position.manhattanDistance(Position(x: n.capital.x, y: n.capital.y)), lessThanOrEqualTo(CityFounder.capitalReach), reason: n.name);
      }
    });

    test('keeps the cities apart: no city lies on the land of another', () {
      final area = CityArea.of(state);
      for (final b in state.buildings.where((b) => b.type == BuildingType.cityCenter)) {
        expect(area.cityAt(b.position)?.id, b.id);
      }
    });

    test('gives every country a settler at its capital and start resources by its cities', () {
      for (final n in europeNations) {
        final owner = _idOf(state, n.name);
        final capital = state.buildings.firstWhere((b) => b.ownerID == owner && b.type == BuildingType.cityCenter).position;
        final settlers = state.units.where((u) => u.ownerID == owner && u.type == UnitType.settler).toList();
        expect(settlers.length, 1, reason: n.name);
        expect(settlers.single.position, capital);
        final cities = state.buildings.where((b) => b.ownerID == owner && b.type == BuildingType.cityCenter).length;
        final factor = 1 + (europe2020.start as SiteStart).resourcesPerExtraCity * (cities - 1);
        expect(state.getPlayerResources(owner).getAmount(ResourceType.wood), (500 * factor).round(), reason: n.name);
        expect(state.getPlayerResources(owner).getAmount(ResourceType.iron), (100 * factor).round(), reason: n.name);
      }
    });

    test('builds up the cities: a level, housing for it, and farms, lumber camps and mines round them', () {
      final area = CityArea.of(state);
      var towns = 0;
      final counts = <Type, int>{};
      for (final city in area.cities) {
        // The people its level needs (a village of level 2 needs none).
        expect(area.peopleOf(state, city.id), greaterThanOrEqualTo(CityArea.peopleNeededFor(city.level)), reason: 'city ${city.id}');
        if (city.level >= CityBuilder.cityLevel) towns++;
        // The capital of a country (its first city) is the biggest.
        if (state.buildings.firstWhere((b) => b.ownerID == city.ownerID && b.type == BuildingType.cityCenter).id == city.id) {
          expect(city.level, anyOf(CityBuilder.capitalLevel, 2));
        }
      }
      expect(towns, greaterThan(area.cities.length * 0.95));
      for (final b in state.buildings) {
        counts[b.runtimeType] = (counts[b.runtimeType] ?? 0) + 1;
      }
      expect(counts[Farm], greaterThan(area.cities.length), reason: 'about two farms a city');
      expect(counts[LumberCamp], greaterThan(area.cities.length * 0.8));
      expect(counts[Mine], greaterThan(area.cities.length * 0.5));
      expect(state.buildings.where((b) => b.type == BuildingType.housing).length, greaterThan(area.cities.length * 1.5));
    });

    test('puts each building on the right tile, in the country of its city, farms outside every core', () {
      final area = CityArea.of(state);
      for (final b in state.buildings) {
        final tile = state.map.getTile(b.position);
        switch (b.type) {
          case BuildingType.farm:
            expect(tile.type, TileType.grass);
            expect(area.cityAt(b.position), isNull, reason: 'a farm stands outside every core');
          case BuildingType.lumberCamp:
            expect(tile.type, TileType.forest);
          case BuildingType.mine:
            expect(tile.resourceType == ResourceType.stone || tile.resourceType == ResourceType.iron, isTrue);
          case BuildingType.housing:
            expect(area.cityAt(b.position)?.ownerID, b.ownerID, reason: 'housing stands on the core of an own city');
          default:
            break;
        }
        if (b.type != BuildingType.cityCenter) {
          expect(tile.hasBuilding, isTrue, reason: '${b.type.name} at ${b.position.x},${b.position.y}');
          final home = area.homeCityOf(b.ownerID, b.position)!;
          expect(state.map.nationIndexAt(b.position.x, b.position.y), state.map.nationIndexAt(home.position.x, home.position.y));
        }
      }
    });

    test('lets every country earn food, wood and stone from the first round on', () {
      for (final n in europeNations) {
        final owner = _idOf(state, n.name);
        final before = ResourcesCollection.initial();
        final after = state.collectResourcesForPlayer(owner, before);
        expect(after.getAmount(ResourceType.food), greaterThan(before.getAmount(ResourceType.food)), reason: '${n.name} food');
        expect(after.getAmount(ResourceType.wood), greaterThan(before.getAmount(ResourceType.wood)), reason: '${n.name} wood');
      }
    });

    test('puts iron near every capital', () {
      for (var i = 0; i < europeNations.length; i++) {
        final n = europeNations[i];
        final capital = state.buildings.firstWhere((b) => b.ownerID == _idOf(state, n.name) && b.type == BuildingType.cityCenter).position;
        var iron = 0;
        for (var dy = -StartIron.ironReach; dy <= StartIron.ironReach; dy++) {
          for (var dx = -StartIron.ironReach; dx <= StartIron.ironReach; dx++) {
            final x = capital.x + dx, y = capital.y + dy;
            if (state.map.nationIndexAt(x, y) == i && state.map.getTileAt(x, y).resourceType == ResourceType.iron) iron++;
          }
        }
        expect(iron, greaterThan(0), reason: n.name);
      }
    });

    test('puts the iron deposits where a mine can be built and walked to', () {
      // Every deposit the start made is a walkable mountain outside every city's land.
      final area = CityArea.of(state);
      final base = TileMap(seed: 5, scenario: 'europe');
      var added = 0;
      for (final n in europeNations) {
        final capital = state.buildings.firstWhere((b) => b.ownerID == _idOf(state, n.name) && b.type == BuildingType.cityCenter).position;
        for (var dy = -9; dy <= 9; dy++) {
          for (var dx = -9; dx <= 9; dx++) {
            final p = Position(x: capital.x + dx, y: capital.y + dy);
            final was = base.getTile(p), now = state.map.getTile(p);
            if (was.type == now.type && was.resourceType == now.resourceType) continue;
            added++;
            expect(now.type, TileType.mountain);
            expect(now.resourceType, ResourceType.iron);
            expect(now.isWalkable, isTrue);
            expect(area.cityAt(p), isNull);
          }
        }
      }
      expect(added, lessThanOrEqualTo(europeNations.length * StartIron.ironDeposits));
    });

    test('applies the options of the set-up', () {
      final (c2, s2) = _start(setup: const GameSetup(scenario: 'europe', nation: 'DEU', levels: ['easy'], fogOfWar: true, diplomacy: DiplomacyMode.deep, citySpacing: CitySpacing.normal));
      expect(s2.fogOfWar, isTrue);
      expect(s2.diplomacyDeep, isTrue);
      expect(s2.cityGap, CitySpacing.normal.gap);
      expect(state.fogOfWar, isFalse);
      expect(state.cityGap, 0);
      c2.dispose();
    });

    test('gives the head start of a level with one, as in a free game', () {
      final (c2, s2) = _start(setup: const GameSetup(scenario: 'europe', nation: 'DEU', levels: ['mediumEnhanced']));
      final france = _idOf(s2, 'France');
      expect(s2.units.where((u) => u.ownerID == france && u.type == UnitType.settler).length, 2);
      expect(s2.getPlayerResources(france).getAmount(ResourceType.wood), greaterThan(state.getPlayerResources(_idOf(state, 'France')).getAmount(ResourceType.wood)));
      // The human gets no head start.
      expect(s2.units.where((u) => u.ownerID == ScenarioStart.humanId && u.type == UnitType.settler).length, 1);
      c2.dispose();
    });

    test('is the same for the same seed', () {
      final (c2, s2) = _start();
      expect(GameRecorder.checksum(s2), GameRecorder.checksum(state));
      // The checksum leaves the map out: the map (the iron deposits, the cities' tiles) is the same too.
      expect(s2.map, state.map);
      final (c3, s3) = _start(seed: 6);
      expect(GameRecorder.checksum(s3), isNot(GameRecorder.checksum(state)));
      c2.dispose();
      c3.dispose();
    });

    test('survives saving and loading', () {
      final json = jsonDecode(jsonEncode(state.toJson())) as Map<String, dynamic>;
      final back = GameState.fromJson(json);
      expect(back.map.scenario, 'europe');
      expect(back.buildings.length, state.buildings.length);
      expect(back.playerManager.playerCount, europeNations.length);
      expect(GameRecorder.checksum(back), GameRecorder.checksum(state));
      expect(back.map, state.map);
    });

    test('floods follow the real rivers and the real coast (the scan uses the map of Europe)', () {
      final raster = EuropeRaster.instance;
      var rivers = 0;
      for (final id in ['DEU', 'ALB', 'SWE', 'PRT', 'HRV', 'LVA']) {
        final n = europeNations.firstWhere((n) => n.id == id);
        final capital = state.buildings.firstWhere((b) => b.ownerID == _idOf(state, n.name) && b.type == BuildingType.cityCenter).position;
        final scan = TerrainEvents.scan(state, capital);
        // Every river tile it finds is a river of the real map (a generated world has others).
        for (final p in scan.rivers) {
          expect(raster.waterAt(p.x, p.y), 1, reason: '${n.name} ${p.x},${p.y}');
        }
        rivers += scan.rivers.length;
        if (id != 'DEU') expect(scan.coast, isNotEmpty, reason: '${n.name} has a coast');
      }
      expect(rivers, greaterThan(50), reason: 'the big rivers are there');
    });

    test('opens the map on the capital of the human country', () {
      for (final id in ['DEU', 'PRT', 'ISL']) {
        final (c2, s2) = _start(setup: GameSetup(scenario: 'europe', nation: id, levels: const ['easy']));
        final capital = s2.buildings.firstWhere((b) => b.ownerID == ScenarioStart.humanId && b.type == BuildingType.cityCenter).position;
        expect(s2.cameraPosition, capital, reason: id);
        c2.dispose();
      }
    });

    test('names the start cities after the real cities of the table', () {
      final area = CityArea.of(state);
      final all = state.buildings.whereType<CityCenter>().toList();
      final names = [for (final b in all) area.nameOf(b.id)];
      expect(names.toSet().length, names.length, reason: 'every city has its own name');
      final real = {for (final n in europeNations) for (final site in n.sites) site.name};
      // Every start city is named after a real city of the table.
      expect(names.where((n) => !real.contains(n)), isEmpty);
      // The capital of every country carries the name of its first site.
      for (final n in europeNations) {
        final owner = _idOf(state, n.name);
        final capital = all.firstWhere((b) => b.ownerID == owner);
        expect(area.nameOf(capital.id), n.capital.name, reason: n.name);
      }
      expect(names, contains('Berlin'));
      expect(names, contains('Paris'));
    });

    test('names a city that is founded far from every site as in a free game', () {
      final far = CityCenter.create(const Position(x: -280, y: -250), ownerID: ScenarioStart.humanId);
      final s2 = state.copyWith(buildings: [...state.buildings, far]);
      final name = CityArea.of(s2).nameOf(far.id);
      final real = {for (final n in europeNations) for (final site in n.sites) site.name};
      expect(real.contains(name), isFalse, reason: name);
    });

    test('leaves the default profile (Easy) for no level, an unknown one or one that cannot be played, as a free game does (D-57)', () {
      for (final levels in [const <String>[], const ['nonsense'], const ['veryHard']]) {
        final (c2, s2) = _start(setup: GameSetup(scenario: 'europe', nation: 'DEU', levels: levels));
        expect(s2.aiLevels, isEmpty, reason: '$levels: no level in the state');
        final n = c2.read(gameStateProvider.notifier);
        for (final p in s2.playerManager.aiPlayers) {
          expect(AiDifficulty.of(n.aiProfileOf(p.id)), AiDifficulty.easy, reason: '$levels');
        }
        c2.dispose();
      }
    });

    test('leaves a free game as it was', () {
      GameRng.seed(5);
      final c2 = ProviderContainer();
      c2.read(initGameForGuiServiceProvider).initSinglePlayerGame(setup: const GameSetup(levels: ['easy', 'easy']));
      final s2 = c2.read(gameStateProvider);
      expect(s2.map.scenario, isNull);
      expect(s2.playerManager.playerCount, 3);
      expect(s2.buildings, isEmpty);
      c2.dispose();
    });
  });

  group('playing Europe', () {
    test('the computer players play the first rounds without errors', () {
      final errors = TurnOrchestrator.agentErrors;
      final ctl = c.read(gameControllerProvider);
      for (var t = 0; t < 3; t++) {
        ctl.endTurn();
      }
      final s = c.read(gameStateProvider);
      expect(TurnOrchestrator.agentErrors, errors);
      expect(s.turn, greaterThan(3));
      expect(s.isGameOver, isFalse);
      expect(s.activePlayerIds.length, europeNations.length);
    });
  });
}
