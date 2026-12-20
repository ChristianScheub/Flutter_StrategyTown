import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

/// The build and settle rules of the border concept (D-25, P-12, R-08): nobody builds or founds on land another player holds,
/// a tower or fortress touches land of an own city, tower or fortress, and a building put up without a unit goes on own land.
Position pos(int x, int y) => Position(x: x, y: y);

const me = 'player';
const rival = 'ai_player_1';

GameState world(List<Building> buildings, {List<Unit> units = const [], Set<Position> water = const {}}) {
  var map = TileMap(seed: 1);
  final tiles = [
    for (var x = -25; x <= 25; x++)
      for (var y = -12; y <= 12; y++)
        Tile(position: pos(x, y), type: water.contains(pos(x, y)) ? TileType.water : TileType.grass),
  ];
  map = map.withTiles(tiles);
  var s = GameState.empty().copyWith(
    map: map,
    units: units,
    buildings: buildings,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    turn: 60,
    research: {me: PlayerResearch(completed: TechTree.standard.technologies.map((t) => t.id).toSet())},
  );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  return s.updatePlayerResources(me, res);
}

Building bld(BuildingType t, int x, int y, {String owner = me, int level = 1}) =>
    Building.create(t, pos(x, y), ownerID: owner).copyWith(level: level);

ActionError? zone(GameState s, BuildingType t, int x, int y) => BuildRules.zoneError(s, me, t, pos(x, y));

