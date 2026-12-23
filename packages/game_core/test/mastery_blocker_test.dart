import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('the blocker of a mastery line is that of its status', () {
    final state = GameState.empty();
    for (final line in MasteryRules.lines) {
      expect(MasteryRules.blockerOf(state, 'a', line.line), MasteryRules.status(state, 'a', line.line).blocker);
    }
  });
}
