import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  const field = Area(2, 2, 4, 4);

  setUpAll(() => ObjectiveLibrary.register(
        'lasting_test',
        const Objectives(stages: [
          Stage('hold', [
            Goal('grain', Lasting('grain', 3, Units(area: field), paused: AllOf([Units(area: field), Units(side: 'foe', area: field)]))),
          ]),
        ]),
      ));

  test('the rounds in a row are counted, an enemy pauses, an empty field starts again, and the goal wins', () {
    final players = PlayerManager.withDefaultPlayer().addPlayer(Player.ai(id: 'foe', name: 'Foe'));
    final me = players.playerIds.first;
    Unit unit(String owner, int x) => UnitFactory.createUnit(UnitType.soldierTroop, Position(x: x, y: 3), ownerID: owner);
    final mine = unit(me, 3), away = unit(me, 9), foe = unit('foe', 4), far = unit('foe', 9);
    var state = GameState.empty().copyWith(
      turn: 2,
      playerManager: players,
      scenario: ScenarioState(id: 'lasting_test', factionOf: {me: 'you', 'foe': 'foe'}, objectives: ObjectiveState(side: me, stage: 'hold')),
    );
    int count(List<Unit> units) {
      final before = state.copyWith(units: units);
      state = ObjectiveRules.endOfRound(before, before.copyWith(turn: before.turn + 1));
      return state.scenario!.objectives!.streaks['grain']!;
    }

    expect(count([mine, far]), 1);
    expect(count([mine, far]), 2);
    expect(count([mine, foe]), 2, reason: 'an enemy on the held field pauses');
    expect(count([away, foe]), 0, reason: 'an empty field starts again, enemy or not');
    expect(count([mine, far]), 1);
    expect(count([mine, far]), 2);
    expect(state.scenario!.objectives!.verdict, isNull);
    expect(count([mine, far]), 3);
    expect(state.scenario!.objectives!.verdict!.won, isTrue);
    expect(ObjectiveState.fromJson(state.scenario!.objectives!.toJson()), state.scenario!.objectives);
  });
}
