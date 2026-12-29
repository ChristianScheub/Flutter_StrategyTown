// Small worlds and helpers of the tests (`air_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Land for x <= 0, sea for x >= 1.
GameState world(
    {List<Unit> units = const [],
    List<Building> buildings = const [],
    Set<String> done = const {}}) {
  var map = TileMap(seed: 1);
  for (var x = -16; x <= 10; x++) {
    for (var y = -8; y <= 8; y++) {
      map = map.withTile(Tile(
          position: pos(x, y), type: x >= 1 ? TileType.water : TileType.grass));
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
    res = res.add(t, 3000);
  }
  return s.updatePlayerResources('player', res);
}
