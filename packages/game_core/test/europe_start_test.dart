import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_core/src/scenario/start/city_founder.dart';
import 'package:game_core/src/scenario/start/land_filler.dart';
import 'package:game_core/src/scenario/start/start_iron.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

/// A started Europe scenario.
(ProviderContainer, GameState) _start({int seed = 5, GameSetup? setup, String? nation = 'DEU'}) {
  GameRng.seed(seed);
  final c = ProviderContainer();
  final s = setup ?? const GameSetup(levels: ['easy']);
  final outcome = c.read(gameStarterProvider).startNow(europe2020, s, faction: nation);
  expect(outcome, isA<GameStarted>(), reason: outcome is StartFailed ? '${outcome.error}' : '');
  return (c, c.read(gameStateProvider));
}

String _idOf(GameState s, String name) => s.playerManager.allPlayers.firstWhere((p) => p.name == name).id;

void main() {
  CentralAi.install();
  late ProviderContainer c;
  late GameState state;
  setUpAll(() {
    CentralPlayers.verbose = false;
    (c, state) = _start();
  });

  group('the set-up of a scenario', () {
    test('names neither the scenario nor the country: a stored set-up that still has them reads as before', () {
      const s = GameSetup(levels: ['medium']);
      expect(GameSetup.fromJson({...s.toJson(), 'scenario': 'europe', 'nation': 'FRA'}), s);
      final json = s.toJson();
      expect(json.containsKey('scenario'), isFalse);
      expect(json.containsKey('nation'), isFalse);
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
      final (c2, s2) = _start(nation: 'FRA', setup: const GameSetup(levels: ['easy']));
      expect(s2.playerManager.humanPlayers.single.name, 'France');
      expect(s2.playerManager.aiPlayers.map((p) => p.name), isNot(contains('France')));
      expect(s2.playerManager.aiPlayers.length, europeNations.length - 1);
      c2.dispose();
    });

    test('plays Germany for an unknown or missing country', () {
      final (c2, s2) = _start(nation: 'XXX', setup: const GameSetup(levels: ['easy']));
      expect(s2.playerManager.humanPlayers.single.name, 'Germany');
      c2.dispose();
      final (c3, s3) = _start(nation: null, setup: const GameSetup(levels: ['easy']));
      expect(s3.playerManager.humanPlayers.single.name, 'Germany');
      c3.dispose();
    });

    test('gives every computer player the one level of the set-up', () {
      final (c2, s2) = _start(nation: 'DEU', setup: const GameSetup(levels: ['hardRules']));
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
        // The capital is the first city, near the real one, and it is the capital from the first moment.
        expect(cities.first.position.manhattanDistance(Position(x: n.capital.x, y: n.capital.y)), lessThanOrEqualTo(CityFounder.capitalReach), reason: n.name);
        expect(state.capitals[owner], cities.first.id, reason: n.name);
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
        final factor = 1 + StartProfile.standard.resourcesPerExtraCity! * (cities - 1);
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
        // (towns are of level 6 here, the capital of 8: three above the usual)
        if (city.level >= 6) towns++;
        // The capital of a country (its first city) is the biggest.
        if (state.buildings.firstWhere((b) => b.ownerID == city.ownerID && b.type == BuildingType.cityCenter).id == city.id) {
          expect(city.level, anyOf(8, 2));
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

    group('the build-up with walls, harbours and the tiers of the countries', () {
      // The ring of a city, restated from its definition (the builder works it out the same way): one step beyond the farthest
      // tile of its core, in its country, outside every core, on any land a unit can walk on (a wood, a field, stone, iron).
      List<Position> ringOf(CityArea area, CityCenter city) {
        var reach = 0;
        for (final p in area.coreOf(city.id)) {
          final d = p.manhattanDistance(city.position);
          if (d > reach) reach = d;
        }
        final home = state.map.nationIndexAt(city.position.x, city.position.y);
        final ring = reach + 1;
        return [
          for (var dy = -ring; dy <= ring; dy++)
            for (final sx in (ring - dy.abs()) == 0 ? const [0] : [-(ring - dy.abs()), ring - dy.abs()])
              if (state.map.nationIndexAt(city.position.x + sx, city.position.y + dy) == home &&
                  area.cityAt(Position(x: city.position.x + sx, y: city.position.y + dy)) == null &&
                  state.map.getTile(Position(x: city.position.x + sx, y: city.position.y + dy)).isWalkable)
                Position(x: city.position.x + sx, y: city.position.y + dy),
        ];
      }

      test('walls: every tile of the ring of every city is a wall (a harbour at the water is a gate), never a field, a camp or a mine of the countryside', () {
        final area = CityArea.of(state);
        final at = {for (final b in state.buildings) b.position: b};
        var tiles = 0, walls = 0, minesInRing = 0;
        for (final city in area.cities) {
          for (final p in ringOf(area, city)) {
            tiles++;
            final b = at[p];
            expect(b, isNotNull, reason: 'a free tile of the ring of city ${city.id} at ${p.x},${p.y}');
            // The ring tiles of all cities are kept free of farms and camps: a wall, a harbour where the water reaches the wall, and
            // at most one mine on the iron that a country has nowhere else (see the iron test).
            expect(b!.type, anyOf(BuildingType.wall, BuildingType.harbour, BuildingType.mine), reason: '${b.type.name} at ${p.x},${p.y}');
            if (b.type == BuildingType.wall) walls++;
            if (b.type == BuildingType.mine) minesInRing++;
          }
        }
        expect(tiles, greaterThan(area.cities.length * 8), reason: 'a ring is some tens of tiles');
        expect(walls, greaterThan(tiles * 0.97), reason: 'the ring is a wall nearly everywhere');
        expect(minesInRing, lessThanOrEqualTo(europeNations.length ~/ 4), reason: 'a mine in the ring is the rare exception');
        // A harbour takes a tile of the ring only as the first of its city, where no other tile at the water will do (26 on this seed
        // when every harbour could).
        final harbours = state.buildings.where((b) => b.type == BuildingType.harbour).toList();
        var harboursInRing = 0;
        for (final city in area.cities) {
          for (final p in ringOf(area, city)) {
            if (at[p]?.type == BuildingType.harbour) harboursInRing++;
          }
        }
        expect(harbours.length, greaterThan(100));
        expect(harboursInRing, lessThan(22), reason: 'a second harbour of a city stands inside the ring');
      });

      test('walls: they stand in the country of their city, on land a unit can walk on, of level 4, on no core of another city', () {
        final area = CityArea.of(state);
        var walls = 0;
        for (final b in state.buildings.where((b) => b.type == BuildingType.wall)) {
          walls++;
          final home = area.homeCityOf(b.ownerID, b.position);
          expect(home, isNotNull);
          final core = area.cityAt(b.position);
          expect(core == null || core.id == home!.id, isTrue, reason: 'a wall on the core of another city at ${b.position.x},${b.position.y}');
          expect(state.map.getTile(b.position).isWalkable, isTrue);
          expect(b.level, 4);
          expect(state.map.nationIndexAt(b.position.x, b.position.y), state.map.nationIndexAt(home!.position.x, home.position.y));
        }
        expect(walls, greaterThan(area.cities.length * 5));
      });

      test('walls: along the border a wall runs on the own side where the ring would cross it, so the ring is closed there too', () {
        final area = CityArea.of(state);
        final at = {for (final b in state.buildings) b.position: b};
        bool foreignLand(int x, int y, int home) {
          final n = state.map.nationIndexAt(x, y);
          return n >= 0 && n != home && state.map.getTileAt(x, y).type != TileType.water;
        }

        var border = 0, walls = 0;
        for (final city in area.cities) {
          var reach = 0;
          for (final p in area.coreOf(city.id)) {
            final d = p.manhattanDistance(city.position);
            if (d > reach) reach = d;
          }
          final ring = reach + 1;
          final home = state.map.nationIndexAt(city.position.x, city.position.y);
          for (var dy = -ring; dy <= ring; dy++) {
            for (var dx = -ring; dx <= ring; dx++) {
              if (dx.abs() + dy.abs() > ring) continue;
              final p = Position(x: city.position.x + dx, y: city.position.y + dy);
              if (state.map.nationIndexAt(p.x, p.y) != home || !state.map.getTile(p).isWalkable) continue;
              final core = area.cityAt(p);
              if (core != null && core.id != city.id) continue; // the core of another city is not walled through
              if (![(1, 0), (-1, 0), (0, 1), (0, -1)].any((d) => foreignLand(p.x + d.$1, p.y + d.$2, home))) continue;
              border++;
              final b = at[p];
              expect(b, isNotNull, reason: 'a free tile at the border of city ${city.id} at ${p.x},${p.y}');
              if (core == null) {
                // Outside the cores nothing but the wall (or a harbour at the water) stands there.
                expect(b!.type, anyOf(BuildingType.wall, BuildingType.harbour), reason: '${b.type.name} at ${p.x},${p.y}');
              } else {
                // On the core of the city the housing has the tile first, the wall takes it where it is still free.
                expect(b!.type,
                    anyOf(BuildingType.wall, BuildingType.harbour, BuildingType.cityCenter, BuildingType.housing, BuildingType.library, BuildingType.university),
                    reason: '${b.type.name} at ${p.x},${p.y}');
              }
              if (b.type == BuildingType.wall) walls++;
            }
          }
        }
        expect(border, greaterThan(100), reason: 'Europe has many cities at a border');
        expect(walls, greaterThan(border * 0.7), reason: 'the rest are city centres and the housing of the border towns, which have their tiles first');
      });

      test('walls: they run over wood, fields, stone and iron', () {
        final walls = {for (final b in state.buildings) if (b.type == BuildingType.wall) b.position};
        final on = <ResourceType?, int>{};
        var onWood = 0;
        for (final p in walls) {
          final t = state.map.getTile(p);
          on[t.resourceType] = (on[t.resourceType] ?? 0) + 1;
          if (t.type == TileType.forest) onWood++;
        }
        expect(onWood, greaterThan(0), reason: 'a wall runs through a wood');
        expect(on[ResourceType.stone] ?? 0, greaterThan(0), reason: 'a wall runs over stone');
        expect(on[ResourceType.food] ?? 0, greaterThan(0), reason: 'a wall runs over a field');
        expect(on[ResourceType.iron] ?? 0, greaterThan(0), reason: 'a wall runs over iron: the mines go elsewhere');
      });

      test('every country has iron it can still mine near its capital, whatever the seed (a game draws its own)', () {
        // Seeds that failed in earlier tries (1 to 33: the iron walled or no site for a deposit), and 56: the wall along the border
        // covered the iron in the core of Slovenia, and the only other iron lay in the land of a neighbour.
        for (final seed in [1, 2, 4, 7, 8, 16, 19, 21, 29, 30, 33, 56]) {
          final (c, s) = _start(seed: seed);
          addTearDown(c.dispose);
          final at = {for (final b in s.buildings) b.position: b};
          for (final n in europeNations) {
            final owner = _idOf(s, n.name);
            final capital = s.buildings.firstWhere((b) => b.ownerID == owner && b.type == BuildingType.cityCenter).position;
            final home = s.map.nationIndexAt(capital.x, capital.y);
            var minable = 0;
            for (var dy = -StartIron.ironReach; dy <= StartIron.ironReach; dy++) {
              for (var dx = -StartIron.ironReach; dx <= StartIron.ironReach; dx++) {
                final p = Position(x: capital.x + dx, y: capital.y + dy);
                if (s.map.nationIndexAt(p.x, p.y) != home || s.map.getTile(p).resourceType != ResourceType.iron) continue;
                final b = at[p];
                // A free tile counts if the game lets this country build a mine there (not in the land of a neighbour).
                if (b == null ? BuildRules.zoneError(s, owner, BuildingType.mine, p) == null : b.type == BuildingType.mine) minable++;
              }
            }
            expect(minable, greaterThan(0), reason: 'seed $seed: ${n.name} has no iron left to mine near its capital');
          }
        }
      });

      test('the fields, camps and mines of a city stand at most three tiles beyond its claim, and some do (the room beyond the ring)', () {
        final area = CityArea.of(state);
        var beyond = 0, total = 0;
        for (final b in state.buildings) {
          // The fields, camps and mines of the cities are of level 4; the outposts that fill the land are of level 8 (see the land tests).
          if (b.level != 4 || (b.type != BuildingType.farm && b.type != BuildingType.lumberCamp && b.type != BuildingType.mine)) continue;
          final home = area.homeCityOf(b.ownerID, b.position)!;
          final far = b.position.manhattanDistance(home.position) - CityArea.claimRadiusFor(home.level);
          total++;
          expect(far, lessThanOrEqualTo(3), reason: '${b.type.name} at ${b.position.x},${b.position.y}');
          if (far > 0) beyond++;
        }
        expect(beyond, greaterThan(total * 0.05), reason: 'the ring takes the inner band of the countryside: the rest lies beyond');
      });

      test('harbours: each stands at the water, where the game lets a harbour stand, in the country of its owner', () {
        final harbours = state.buildings.where((b) => b.type == BuildingType.harbour).toList();
        expect(harbours.length, greaterThan(40), reason: 'Europe has a long coast');
        for (final h in harbours) {
          expect(BuildRules.touchesWater(state, h.position), isTrue, reason: 'harbour at ${h.position.x},${h.position.y}');
          expect(BuildRules.zoneError(state, h.ownerID, BuildingType.harbour, h.position), isNull);
        }
        // At most as many as the preset of the strongest tier gives a city, whatever the lakes and seas.
        for (final n in europeNations) {
          final owner = _idOf(state, n.name);
          final cities = state.buildings.where((b) => b.ownerID == owner && b.type == BuildingType.cityCenter).length;
          expect(harbours.where((h) => h.ownerID == owner).length, lessThanOrEqualTo(cities * 2), reason: n.name);
        }
      });

      test('the stronger the country, the more stands round each of its cities', () {
        double perCity(String name, BuildingType type) {
          final owner = _idOf(state, name);
          final mine = state.buildings.where((b) => b.ownerID == owner).toList();
          return mine.where((b) => b.type == type).length / mine.where((b) => b.type == BuildingType.cityCenter).length;
        }

        // Germany is in the strongest tier, Estonia in the smallest.
        expect(perCity('Germany', BuildingType.farm), greaterThan(perCity('Estonia', BuildingType.farm) + 2));
        expect(perCity('Germany', BuildingType.housing), greaterThan(perCity('Estonia', BuildingType.housing)));
        expect(perCity('Germany', BuildingType.farm), greaterThan(6), reason: 'a lot of farms round a city of the strongest tier');
      });

      test('keeps the cities towns: the build-up does not make a city a village for lack of room', () {
        final cities = CityArea.of(state).cities;
        expect(cities.where((c) => c.level < 3).length, lessThan(cities.length * 0.02));
      });
    });

    group('the land of the countries: a wall along the border and outposts that fill the inside (concept D-90)', () {
      final start = europe2020.start as SiteStart;
      final layer = Maps.layerOf(start.regions);
      final factions = start.factionsOn(layer);
      final territory = FactionTerritory(layer, factions);

      test('every country holds most of its land through its buildings, and the neighbours hold little of it', () {
        final land = Territory.of(state);
        final f = layer.frame;
        final tiles = List<int>.filled(factions.length, 0), own = List<int>.filled(factions.length, 0), foreign = List<int>.filled(factions.length, 0);
        for (var y = f.minY; y <= f.maxY; y++) {
          for (var x = f.minX; x <= f.maxX; x++) {
            final h = territory.factionIndexAt(x, y);
            if (h < 0 || state.map.getTileAt(x, y).type == TileType.water) continue;
            tiles[h]++;
            final o = land.ownerIdAt(x, y);
            if (o == null) continue;
            if (o == _idOf(state, factions[h].name)) {
              own[h]++;
            } else {
              foreign[h]++;
            }
          }
        }
        final all = tiles.fold<int>(0, (a, b) => a + b);
        expect(own.fold<int>(0, (a, b) => a + b), greaterThan(all * 0.85), reason: 'Europe holds its land (18 % before the land was built up)');
        expect(foreign.fold<int>(0, (a, b) => a + b), lessThan(all * 0.03), reason: 'no claim reaches far over a border');
        for (var h = 0; h < factions.length; h++) {
          expect(own[h], greaterThan(tiles[h] * 0.6), reason: '${factions[h].name} holds its land');
        }
      });

      test('a wall runs along every border: the free tiles that touch land of another country hold a building', () {
        final area = CityArea.of(state);
        final at = {for (final b in state.buildings) b.position: b};
        final f = layer.frame;
        var border = 0, built = 0, walls = 0;
        for (var y = f.minY; y <= f.maxY; y++) {
          for (var x = f.minX; x <= f.maxX; x++) {
            final h = territory.factionIndexAt(x, y);
            if (h < 0) continue;
            final p = Position(x: x, y: y);
            final t = state.map.getTile(p);
            if (!t.isWalkable || t.resourceType == ResourceType.iron || area.cityAt(p) != null) continue;
            final touches = [(1, 0), (-1, 0), (0, 1), (0, -1)].any((d) {
              final g = territory.factionIndexAt(x + d.$1, y + d.$2);
              return g >= 0 && g != h && state.map.getTileAt(x + d.$1, y + d.$2).type != TileType.water;
            });
            if (!touches) continue;
            border++;
            final b = at[p];
            if (b != null) built++;
            if (b?.type == BuildingType.wall) walls++;
          }
        }
        expect(border, greaterThan(2000), reason: 'Europe has a long land border');
        expect(built, greaterThan(border * 0.97), reason: 'the border is closed (a wall, or what stood there)');
        expect(walls, greaterThan(border * 0.8));
      });

      test('the outposts that fill the land: level 8, outside every core, legal, and their claims stay inside the country', () {
        final area = CityArea.of(state);
        var outposts = 0;
        for (final b in state.buildings) {
          if (b.level != 8 || (b.type != BuildingType.farm && b.type != BuildingType.lumberCamp && b.type != BuildingType.mine)) continue;
          outposts++;
          expect(area.cityAt(b.position), isNull, reason: '${b.type.name} on a core at ${b.position.x},${b.position.y}');
          final home = territory.factionIndexAt(b.position.x, b.position.y);
          expect(_idOf(state, factions[home].name), b.ownerID, reason: 'an outpost stands in the country of its owner');
          for (var dy = -2; dy <= 2; dy++) {
            for (var dx = -(2 - dy.abs()); dx <= 2 - dy.abs(); dx++) {
              expect(territory.factionIndexAt(b.position.x + dx, b.position.y + dy), home,
                  reason: 'the claim of the ${b.type.name} at ${b.position.x},${b.position.y} reaches over the border');
            }
          }
        }
        expect(outposts, greaterThan(3000), reason: 'the land is filled');
      });

      test('the outposts stand where the game lets them and where the cities do not hold the land (checked against the land before the fill)', () {
        // The start without the land: the state the filler works on. The filler then runs on it, and what it adds is checked against it
        // (in the finished game every building tile is its owner's, so the rule can only be checked against the land before).
        GameRng.seed(5);
        final c0 = ProviderContainer();
        addTearDown(c0.dispose);
        final noLand = Scenario(
            id: 'europe_2020_no_land', title: 'no land', start: europe2020.start, profile: StartProfile(citiesByStrength: europe2020.profile.citiesByStrength));
        expect(c0.read(gameStarterProvider).startNow(noLand, const GameSetup(levels: ['easy']), faction: 'DEU'), isA<GameStarted>());
        final s0 = c0.read(gameStateProvider);
        final owners = [for (final f in factions) _idOf(s0, f.name)];
        final filled = LandFiller.fill(s0, territory, owners, (_) => const LandPreset());
        final held = Territory.of(s0);
        var outposts = 0;
        for (final b in filled.buildings.sublist(s0.buildings.length)) {
          if (b.type == BuildingType.wall) continue;
          outposts++;
          expect(BuildRules.zoneError(s0, b.ownerID, b.type, b.position), isNull,
              reason: 'the ${b.type.name} at ${b.position.x},${b.position.y} may not stand there');
          var fresh = 0;
          for (var dy = -2; dy <= 2; dy++) {
            for (var dx = -(2 - dy.abs()); dx <= 2 - dy.abs(); dx++) {
              if (held.ownerIdAt(b.position.x + dx, b.position.y + dy) == null) fresh++;
            }
          }
          expect(fresh, greaterThanOrEqualTo(5), reason: 'the cities hold the land of the ${b.type.name} at ${b.position.x},${b.position.y} already');
        }
        expect(outposts, greaterThan(3000));
      });

      test('Europe, Middle Ages switches the same land preset on (concept D-91); a scenario that says nothing has none', () {
        expect(europeMedieval.profile.land, isNotNull);
        expect(europeMedieval.profile.land!.fillLevel, europe2020.profile.land!.fillLevel);
        expect(Scenario.free.profile.land, isNull);
      });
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
            // A start farm on plain grass stands on a ploughed, empty field.
            if (now.isFarmland && now.resourceAmount == 0 && state.getBuildingAt(p) is Farm) continue;
            added++;
            expect(now.type, TileType.mountain);
            expect(now.resourceType, ResourceType.iron);
            expect(now.isWalkable, isTrue);
            expect(area.cityAt(p), isNull);
          }
        }
      }
      // At most the deposits of the iron start, and one more for a country whose iron the rings of walls would cover (the builder lays
      // it on free grass outside every ring).
      expect(added, lessThanOrEqualTo(europeNations.length * (StartIron.ironDeposits + 1)));
    });

    test('applies the options of the set-up, but no city spacing: the map places the cities', () {
      final (c2, s2) = _start(nation: 'DEU', setup: const GameSetup(levels: ['easy'], fogOfWar: true, citySpacing: CitySpacing.normal));
      expect(s2.fogOfWar, isTrue);
      expect(s2.cityGap, 0);
      expect(state.fogOfWar, isFalse);
      expect(state.cityGap, 0);
      c2.dispose();
    });

    test('gives the head start of a level with one, as in a free game', () {
      final (c2, s2) = _start(nation: 'DEU', setup: const GameSetup(levels: ['mediumEnhanced']));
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
        final (c2, s2) = _start(nation: id, setup: GameSetup(levels: const ['easy']));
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
        final (c2, s2) = _start(nation: 'DEU', setup: GameSetup(levels: levels));
        expect(s2.aiLevels, isEmpty, reason: '$levels: no level in the state');
        final n = c2.read(gameStateProvider.notifier);
        for (final p in s2.playerManager.aiPlayers) {
          expect(n.centralPlayers.profileOf(c2.read(gameStateProvider), p.id).level, AiDifficulty.easy, reason: '$levels');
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
      final errors = CentralPlayers.agentErrors;
      final ctl = c.read(gameControllerProvider);
      for (var t = 0; t < 3; t++) {
        ctl.endTurn();
      }
      final s = c.read(gameStateProvider);
      expect(CentralPlayers.agentErrors, errors);
      expect(s.turn, greaterThan(3));
      expect(s.isGameOver, isFalse);
      expect(s.activePlayerIds.length, europeNations.length);
    });
  });
}
