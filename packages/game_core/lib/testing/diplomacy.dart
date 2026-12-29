// Small worlds and helpers of the tests (`ai_diplomacy_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

Position pos(int x, int y) => Position(x: x, y: y);

/// Players a (the AI), b, c, d, each with a city and some soldiers.
GameState world({Map<String, int> soldiers = const {}, int turn = 30}) {
  final ids = ['a', 'b', 'c', 'd'];
  return GameState.empty().copyWith(
    playerManager: PlayerManager(players: {
      for (final id in ids) id: Player.ai(id: id, name: id, resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: 'a',
    turn: turn,
    buildings: [
      for (var i = 0; i < ids.length; i++)
        Building.create(BuildingType.cityCenter, pos(i * 100, 100), ownerID: ids[i]),
    ],
    units: [
      for (var i = 0; i < ids.length; i++)
        for (var n = 0; n < (soldiers[ids[i]] ?? 5); n++)
          UnitFactory.createUnit(UnitType.soldierTroop, pos(i * 100 + n, 90), ownerID: ids[i]),
    ],
  );
}
