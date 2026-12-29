// Small worlds and helpers of the tests (`fortify_test.dart`) that more than one test file uses.
import 'package:game_core/game_core.dart';

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'ai_player';

const rival = 'player';

Tile grass(int x, int y) => Tile(position: pos(x, y), type: TileType.grass);

GameState world({
  Tile Function(int, int)? tileAt,
  int architects = 4,
  List<Building> more = const [],
  int turn = 60,
}) {
  final at = tileAt ?? grass;
  final buildings = [
    Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: me),
    Building.create(BuildingType.cityCenter, pos(50, 0), ownerID: rival),
    // The economy gate: a farm, a lumber camp and a mine.
    Building.create(BuildingType.farm, pos(-8, 8), ownerID: me),
    Building.create(BuildingType.lumberCamp, pos(-8, 10), ownerID: me),
    Building.create(BuildingType.mine, pos(-8, 12), ownerID: me),
    ...more,
  ];
  final built = {for (final b in buildings) b.position};
  final tiles = [
    for (var x = -40; x <= 70; x++)
      for (var y = -40; y <= 40; y++) built.contains(pos(x, y)) ? at(x, y).copyWith(hasBuilding: true) : at(x, y),
  ];
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: TileMap(seed: 1).withTiles(tiles),
        units: [
          for (var i = 0; i < architects; i++) UnitFactory.createUnit(UnitType.architect, pos(i, 1), ownerID: me),
        ],
        buildings: buildings,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: turn,
        research: {me: PlayerResearch(completed: TechTree.standard.technologies.where((t) => t.id != ResearchRules.victoryTech).map((t) => t.id).toSet())},
      );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 5000);
  }
  return s.updatePlayerResources(me, res);
}
