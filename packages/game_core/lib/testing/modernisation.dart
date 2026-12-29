// Small worlds and helpers of the tests (`modernisation_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

const me = 'player';

const other = 'ai_player';

Position at(int x, [int y = 0]) => Position(x: x, y: y);

Unit unit(UnitType type, {int x = 0, String owner = me}) =>
    UnitFactory.createUnit(type, at(x), ownerID: owner);

GameState field({
  List<Unit> units = const [],
  List<Building> buildings = const [],
  Map<String, PlayerResearch> research = const {},
}) {
  final state = GameState.empty().withEveryoneAtWar();
  var map = state.map;
  for (var x = -20; x <= 20; x++) {
    for (var y = -20; y <= 20; y++) {
      map = map.withTile(Tile(position: at(x, y), type: TileType.grass));
    }
  }
  return state.copyWith(
    map: map,
    units: units,
    buildings: buildings,
    research: research,
    currentPlayerId: me,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
  );
}
