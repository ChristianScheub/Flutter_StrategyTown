// Small worlds and helpers of the tests (`combat_defend_only_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

/// "AI defends" of the Combat AI. 'player' is the human with a city at (0, 0); 'ai_player' is at war with them, its city far
/// to the east. The player's land is the diamond round the city, so anything beyond x = 7 is abroad.
const me = 'player', other = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String owner, String id) =>
    UnitFactory.createUnit(t, pos(x, y), ownerID: owner).copyWith(id: id);

Building built(BuildingType t, int x, int y, String owner) => Building.create(t, pos(x, y), ownerID: owner);

GameState world({List<Unit> units = const [], List<Building> buildings = const [], Set<(int, int)> sea = const {}, bool war = true}) {
  var map = TileMap(seed: 1);
  for (var x = -12; x <= 30; x++) {
    for (var y = -10; y <= 10; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: sea.contains((x, y)) ? TileType.water : TileType.grass));
    }
  }
  var s = GameState.empty().copyWith(
    map: map,
    turn: 60,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    units: units,
    buildings: [built(BuildingType.cityCenter, 0, 0, me), built(BuildingType.cityCenter, 24, 0, other), ...buildings],
  );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  s = s.updatePlayerResources(me, res);
  return war ? s.withEveryoneAtWar() : s;
}
