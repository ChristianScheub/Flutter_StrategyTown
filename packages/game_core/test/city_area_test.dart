import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Grass everywhere from -20 to 20, with [water] and [stone] tiles.
GameState land({
  List<Building> buildings = const [],
  List<Unit> units = const [],
  Set<Position> water = const {},
  Set<Position> stone = const {},
  Set<String> done = const {},
}) {
  var map = TileMap(seed: 1);
  for (var x = -20; x <= 20; x++) {
    for (var y = -20; y <= 20; y++) {
      final p = pos(x, y);
      map = map.withTile(Tile(
        position: p,
        type: water.contains(p) ? TileType.water : TileType.grass,
        resourceType: stone.contains(p) ? ResourceType.stone : null,
        resourceAmount: stone.contains(p) ? 100 : 0,
        hasBuilding: buildings.any((b) => b.position == p),
      ));
    }
  }
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: units,
        buildings: buildings,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        research: {'player': PlayerResearch(completed: done)},
      );
  var res = s.getPlayerResources('player');
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  return s.updatePlayerResources('player', res);
}

Building city(int x, int y, {String owner = 'player', int level = 1}) =>
    Building.create(BuildingType.cityCenter, pos(x, y), ownerID: owner).copyWith(level: level);

Building bld(BuildingType t, int x, int y, {String owner = 'player', int level = 1}) =>
    Building.create(t, pos(x, y), ownerID: owner).copyWith(level: level);

Unit architect(int x, int y, {String owner = 'player'}) => UnitFactory.createUnit(UnitType.architect, pos(x, y), ownerID: owner);

