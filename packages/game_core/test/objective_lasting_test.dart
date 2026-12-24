import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  const holding = RoundReached(1), blocked = RoundReached(1);

  ObjectiveView view(Map<String, int> streaks) =>
      ObjectiveView(GameState.empty(), ObjectiveState(side: 'me', stage: 's', streaks: streaks), 1);

  test('a lasting goal holds once its rounds are counted', () {
    const goal = Lasting('grain', 3, holding, paused: blocked);
    expect(goal.holds(view(const {'grain': 2})), isFalse);
    expect(goal.holds(view(const {'grain': 3})), isTrue);
    expect(goal.count(view(const {})), 0);
  });

  test('the counter survives a save', () {
    const state = ObjectiveState(side: 'me', stage: 's', streaks: {'grain': 4});
    expect(ObjectiveState.fromJson(state.toJson()), state);
  });
}
