// The engineers lay an airfield when a trigger acts: no build duty for the player.
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

class _Always implements Condition {
  const _Always();
  @override
  bool holds(ObjectiveView view) => true;
}

class _Never implements Condition {
  const _Never();
  @override
  bool holds(ObjectiveView view) => false;
}

const _side = 'player';

const _mission = Objectives(
  stages: [
    Stage('one', [Goal('never', _Never())], triggers: [
      Trigger('strip', _Always(), [Lay(5, 5, level: 3)]),
    ]),
  ],
);

void main() {
  setUp(() => GameRng.seed(1));
  ObjectiveLibrary.register('test.lay', _mission);

  test('a finished airfield of that level, beside the tile when that is taken, and only once', () {
    var state = GameState.empty().copyWith(
        map: TileMap.generated(seed: 3),
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: _side,
        buildings: [Building.create(BuildingType.cityCenter, const Position(x: 5, y: 5), ownerID: _side)],
        scenario: const ScenarioState(id: 'test.lay', factionOf: {}, objectives: ObjectiveState(side: _side, stage: 'one')));
    for (var i = 0; i < 2; i++) {
      state = ObjectiveRules.endOfRound(state, state.copyWith(turn: state.turn + 1));
    }
    final field = state.buildings.singleWhere((b) => b.type == BuildingType.airfield);
    expect(field.ownerID, _side);
    expect(field.effectiveLevel, 3);
    expect(field.position, isNot(const Position(x: 5, y: 5)));
    expect(field.position.manhattanDistance(const Position(x: 5, y: 5)), lessThanOrEqualTo(6));
    expect(AirBases.positionsOf(state, _side), [field.position]);
  });
}
