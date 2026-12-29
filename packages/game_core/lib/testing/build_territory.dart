// Small worlds and helpers of the tests (`build_territory_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

/// The build and settle rules of the border concept (D-25, P-12, R-08): nobody builds or founds on land another player holds,
/// a tower or fortress touches land of an own city, tower or fortress, and a building put up without a unit goes on own land.
Position pos(int x, int y) => Position(x: x, y: y);

const me = 'player';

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
