// Small worlds and helpers of the tests (`ai_counter_picker_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'ai_player';

/// Land for x <= 0, sea for x >= 1; every player keeps a city far away, so the game is not over.
GameState world({
  List<Unit> units = const [],
  List<Building> buildings = const [],
  Set<String> done = const {},
  int resources = 3000,
}) {
  final tiles = [
    for (var x = -20; x <= 14; x++)
      for (var y = -10; y <= 10; y++) Tile(position: pos(x, y), type: x >= 1 ? TileType.water : TileType.grass),
  ];
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap.generated(seed: 1).withTiles(tiles),
        units: units,
        buildings: [
          ...buildings,
          // The economy gate of the plan: a farm, a lumber camp and a mine.
          Building.create(BuildingType.farm, pos(-14, 6), ownerID: me),
          Building.create(BuildingType.lumberCamp, pos(-14, 8), ownerID: me),
          Building.create(BuildingType.mine, pos(-14, 4), ownerID: me),
          for (final (i, id) in PlayerManager.withDefaultPlayersAndAI().playerIds.indexed)
            Building.create(BuildingType.cityCenter, pos(-20, 10 - i * 3), ownerID: id),
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 30,
        research: {me: PlayerResearch(completed: done)},
      );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, resources);
  }
  return s.updatePlayerResources(me, res);
}

Unit unit(UnitType t, int x, int y, [String owner = me]) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building building(BuildingType t, int x, int y, [String owner = me]) => Building.create(t, pos(x, y), ownerID: owner);

List<Unit> soldiers(int n) => [for (var i = 0; i < n; i++) unit(UnitType.soldierTroop, -12 - i % 3, -4 + i ~/ 3)];

/// A session that writes down what it trains, and where ([Trained.trained]).
PlayerSession recording(GameState real, String playerId) {
  final trained = <String>[];
  final session = PlayerSession(real, playerId, send: (session, command) {
    final result = PlayerSession.usualSend(session, command);
    if (command is TrainUnit && result.ok) {
      final at = session.real.buildings.firstWhere((b) => b.id == command.buildingId).type.name;
      trained.add('${command.unitType.name}@$at');
    }
    return result;
  });
  _trained[session] = trained;
  return session;
}

final _trained = Expando<List<String>>();

extension Trained on PlayerSession {
  List<String> get trained => _trained[this]!;
}
