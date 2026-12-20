import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/hunt_module.dart';
import 'package:test/test.dart';

Position pos(int x, int y) => Position(x: x, y: y);

const me = 'ai_player';
const rival = 'player';

/// My land everywhere round; the rival's land (x 4..8, y -2..2) is ringed by
/// water: two tiles wide to the west (x 2..3), wider everywhere else.
GameState world({List<Unit> units = const [], bool island = true}) {
  var map = TileMap(seed: 1);
  final tiles = <Tile>[];
  for (var x = -20; x <= 20; x++) {
    for (var y = -12; y <= 12; y++) {
      final theirs = x >= 4 && x <= 8 && y >= -2 && y <= 2;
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
          Building.create(BuildingType.cityCenter, pos(8, 0), ownerID: rival),
        ],
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: me,
        turn: 150,
        research: {me: PlayerResearch(completed: TechTree.standard.technologies.map((t) => t.id).toSet())},
      );
  var res = s.getPlayerResources(me);
  for (final t in ResourceType.values) {
    res = res.add(t, 3000);
  }
  return s.updatePlayerResources(me, res);
}

AiPlan planOf(GameState s) => AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.mediumEnhanced.profile);

/// One run of the hunt; the state after it.
GameState hunt(GameState s, AiMemory mem) {
  final session = AgentSession(s, me);
  HuntModule(session, planOf(s), mem).run();
  return session.state;
}

void main() {
  setUp(() => GameRng.seed(1));
  tearDown(AiExperiment.off.clear);

  test('a rival behind narrow water: an architect builds a bridge of dams up to its border, not into its land', () {
    final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: me);
    var s = world(units: [architect]);
    final mem = AiMemory();
    s = hunt(s, mem);
    final dams = s.buildings.where((b) => b.type == BuildingType.dam && b.ownerID == me).toList();
    expect(dams.map((d) => d.position), [pos(2, 0)]);
    // The next tile of the water, (3,0), is land of the rival's city (its land reaches 5 tiles): nobody builds there.
    s = s.copyWith(units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
    s = hunt(s, mem);
    expect(
      s.buildings.where((b) => b.type == BuildingType.dam && b.ownerID == me).map((d) => d.position).toSet(),
      {pos(2, 0)},
    );
    expect(Territory.of(s).ownerAt(pos(3, 0)), rival);
  });

  test('switched off, the hunt does nothing', () {
    AiExperiment.off.add(HuntModule.name);
    final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: me);
    final s = world(units: [architect]);
    expect(identical(hunt(s, AiMemory()), s), isTrue);
  });

  test('a rival city that can be walked to is left to the army', () {
    final architect = UnitFactory.createUnit(UnitType.architect, pos(1, 0), ownerID: me);
    final s = world(units: [architect], island: false);
    expect(identical(hunt(s, AiMemory()), s), isTrue);
  });
}