void main() {
  setUp(() => GameRng.seed(1));

  group('nobody builds on land another player holds', () {
    final s = world([
      bld(BuildingType.cityCenter, -15, 0, owner: rival),
      bld(BuildingType.farm, 5, 0, owner: rival),
      bld(BuildingType.defensiveTower, 15, 0, owner: rival),
    ]);

    test('the countryside of a city, the land of a farm and of a tower are closed for every kind of building', () {
      for (final t in [BuildingType.farm, BuildingType.mine, BuildingType.wall, BuildingType.barracks, BuildingType.defensiveTower]) {
        expect(zone(s, t, -12, 0), ActionError.foreignTerritory, reason: '${t.name} in the countryside of a city'); // 3 from the centre: core
      }
      expect(zone(s, BuildingType.farm, -10, 0), ActionError.foreignTerritory); // 5 from the centre
      expect(zone(s, BuildingType.wall, 6, 0), ActionError.foreignTerritory); // beside a farm
      expect(zone(s, BuildingType.farm, 16, 0), ActionError.foreignTerritory); // land of a tower
    });

    test('land nobody holds is open to outposts and walls, and the owner builds on its own land', () {
      expect(zone(s, BuildingType.farm, 0, 0), isNull);
      expect(zone(s, BuildingType.wall, 0, 5), isNull);
      final mine = world([bld(BuildingType.farm, 5, 0)]);
      expect(zone(mine, BuildingType.wall, 6, 0), isNull);
    });

    test('a building of the rival does not close land it does not claim', () {
      final withWall = world([bld(BuildingType.wall, 5, 0, owner: rival)]);
      expect(zone(withWall, BuildingType.farm, 6, 0), isNull); // a wall holds only its own tile
    });
  });

  group('a tower or fortress touches land of an own city, tower or fortress', () {
    test('not out in the open, not beside an own farm', () {
      final s = world([bld(BuildingType.cityCenter, -15, 0), bld(BuildingType.farm, 5, 0)]);
      expect(zone(s, BuildingType.defensiveTower, 0, 0), ActionError.notLinked);
      expect(zone(s, BuildingType.fortress, 0, 0), ActionError.notLinked);
      expect(zone(s, BuildingType.defensiveTower, 6, 0), ActionError.notLinked); // land of a farm does not count
    });

    test('inside or right next to the land of an own city, tower or fortress', () {
      final s = world([bld(BuildingType.cityCenter, -15, 0), bld(BuildingType.defensiveTower, 0, 0)]);
      expect(zone(s, BuildingType.defensiveTower, -10, 0), isNull); // the land of the city (5)
      expect(zone(s, BuildingType.defensiveTower, -9, 0), isNull); // right next to it
      expect(zone(s, BuildingType.defensiveTower, 3, 0), isNull); // 3 from a level 1 tower (radius 2): next to its land
      expect(zone(s, BuildingType.defensiveTower, 4, 0), ActionError.notLinked);
      expect(zone(s, BuildingType.fortress, 0, 3), isNull);
    });

    test('other buildings and outposts need no link', () {
      final s = world([bld(BuildingType.cityCenter, -15, 0)]);
      for (final t in [BuildingType.farm, BuildingType.mine, BuildingType.lumberCamp, BuildingType.wall, BuildingType.barracks, BuildingType.flakTower]) {
        expect(zone(s, t, 5, 5), isNull, reason: t.name);
      }
    });

    test('a wall or a barracks on the land of an own city does not hide that land: a tower goes right in front of it', () {
      final s = world([
        bld(BuildingType.cityCenter, -15, 0),
        bld(BuildingType.wall, -10, 0), // on the last tile of the land of the city (5 from the centre)
        bld(BuildingType.barracks, -15, -5),
      ]);
      expect(zone(s, BuildingType.defensiveTower, -9, 0), isNull); // its only neighbour on the land of the city is the wall
      expect(zone(s, BuildingType.fortress, -9, 0), isNull);
      expect(zone(s, BuildingType.defensiveTower, -15, -6), isNull); // beside the barracks
    });

    test('an own tower out in the open links its own land: the next tower goes beside it', () {
      final s = world([bld(BuildingType.cityCenter, -15, 0), bld(BuildingType.defensiveTower, -8, 0)]);
      expect(zone(s, BuildingType.defensiveTower, -5, 0), isNull);
    });

    test('land of another player comes first: the error is foreignTerritory, not notLinked', () {
      final s = world([bld(BuildingType.cityCenter, 15, 0, owner: rival)]);
      expect(zone(s, BuildingType.defensiveTower, 12, 0), ActionError.foreignTerritory);
    });
  });

  group('a building without a unit (BuildAt) goes on own land only', () {
    final s = world([bld(BuildingType.cityCenter, -15, 0), bld(BuildingType.cityCenter, 15, 0, owner: rival)]);

    test('own land: the countryside of an own city', () {
      expect(BuildRules.buildAt(s, me, BuildingType.farm, pos(-10, 0)).ok, isTrue);
    });

    test('free land and land of another player are refused', () {
      expect(BuildRules.buildAt(s, me, BuildingType.farm, pos(0, 0)).error, ActionError.notOwnTerritory);
      expect(BuildRules.buildAt(s, me, BuildingType.farm, pos(11, 0)).error, ActionError.foreignTerritory);
    });

    test('the pickers ask the same question (buildAtError)', () {
      for (final p in [pos(-10, 0), pos(0, 0), pos(11, 0)]) {
        expect(BuildRules.buildAtError(s, me, BuildingType.farm, p), BuildRules.buildAt(s, me, BuildingType.farm, p).error, reason: '$p');
      }
    });

    test('a harbour at the coast of an own city is built by order', () {
      final sea = {for (var x = -12; x <= -9; x++) for (var y = -2; y <= 2; y++) pos(x, y)};
      final coast = world([bld(BuildingType.cityCenter, -15, 0)], water: sea);
      expect(BuildRules.buildAt(coast, me, BuildingType.harbour, pos(-13, 0)).error, isNull);
    });
  });

  group('founding a city', () {
    final settler = UnitFactory.createUnit(UnitType.settler, pos(10, 0), ownerID: me);

    test('not on land another player holds (a border is a border)', () {
      final s = world([bld(BuildingType.cityCenter, 15, 0, owner: rival)], units: [settler]);
      expect(BuildRules.foundCity(s, me, settler.id).error, ActionError.foreignTerritory);
    });

    test('the start of a game founds its cities by authored data: setup ignores the land of cities founded before', () {
      final s = world([bld(BuildingType.cityCenter, 15, 0, owner: rival)], units: [settler]);
      expect(BuildRules.foundCity(s, me, settler.id, setup: true).ok, isTrue);
    });

    test('on free land and on own land', () {
      final s = world([bld(BuildingType.cityCenter, -15, 0)], units: [UnitFactory.createUnit(UnitType.settler, pos(10, 0), ownerID: me)]);
      expect(BuildRules.foundCity(s, me, s.units.single.id).ok, isTrue);
    });
  });

  test('a dam is not built in water that another player claims', () {
    final water = {for (var x = 8; x <= 14; x++) pos(x, 0)};
    final architect = UnitFactory.createUnit(UnitType.architect, pos(7, 0), ownerID: me);
    final s = world([bld(BuildingType.cityCenter, 17, 0, owner: rival)], units: [architect], water: water);
    // (12,0) is 5 from the rival's city: its land. (8,0) is 9 from it: free.
    expect(EngineeringRules.buildOnWater(s, me, architect.id, BuildingType.dam, pos(8, 0)).ok, isTrue);
    final near = world([bld(BuildingType.cityCenter, 17, 0, owner: rival)],
        units: [UnitFactory.createUnit(UnitType.architect, pos(11, 0), ownerID: me)], water: water);
    expect(EngineeringRules.buildOnWater(near, me, near.units.single.id, BuildingType.dam, pos(12, 0)).error, ActionError.foreignTerritory);
  });
}
