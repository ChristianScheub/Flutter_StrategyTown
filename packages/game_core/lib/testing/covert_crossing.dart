// Small worlds and helpers of the tests (`covert_crossing_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

/// The covert crossing of closed land (arsenal concept 6.2.3, stage 2, PR 2.3): the flag of `MoveUnit`, the covert variant of the closed land, the
/// covert bits of the path finder's caches, the round-end settlement of intruders (`CovertRules.settle`), the check of a path that crossed closed land
/// (`CovertRules.checkPath`) and the incident `IncidentKind.covertIntrusion`. 'player' is the crosser, 'ai_player' the land owner: a city on a small
/// island of an otherwise empty sea, its land the diamond of radius 5 round (0, 0), the building tiles (0, 0) and (1, 0).
const me = 'player', owner = 'ai_player';

Position pos(int x, int y) => Position(x: x, y: y);

Unit unit(UnitType t, int x, int y, String who, {int actions = 24}) {
  final u = UnitFactory.createUnit(t, pos(x, y), ownerID: who);
  return u.copyWith(actionsLeft: actions);
}

GameState world({
  List<Unit> units = const [],
  List<Building> extra = const [],
  bool war = false,
  int turn = 5,
  Map<String, Set<String>> done = const {},
}) {
  var map = TileMap(seed: 1);
  for (var x = -20; x <= 20; x++) {
    for (var y = -12; y <= 12; y++) {
      final land = x >= -1 && x <= 1 && y >= -1 && y <= 1;
      map = map.withTile(Tile(position: pos(x, y), type: land ? TileType.grass : TileType.water));
    }
  }
  final s = GameState.empty().copyWith(
    map: map,
    turn: turn,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    units: units,
    buildings: [
      Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: owner),
      Building.create(BuildingType.harbour, pos(1, 0), ownerID: owner),
      ...extra,
    ],
    research: {for (final e in done.entries) e.key: PlayerResearch(completed: e.value)},
  );
  return war ? s.withEveryoneAtWar() : s;
}
