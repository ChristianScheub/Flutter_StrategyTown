// Small worlds and helpers of the tests (`ai_covert_module_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

/// The AI minimum of the stealth core (arsenal concept 6.5, stage 2, D-14): the covert move at `advanced` and at no other level, the destroyer
/// that a level from `basic` wishes for once it has seen a stealth unit, and the research weights. 'player' is the AI, 'ai_player' its
/// neighbour (a city on an island of an empty sea, its land the diamond of radius 5 round the city).
const me = 'player', other = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String owner) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

GameState world({List<Unit> units = const [], List<Building> mine = const [], Set<String> done = const {}, bool war = false}) {
  var map = TileMap(seed: 1);
  for (var x = -20; x <= 20; x++) {
    for (var y = -12; y <= 12; y++) {
      map = map.withTile(Tile(position: pos(x, y), type: x >= -1 && x <= 1 && y >= -1 && y <= 1 ? TileType.grass : TileType.water));
    }
  }
  var s = GameState.empty().copyWith(
    map: map,
    turn: 40,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: me,
    units: units,
    buildings: [Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: other), ...mine],
    research: {me: PlayerResearch(completed: done)},
  );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  s = s.updatePlayerResources(me, res);
  return war ? s.withEveryoneAtWar() : s;
}

/// A session that writes down every command it is asked about ([Issued.issued]).
PlayerSession recording(GameState real, String playerId) {
  final issued = <GameCommand>[];
  final session = PlayerSession(real, playerId, permits: (session, command) {
    issued.add(command);
    return PlayerSession.usualPermits(session, command);
  });
  _issued[session] = issued;
  return session;
}

final _issued = Expando<List<GameCommand>>();

extension Issued on PlayerSession {
  List<GameCommand> get issued => _issued[this]!;
}
