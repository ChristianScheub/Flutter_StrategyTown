import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

GameState land(List<Building> buildings, {Set<Position> water = const {}, int gap = 0}) {
  var map = TileMap(seed: 1);
  for (var x = -12; x <= 12; x++) {
    for (var y = -12; y <= 12; y++) {
      final p = pos(x, y);
      map = map.withTile(Tile(position: p, type: water.contains(p) ? TileType.water : TileType.grass));
    }
  }
  return GameState.empty().copyWith(map: map, buildings: buildings, cityGap: gap);
}

Building city(int x, int y, String owner) => Building.create(BuildingType.cityCenter, pos(x, y), ownerID: owner);

void main() {
  setUp(() => GameRng.seed(1));

  group('where a city may be founded', () {
    test('on a free grass tile', () {
      expect(BuildRules.citySiteError(land([]), 'p1', pos(0, 0)), isNull);
    });

    test('not on water', () {
      expect(BuildRules.citySiteError(land([], water: {pos(2, 2)}), 'p1', pos(2, 2)), ActionError.cannotBuildHere);
    });

    test('not on a city tile: too close to an own city, in the area of a foreign city', () {
      final state = land([city(0, 0, 'p1'), city(8, 0, 'p2')]);
      expect(BuildRules.citySiteError(state, 'p1', pos(1, 1)), ActionError.tooCloseToCity);
      expect(BuildRules.citySiteError(state, 'p1', pos(9, 0)), ActionError.foreignCityArea);
      expect(BuildRules.citySiteError(state, 'p1', pos(4, 0)), isNull);
    });

    test('not on land another player holds', () {
      final state = land([city(0, 0, 'p1'), Building.create(BuildingType.farm, pos(8, 0), ownerID: 'p1')]);
      expect(BuildRules.citySiteError(state, 'p2', pos(5, 0)), ActionError.foreignTerritory); // the countryside of the city
      expect(BuildRules.citySiteError(state, 'p2', pos(9, 0)), ActionError.foreignTerritory); // land of a farm
      expect(BuildRules.citySiteError(state, 'p1', pos(9, 0)), isNull); // the owner may
      expect(BuildRules.citySiteError(state, 'p2', pos(10, 0)), isNull);
      // The start of a game founds its cities by authored data: the land of a city founded a moment before does not close a site.
      expect(BuildRules.citySiteError(state, 'p2', pos(5, 0), foreignLandCloses: false), isNull);
    });

    test('not closer to a city than the gap of the game', () {
      final state = land([city(0, 0, 'p1')], gap: 9);
      expect(BuildRules.citySiteError(state, 'p2', pos(6, 0)), ActionError.cityGap); // outside the land of the city, inside the gap
      expect(BuildRules.citySiteError(state, 'p2', pos(9, 0)), isNull);
    });
  });

  test('founding a city asks the same site check: foundCity refuses with the same error', () {
    final settler = UnitFactory.createUnit(UnitType.settler, pos(1, 1), ownerID: 'p1');
    final state = land([city(0, 0, 'p1')]).copyWith(units: [settler]);
    final result = BuildRules.foundCity(state, 'p1', settler.id);
    expect(result.ok, isFalse);
    expect(result.error, BuildRules.citySiteError(state, 'p1', pos(1, 1)));
  });
}
