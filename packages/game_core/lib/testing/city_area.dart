// Small worlds and helpers of the tests (`city_area_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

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
