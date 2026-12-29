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
  waiting: [Waiting('relief', UnitType.farmer, 3, 3), Waiting('other', UnitType.farmer, 4, 4)],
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
    expect((_mission.arrivals(progress).single.spawns.single as Spawn).tag, 'relief');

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

  test('a notice given after another side has moved is first seen next turn, and lasts as long', () {
    final state = start();
    int due(String actor) =>
        ObjectiveRules.afterCommand(state, state, actor: actor).scenario!.objectives!.due['relief']!;
    expect(due(_side), state.turn + 2);
    expect(due('AI'), state.turn + 3);
    expect(round(state).scenario!.objectives!.due['relief'], state.turn + 3);
  });

  test('what waits is shown until its own trigger has acted, and is no unit of the game', () {
    final state = start();
    final progress = state.scenario!.objectives!;
    expect(_mission.stillWaiting(progress), hasLength(2));
    expect(state.units, isEmpty);
    expect(_mission.stillWaiting(progress.copyWith(fired: {'relief'})).single.trigger, 'other');
  });

  test('nothing is announced once the mission is over', () {
    final progress = round(start()).scenario!.objectives!;
    expect(_mission.arrivals(progress.copyWith(verdict: const Verdict(won: false, round: 2))), isEmpty);
  });

  test('aircraft without a base to fly to do not arrive, and only their own side is told', () {
    const planes = Spawn('them', [(UnitType.fighter, 0, 0), (UnitType.fighter, 1, 0)], tag: 'planes');
    final state = start();
    final next = planes.apply(ObjectiveView(state, state.scenario!.objectives!, state.turn));
    expect(next.units, isEmpty);
    final record = next.events.airNoBase.single;
    expect((record.owner, record.unitType, record.count), (_side, UnitType.fighter, 2));
    expect(Perception.of(next, _side).events.airNoBase, [record]);
    expect(Perception.of(next, 'ai_player').events.airNoBase, isEmpty);
    expect(GameEvents.fromJson(next.events.toJson()).airNoBase, [record]);
  });
}
