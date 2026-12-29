import 'package:game_core/game_core.dart';
import 'package:test/test.dart';
import 'package:game_ai/internals.dart';

/// A field with a wall of mountains and one gap, closed by a wall of the player.
const _rows = [
  '~~~~~~~~~~~~~~~~',
  '~......^.......~',
  '~......^.......~',
  '~..............~',
  '~......^...f...~',
  '~......^.......~',
  '~~~~~~~~~~~~~~~~',
];

class _Never implements Condition {
  const _Never();
  @override
  bool holds(ObjectiveView view) => false;
}

const _objectives =
    Objectives(stages: [Stage('hold', [Goal('never', _Never())])], briefs: {'raiders': _brief}, roundLimit: 40);

/// The raiders storm from the first round on.
const _brief = SideBrief(quietRounds: 0, otherwise: Assault());

final _scenario = Scenario(
  id: 'test.placed',
  title: 'Placed',
  objectives: _objectives,
  wars: const [War(['home', 'raiders'])],
  start: const PlacedStart(mapId: 'test_sketch', rows: _rows, ruins: [(2, 5)], sides: [
    Side(Seat.human('Home', id: 'home'), [
      Piece.building(BuildingType.cityCenter, 2, 3, level: 2),
      Piece.building(BuildingType.wall, 7, 3),
      Piece.unit(UnitType.soldierTroop, 3, 3, tag: 'own'),
    ], stock: {ResourceType.food: 77}),
    Side(Seat.ai('Raiders', id: 'raiders'), [
      Piece.unit(UnitType.soldierTroop, 12, 3, tag: 'wave'),
      Piece.unit(UnitType.soldierTroop, 12, 2, tag: 'wave'),
    ], role: SeatRole.directed, brief: _brief),
  ]),
);

void main() {
  setUpAll(() {
    Maps.register('test_sketch', SketchWorld(_rows));
    ObjectiveLibrary.register('test.placed', _objectives);
  });
  setUp(() => GameRng.seed(3));

  GameState start() => ScenarioStart.build(_scenario.resolve(const GameSetup()), worldSeed: 99).state;

  test('everything stands where the sketch puts it', () {
    final state = start();
    expect(state.map.getTileAt(7, 1).type, TileType.mountain);
    expect(state.map.getTileAt(11, 4).resourceType, ResourceType.wood);
    expect(state.map.getTileAt(0, 0).type, TileType.water);
    expect(state.map.getTileAt(40, 40).type, TileType.water);
    expect(state.map.getTileAt(2, 2).resourceType, isNull);
    expect(state.map.seed, 1);
    expect(state.buildings.length, 2);
    expect(state.getPlayerResources(ScenarioStart.humanId).getAmount(ResourceType.food), 77);
    expect(state.scenario!.seats, {'ai_player_1': SeatRole.directed});
    expect(state.scenario!.objectives!.tags['wave'], hasLength(2));
    expect(state.events.sites.single.player, ScenarioStart.humanId);
    expect(state.researchVictory, isFalse);
  });

  test('a side that storms marches, breaks the wall and the mission moves on; the game survives saving', () {
    var state = start();
    final orchestrator = CentralPlayers();
    final wallHealth = state.buildings.firstWhere((b) => b.type == BuildingType.wall).currentHealth;
    for (var round = 0; round < 6 && !state.isGameOver; round++) {
      state = TurnService.finishRound(orchestrator.runAiPlayers(state));
    }
    final wall = state.buildings.where((b) => b.type == BuildingType.wall).toList();
    expect(wall.isEmpty || wall.single.currentHealth < wallHealth, isTrue);
    final loaded = GameState.fromJson(state.toJson());
    expect(loaded.scenario, state.scenario);
    expect(loaded.map.getTileAt(7, 1).type, TileType.mountain);
    expect(TurnService.finishRound(orchestrator.runAiPlayers(loaded)).turn, state.turn + 1);
  });
}
