// Small worlds and helpers of the tests (`ai_event_response_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, {String owner = 'c'}) => UnitFactory.createUnit(t, pos(x, y), ownerID: owner);

Building build(BuildingType t, int x, int y, {String owner = 'c'}) => Building.create(t, pos(x, y), ownerID: owner);

/// The computer player 'c' with a city by the river of seed 5 at (-12, 9); a
/// human 'h' far away. Events on, round 70 (the full events).
GameState world({
  int turn = 70,
  EventFrequency frequency = EventFrequency.normal,
  List<Building> extra = const [],
  List<Unit> units = const [],
}) {
  return GameState.empty().copyWith(
    map: TileMap(seed: 5),
    playerManager: PlayerManager(players: {
      'c': Player.ai(id: 'c', name: 'C', resources: ResourcesCollection.initial()),
      'h': Player.human(id: 'h', name: 'H', resources: ResourcesCollection.initial()),
    }),
    currentPlayerId: 'c',
    turn: turn,
    eventFrequency: frequency,
    buildings: [
      build(BuildingType.cityCenter, -12, 9),
      build(BuildingType.cityCenter, 400, 0, owner: 'h'),
      ...extra,
    ],
    units: units,
  );
}

Unit hurt(Unit u, int health) => u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: health));
