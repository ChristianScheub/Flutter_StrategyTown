import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('a start line written later is the line written at once', () {
    GameRng.seed(1);
    final state = GameState.initial();
    final eager = GameRecorder.start(state, notes: const {'source': 'test'});
    final line = eager.lines.first;
    eager.stop();

    final later = GameRecorder.start(state, notes: const {'source': 'test'}, deferState: true);
    expect(later.linesSoFar, ['']);
    later.endRound(state);
    expect(later.lines.first, line);
    expect(later.lines, hasLength(2));
    later.stop();

    final given = GameRecorder.start(state, notes: const {'source': 'test'}, deferState: true)
      ..completeStart(jsonEncode(state.toJson()));
    expect(given.lines.first, line);
    given.stop();
  });
}
