// Helpers of the tests (`hunt_test.dart`) that use the computer players, for tests of more than one package.
import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';
import 'package:game_core/testing/hunt.dart' show me, pos, rival;

/// My land everywhere round; the rival's land (x 4..[rivalX], y -2..2) is ringed by
/// water: two tiles wide to the west (x 2..3), wider everywhere else. The rival's city stands at ([rivalX], 0).
GameState world({List<Unit> units = const [], bool island = true, int rivalX = 8}) {
  var map = TileMap(seed: 1);
  final tiles = <Tile>[];
  for (var x = -20; x <= 20; x++) {
    for (var y = -12; y <= 12; y++) {
      final theirs = x >= 4 && x <= rivalX && y >= -2 && y <= 2;
      final water = island && x >= 2 && x <= 14 && y >= -7 && y <= 7 && !theirs;
      tiles.add(Tile(position: pos(x, y), type: water ? TileType.water : TileType.grass));
    }
  }
  map = map.withTiles(tiles);
  // An army that holds home (the hunt waits for one).
  final army = [
    for (var i = 0; i < HuntModule.minArmy; i++)
      UnitFactory.createUnit(UnitType.soldierTroop, pos(-15 + i % 5, -8 + i ~/ 5), ownerID: me),
  ];
  var s = GameState.empty().withEveryoneAtWar().copyWith(
        map: map,
        units: [...units, ...army],
        buildings: [
          Building.create(BuildingType.cityCenter, pos(-5, 0), ownerID: me),
          Building.create(BuildingType.cityCenter, pos(rivalX, 0), ownerID: rival),
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 150,
        research: {me: PlayerResearch(completed: TechTree.standard.technologies.where((t) => t.id != ResearchRules.victoryTech).map((t) => t.id).toSet())},
      );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 3000);
  }
  return s.updatePlayerResources(me, res);
}

AiPlan planOf(GameState s) => AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.mediumEnhanced.profile);

/// One run of the hunt; the state after it. Whom it drafts goes into [drafted].
GameState hunt(GameState s, AiMemory mem, {Set<String>? drafted}) {
  final session = PlayerSession(s, me);
  final turn = TurnContext.forPlan(session, mem, planOf(s));
  HuntModule(turn).run();
  drafted?.addAll(turn.drafted);
  return session.state;
}
