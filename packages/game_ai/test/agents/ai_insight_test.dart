// What a screen is told about a computer player when somebody else than the central computer player fills the port:
// what the state records is still known.
import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

class _SomebodyElse implements ComputerPlayers {
  @override
  void playTurn(PlayerSession session, AiSetting setting) {}

  @override
  void handBack(String playerId) {}

  @override
  void reset() {}
}

void main() {
  test('level and memory come from the level the state records, else Easy and everything', () {
    final insight = AiInsight.of(_SomebodyElse());
    final state = GameState.empty().copyWith(aiLevels: {'a': 'hardRules', 'b': 'veryEasy'});
    expect(insight.levelOf(state, 'a'), AiDifficulty.hardRules);
    expect(insight.memoryOf(state, 'b'), AiDifficulty.veryEasy.profile.diplomacyMemory);
    expect(insight.levelOf(state, 'nobody'), AiDifficulty.easy);
    expect(insight.memoryOf(state, 'nobody'), DiplomacyMemory.all);
    expect(insight.forecast(state, 'a', 'b', ProposalKind.pact).network, isTrue);
  });
}
