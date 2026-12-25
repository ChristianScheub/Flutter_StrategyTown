// Reinforcements give notice before they come, and what is to be fetched waits where it will be handed over.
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
    Stage('one', [Goal('go', _Always())], triggers: [
      Trigger('relief', _Always(), [Spawn('them', [(UnitType.rider, 0, 0)], tag: 'relief')], warning: 2),
    ]),
    Stage('two', [Goal('never', _Never())]),
  ],
  waiting: [Waiting('cart', UnitType.farmer, 3, 3)],
);

void main() {
  setUp(() => GameRng.seed(1));
  ObjectiveLibrary.register('test.arrivals', _mission);

  GameState start() => GameState.empty().copyWith(
        map: TileMap.generated(seed: 3),
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: _side,
        buildings: [Building.create(BuildingType.cityCenter, const Position(x: 5, y: 5), ownerID: _side)],
        scenario: const ScenarioState(
            id: 'test.arrivals', factionOf: {_side: 'them'}, objectives: ObjectiveState(side: _side, stage: 'one')),
      );

  GameState round(GameState state) => ObjectiveRules.endOfRound(state, state.copyWith(turn: state.turn + 1));

  test('notice first, the units two rounds later, also after the stage it belongs to', () {
    var state = round(start());
    var progress = state.scenario!.objectives!;
    expect(progress.stage, 'two');
    expect(progress.fired, isEmpty);
    expect(state.units, isEmpty);
    expect(_mission.arrivals(progress).single.round, progress.due['relief']);
    expect(_mission.arrivals(progress).single.spawns.single.tag, 'relief');

    // A saved game still knows what is coming.
    expect(ObjectiveState.fromJson(progress.toJson()), progress);

    final due = progress.due['relief']!;
    while (state.turn < due - 1) {
      state = round(state);
      expect(state.units, isEmpty, reason: 'round ${state.turn}');
    }
    state = round(state);
    progress = state.scenario!.objectives!;
    expect(state.units.single.type, UnitType.rider);
    expect(progress.fired, {'relief'});
    expect(progress.due, isEmpty);
    expect(_mission.arrivals(progress), isEmpty);
    expect(round(state).units, hasLength(1));
  });

  test('what waits is shown until its group is there, and is no unit of the game', () {
    final state = start();
    final progress = state.scenario!.objectives!;
    expect(_mission.stillWaiting(progress).single.tag, 'cart');
    expect(state.units, isEmpty);
    expect(_mission.stillWaiting(progress.copyWith(tags: {'cart': ['u1']})), isEmpty);
  });
}
