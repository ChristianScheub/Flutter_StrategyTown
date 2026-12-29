// Small worlds and helpers of the tests (`era_rules_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Two players, a human 'player' and the computer player 'ai_player', each with a library.
GameState world({Set<String> mine = const {}, Set<String> theirs = const {}, List<Unit> units = const [], List<Building> extra = const []}) {
  var map = TileMap(seed: 1);
  for (var x = -8; x <= 8; x++) {
    for (var y = -8; y <= 8; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: TileType.grass));
    }
  }
  return GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: units,
        buildings: [
          Building.create(BuildingType.cityCenter, pos(7, 6), ownerID: 'player'),
          Building.create(BuildingType.cityCenter, pos(-7, -6), ownerID: 'ai_player'),
          Building.create(BuildingType.library, pos(7, 7), ownerID: 'player'),
          Building.create(BuildingType.library, pos(-7, -7), ownerID: 'ai_player'),
          ...extra,
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
        research: {'player': PlayerResearch(completed: mine), 'ai_player': PlayerResearch(completed: theirs)},
      );
}
