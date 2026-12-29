// Small worlds and helpers of the tests (`naval_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// A small world: land for x <= 0, water for x >= 1 (a coast at x = 0 / 1).
GameState coast({List<Unit> units = const [], List<Building> buildings = const [], Set<String> done = const {}}) {
  var map = TileMap(seed: 1);
  for (var x = -14; x <= 8; x++) {
    for (var y = -6; y <= 6; y++) {
      map = map.withTile(Tile(
        position: pos(x, y),
        type: x >= 1 ? TileType.water : TileType.grass,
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
    res = res.add(t, 2000);
  }
  return s.updatePlayerResources('player', res);
}

Unit unit(UnitType t, int x, int y, [String owner = 'player']) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner);