void main() {
  setUp(() => GameRng.seed(1));

  group('the core of a city', () {
    test('grows with the city level: radius 2, 3, 4, 5, 6 ...', () {
      for (final (level, tiles) in [(1, 13), (2, 13), (3, 25), (4, 25), (5, 41), (6, 41), (7, 61), (9, 85), (11, 113)]) {
        final c = city(0, 0, level: level);
        final area = CityArea.of(land(buildings: [c]));
        expect(area.coreOf(c.id).length, tiles, reason: 'level $level');
      }
    });

    test('is filled up with the nearest grass when water leaves too few building sites', () {
      // Water east and south of the city: the radius-2 core has 6 sites.
      final water = {
        for (var x = -20; x <= 20; x++)
          for (var y = -20; y <= 20; y++)
            if (x >= 1 || y >= 1) pos(x, y)
      };
      final c = city(0, 0);
      final area = CityArea.of(land(buildings: [c], water: water));
      expect(area.sitesOf(c.id), CityArea.minSitesFor(1));
            expect(area.coreOf(c.id).any((p) => p.manhattanDistance(c.position) == 3), isTrue);
    });

    test('building on it never moves it', () {
      final c = city(0, 0);
      final s = land(buildings: [c]);
      final before = CityArea.of(s).coreOf(c.id).toSet();
      final built = land(buildings: [c, bld(BuildingType.library, 1, 0), bld(BuildingType.housing, 0, 1)]);
      expect(CityArea.of(built).coreOf(c.id).toSet(), before);
    });

    test('a tile between two own cities belongs to the nearer, on a tie to the older', () {
      final a = city(0, 0), b = city(4, 0);
      final area = CityArea.of(land(buildings: [a, b]));
      expect(area.cityAt(pos(1, 0))!.id, a.id);
      expect(area.cityAt(pos(3, 0))!.id, b.id);
      expect(area.cityAt(pos(2, 0))!.id, a.id, reason: 'tie: the older one');
    });

    test("a tile between cities of two players belongs to the nearer one, whoever is older", () {
      final theirs = city(0, 0, owner: 'ai_player'), mine = city(3, 0);
      final area = CityArea.of(land(buildings: [theirs, mine]));
      expect(area.ownerAt(pos(2, 0)), 'player', reason: 'nearer to mine');
      expect(area.ownerAt(pos(1, 0)), 'ai_player');
      expect(area.ownerAt(pos(3, 0)), 'player', reason: 'a city centre is always its own');
    });

    test('names are fixed by the position and never twice', () {
      final cities = [for (var i = 0; i < 12; i++) city(i * 7, 0)];
      final area = CityArea.of(land(buildings: cities));
      final names = [for (final c in cities) area.nameOf(c.id)];
      expect(names.toSet().length, names.length);
      final again = CityArea.of(land(buildings: cities.reversed.toList().reversed.toList()));
      expect([for (final c in cities) again.nameOf(c.id)], names);
    });
  });

  group('where buildings may stand', () {
    test('city buildings only on own city tiles', () {
      final c = city(0, 0);
      final inside = architect(1, 0), outside = architect(5, 0);
      final s = land(buildings: [c], units: [inside, outside]);
      expect(BuildRules.buildWithUnit(s, 'player', inside.id, BuildingType.library).ok, isTrue);
      expect(BuildRules.buildWithUnit(s, 'player', outside.id, BuildingType.library).error, ActionError.notInCityArea);
      expect(BuildRules.buildWithUnit(s, 'player', outside.id, BuildingType.housing).error, ActionError.notInCityArea);
    });

    test('farms, fortresses and airfields not on city tiles; walls and towers anywhere of mine', () {
      final c = city(0, 0);
      final farmer = UnitFactory.createUnit(UnitType.farmer, pos(1, 0), ownerID: 'player');
      final a = architect(0, 1);
      final s = land(buildings: [c], units: [farmer, a], done: {'fortification', 'flight'});
      expect(BuildRules.buildWithUnit(s, 'player', farmer.id, BuildingType.farm).error, ActionError.reservedForCity);
      expect(BuildRules.buildWithUnit(s, 'player', a.id, BuildingType.fortress).error, ActionError.reservedForCity);
      expect(BuildRules.buildWithUnit(s, 'player', a.id, BuildingType.wall).ok, isTrue);
      expect(BuildRules.buildWithUnit(s, 'player', a.id, BuildingType.defensiveTower).ok, isTrue);
      final out = UnitFactory.createUnit(UnitType.farmer, pos(4, 0), ownerID: 'player');
      final open = land(buildings: [c], units: [out]);
      expect(BuildRules.buildWithUnit(open, 'player', out.id, BuildingType.farm).error, ActionError.cannotBuildHere, reason: 'no field');
      final field = open.map.getTile(pos(4, 0)).copyWith(resourceType: ResourceType.food);
      expect(BuildRules.buildWithUnit(open.copyWith(map: open.map.withTile(field)), 'player', out.id, BuildingType.farm).ok, isTrue);
    });

    test("nobody builds on another player's city tiles, nor founds a city there", () {
      final theirs = city(0, 0, owner: 'ai_player');
      final a = architect(1, 0);
      final settler = UnitFactory.createUnit(UnitType.settler, pos(0, 2), ownerID: 'player');
      final s = land(buildings: [theirs], units: [a, settler]);
      expect(BuildRules.buildWithUnit(s, 'player', a.id, BuildingType.wall).error, ActionError.foreignCityArea);
      expect(BuildRules.foundCity(s, 'player', settler.id).error, ActionError.foreignCityArea);
      expect(BuildRules.buildAt(s, 'player', BuildingType.wall, pos(-1, 0)).error, ActionError.foreignCityArea);
    });

    test('no new city on the own city tiles either', () {
      final c = city(0, 0);
      final near = UnitFactory.createUnit(UnitType.settler, pos(2, 0), ownerID: 'player');
      final far = UnitFactory.createUnit(UnitType.settler, pos(6, 0), ownerID: 'player');
      final s = land(buildings: [c], units: [near, far]);
      expect(BuildRules.foundCity(s, 'player', near.id).error, ActionError.tooCloseToCity);
      expect(BuildRules.foundCity(s, 'player', far.id).ok, isTrue);
    });

    test('a harbour on a city tile at the coast or right next to the city tiles', () {
      // Two tiles wide: a harbour needs open water, not a one tile creek.
      final water = {for (var y = -20; y <= 20; y++) ...[pos(4, y), pos(5, y)]};
      final c = city(0, 0);
      final edge = architect(3, 0); // distance 3: next to the core, at the water
      final far = architect(3, 6);
      final s = land(buildings: [c], units: [edge, far], water: water, done: {'seafaring'});
      expect(BuildRules.buildWithUnit(s, 'player', edge.id, BuildingType.harbour).ok, isTrue);
      expect(BuildRules.buildWithUnit(s, 'player', far.id, BuildingType.harbour).error, ActionError.notInCityArea);
    });

    test('a village holds one university, a town two', () {
      final village = city(0, 0);
      final a = architect(1, 0);
      final one = land(buildings: [village, bld(BuildingType.university, 0, 1)], units: [a]);
      expect(BuildRules.buildWithUnit(one, 'player', a.id, BuildingType.university).error, ActionError.cityLimit);
      final town = land(buildings: [city(0, 0, level: 3), bld(BuildingType.university, 0, 1)], units: [a]);
      expect(BuildRules.buildWithUnit(town, 'player', a.id, BuildingType.university).ok, isTrue);
    });

    test('landmarks: from a city of level 5, one place there, each kind once', () {
      final a = architect(1, 0);
      final small = land(buildings: [city(0, 0, level: 4)], units: [a]);
      expect(BuildRules.buildWithUnit(small, 'player', a.id, BuildingType.granary).error, ActionError.cityTooSmall);
      final big = city(0, 0, level: 5);
      final s = land(buildings: [big], units: [a]);
      expect(BuildRules.buildWithUnit(s, 'player', a.id, BuildingType.granary).ok, isTrue);
      final full = land(buildings: [big, bld(BuildingType.arena, 0, 1)], units: [a]);
      expect(BuildRules.buildWithUnit(full, 'player', a.id, BuildingType.granary).error, ActionError.cityLimit);
      final twice = land(buildings: [big, city(12, 0, level: 5), bld(BuildingType.granary, 12, 1)], units: [a]);
      expect(BuildRules.buildWithUnit(twice, 'player', a.id, BuildingType.granary).error, ActionError.alreadyBuilt);
      expect(BuildRules.buildWithUnit(s, 'player', a.id, BuildingType.lighthouse).error, ActionError.needsCoast);
    });

    test('buildings off their place stay, keep working and count as legacy', () {
      final c = city(0, 0);
      final farm = bld(BuildingType.farm, 1, 0);
      final library = bld(BuildingType.library, 9, 0);
      final wall = bld(BuildingType.wall, 0, 1);
      final area = CityArea.of(land(buildings: [c, farm, library, wall]));
      expect(area.isLegacy(farm), isTrue);
      expect(area.isLegacy(library), isTrue);
      expect(area.isLegacy(wall), isFalse);
    });
  });

  group('the kept counts of a city', () {
    test('countOf and landmarksIn follow countIn when the city, the question or the buildings change', () {
      final a = city(0, 0, level: 5), b = city(12, 0, level: 5);
      final s = land(buildings: [
        a,
        b,
        bld(BuildingType.university, 1, 0),
        bld(BuildingType.university, 0, 1),
        bld(BuildingType.university, 11, 0, owner: 'ai'),
        bld(BuildingType.granary, 13, 0),
      ]);
      final fewer = s.copyWith(buildings: [for (final x in s.buildings) if (x.position != pos(0, 1)) x]);
      final area = CityArea.of(s);
      for (final state in [s, s, fewer, s]) {
        for (final c in [a, b, a]) {
          for (final owner in ['player', 'ai']) {
            for (final type in [BuildingType.university, BuildingType.missileSilo]) {
              expect(area.countOf(state, c.id, type, owner),
                  area.countIn(state, c.id, (x) => x.type == type && x.ownerID == owner));
            }
          }
          expect(area.landmarksIn(state, c.id), area.countIn(state, c.id, (x) => landmarkTypes.contains(x.type)));
        }
      }
      expect(area.countOf(s, a.id, BuildingType.university, 'player'), 2);
      expect(area.countOf(fewer, a.id, BuildingType.university, 'player'), 1);
      expect(area.landmarksIn(s, b.id), 1);
    });
  });

  group('city growth', () {
    test('people come from the level and from housing, one more next to other housing', () {
      final c = city(0, 0, level: 2);
      final s = land(buildings: [c, bld(BuildingType.housing, 1, 0), bld(BuildingType.housing, 2, 0, level: 2)]);
      // 2*2 + 3 + 6 + 2 (each house has the other next to it)
      expect(CityArea.of(s).peopleOf(s, c.id), 4 + 3 + 6 + 2);
    });

    test('a town needs 10 people, a city 18; one capital per player', () {
      final c = city(0, 0, level: 2);
      final poor = land(buildings: [c]);
      expect(BuildRules.upgradeBuilding(poor, 'player', c.id).error, ActionError.needsPeople);
      final housed = land(buildings: [c, bld(BuildingType.housing, 1, 0, level: 2)]);
      expect(BuildRules.upgradeBuilding(housed, 'player', c.id).ok, isTrue);
      final one = city(0, 0, level: 7), capital = city(12, 0, level: 8);
      final houses = [for (var i = 1; i <= 4; i++) bld(BuildingType.housing, i, 0, level: 3)];
      final s = land(buildings: [one, capital, ...houses]);
      expect(BuildRules.upgradeBuilding(s, 'player', one.id).error, ActionError.capitalTaken);
    });

    test('the countryside of a bigger city yields more, up to +20 %', () {
      double food(int level) {
        final c = city(0, 0, level: level);
        final s = land(buildings: [c, bld(BuildingType.farm, 4, 0), bld(BuildingType.farm, 15, 0)]);
        return UpkeepRules.foodIncome(s, 'player').toDouble();
      }
      final farm = (Building.create(BuildingType.farm, pos(0, 0), ownerID: 'p') as Farm).foodPerTurn;
      expect(food(1), 2 * farm);
      expect(food(3), greaterThan(food(1)));
      expect(food(9), food(5), reason: 'capped');
      expect(CityArea.countrysideBonusFor(5), CityArea.countrysideBonusCap);
    });
  });

  group('neighbours and landmarks', () {
    final tech = TechTree.standard.byId('tools')!;

    test('a university next to a library and housing researches a round faster', () {
      final uni = bld(BuildingType.university, 1, 0);
      final s0 = land(buildings: [city(0, 0), uni, bld(BuildingType.library, 1, 1)]);
      final s1 = land(buildings: [city(0, 0), uni, bld(BuildingType.library, 1, 1), bld(BuildingType.housing, 2, 0)]);
      final before = ResearchRules.turnsFor(s0, 'player', tech, university: uni);
      expect(ResearchRules.turnsFor(s1, 'player', tech, university: uni), before - 1);
    });

    test('the great library saves a round everywhere, never below two', () {
      final s = land(buildings: [city(0, 0, level: 5), bld(BuildingType.greatLibrary, 1, 0)]);
      expect(ResearchRules.turnsFor(s, 'player', tech), tech.turns - 1);
      final quick = Technology(id: 'q', name: 'q', description: '', turns: 2);
      expect(ResearchRules.turnsFor(s, 'player', quick), 2);
    });

    test('a market next to housing gives one more for every ten bought', () {
      final market = bld(BuildingType.market, 1, 0);
      final s = land(buildings: [city(0, 0), market, bld(BuildingType.housing, 2, 0)]);
      final r = TradeRules.exchange(s, 'player', market.id, ResourceType.food, ResourceType.iron, 40);
      final got = r.state.getPlayerResources('player').getAmount(ResourceType.iron) -
          s.getPlayerResources('player').getAmount(ResourceType.iron);
      expect(got, 20 + 2);
    });

    test('the granary lowers the upkeep, the arena raises the health of recruits', () {
      final plain = land(buildings: [city(0, 0, level: 5)]);
      final granary = land(buildings: [city(0, 0, level: 5), bld(BuildingType.granary, 1, 0)]);
      expect(ResearchRules.upkeepFactor(granary, 'player'), lessThan(ResearchRules.upkeepFactor(plain, 'player')));
      final c = city(0, 0, level: 5);
      final s = land(buildings: [c, bld(BuildingType.arena, 1, 0)]);
      final unit = UnitFactory.createUnit(UnitType.soldierTroop, pos(0, 0), ownerID: 'player');
      final shaped = ResearchRules.shapeNewUnit(s, 'player', unit, trainedAt: c.position);
      expect(shaped.maxHealth, greaterThan(unit.maxHealth));
    });

    test('a workshop at the edge of its city near its source counts more', () {
      final c = city(0, 0);
      final edgeMill = bld(BuildingType.mill, 2, 0); // edge of the radius-2 core
      final innerMill = bld(BuildingType.mill, 1, 0);
      final farm = bld(BuildingType.farm, 4, 0);
      final edge = land(buildings: [c, edgeMill, farm]);
      final inner = land(buildings: [c, innerMill, farm]);
      expect(ResearchRules.workshopAtEdge(edge, edgeMill), isTrue);
      expect(ResearchRules.workshopAtEdge(inner, innerMill), isFalse);
      expect(ResearchRules.yieldMultiplier(edge, 'player', YieldKind.food),
          greaterThan(ResearchRules.yieldMultiplier(inner, 'player', YieldKind.food)));
    });
  });

  group('the capital', () {
    test('only the capital reaches level 8; the first city there becomes it', () {
      final houses = [for (var i = 1; i <= 4; i++) bld(BuildingType.housing, i, 0, level: 3)];
      final a = city(0, 0, level: 7);
      final s = land(buildings: [a, ...houses]);
      final r = BuildRules.upgradeBuilding(s, 'player', a.id);
      expect(r.ok, isTrue);
      expect(CityArea.capitalOf(r.state, 'player')!.id, a.id);
      final b = city(12, 0, level: 7);
      final houses2 = [for (var i = 13; i <= 16; i++) bld(BuildingType.housing, i, 0, level: 3)];
      final two = r.state.copyWith(buildings: [...r.state.buildings, b, ...houses2]);
      expect(BuildRules.upgradeBuilding(two, 'player', b.id).error, ActionError.capitalTaken);
    });

    test('moving the capital costs, drops the old one to level 7 and waits 10 rounds', () {
      final old = city(0, 0, level: 8), next = city(12, 0, level: 5);
      // A rival somewhere, so the game is not over.
      final s = land(buildings: [old, next, city(-15, -15, owner: 'ai_player')]).copyWith(turn: 20, capitals: {'player': old.id});
      expect(BuildRules.moveCapitalError(s, 'player', old.id), ActionError.isCapital);
      final r = BuildRules.moveCapital(s, 'player', next.id);
      expect(r.ok, isTrue);
      expect(CityArea.capitalOf(r.state, 'player')!.id, next.id);
      final dropped = r.state.buildings.firstWhere((b) => b.id == old.id);
      expect(dropped.level, 7);
      expect(dropped.maxHealth, greaterThan(200), reason: 'the health of level 7');
      expect(r.state.getPlayerResources('player').getAmount(ResourceType.wood),
          s.getPlayerResources('player').getAmount(ResourceType.wood) - CapitalRules.moveCost(s, 'player')[ResourceType.wood]!);
      expect(BuildRules.moveCapital(r.state, 'player', old.id).error, ActionError.capitalPause);
      expect(BuildRules.moveCapital(r.state.copyWith(turn: 30), 'player', old.id).ok, isTrue);
      final again = GameState.fromJson(r.state.toJson());
      expect(CityArea.capitalOf(again, 'player')!.id, next.id);
      expect(executeCommand(s, MoveCapital('player', next.id)).ok, isTrue);
    });

    test('a captured capital: another city may become the capital', () {
      final old = city(0, 0, level: 8, owner: 'ai_player'), mine = city(12, 0, level: 7);
      final s = land(buildings: [old, mine]).copyWith(capitals: {'player': old.id});
      expect(CityArea.capitalOf(s, 'player'), isNull);
    });
  });

  test('only three of each workshop', () {
    final a = architect(1, 0);
    final mills = [for (var i = 0; i < 3; i++) bld(BuildingType.mill, 10 + i, 0)];
    final s = land(buildings: [city(0, 0), ...mills], units: [a], done: {'milling', 'sawmilling'});
    expect(BuildRules.buildWithUnit(s, 'player', a.id, BuildingType.mill).error, ActionError.alreadyBuilt);
    expect(BuildRules.buildWithUnit(s, 'player', a.id, BuildingType.sawmill).ok, isTrue);
  });

  test('old saves load: a game with buildings anywhere keeps all of them', () {
    final s = land(buildings: [city(0, 0), bld(BuildingType.library, 9, 0), bld(BuildingType.farm, 1, 0)]);
    final again = GameState.fromJson(s.toJson());
    expect(again.buildings.length, 3);
    expect(CityArea.of(again).coreOf(again.buildings.first.id).length, 13);
  });

  test('a save with a farm on plain grass still loads and upgrades it', () {
    final farm = Building.create(BuildingType.farm, pos(5, 0), ownerID: 'player');
    var s = land(buildings: [city(0, 0), farm]);
    s = s.updatePlayerResources('player', s.getPlayerResources('player').add(ResourceType.food, 10000).add(ResourceType.wood, 10000));
    final again = GameState.fromJson(s.toJson());
    expect(again.map.getTile(pos(5, 0)).isFarmland, isFalse);
    expect(again.getBuildingAt(pos(5, 0))?.type, BuildingType.farm);
    expect(BuildRules.upgradeBuilding(again, 'player', farm.id).ok, isTrue);
  });
}
