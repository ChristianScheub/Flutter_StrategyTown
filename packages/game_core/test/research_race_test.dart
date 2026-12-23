import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

void main() {
  test('the research race follows the research of the state', () {
    final manager = PlayerManager().addAIPlayer(id: 'a', name: 'a').addAIPlayer(id: 'b', name: 'b');
    var state = GameState.empty().copyWith(playerManager: manager, researchVictory: true);
    expect(ResearchRules.raceOf(state)['a']!.stage, 0);
    expect(ResearchRules.raceOf(state.copyWith(turn: state.turn))['b']!.stage, 0);
    state = state.copyWith(research: {'a': const PlayerResearch(completed: {'agi_1'})});
    expect(ResearchRules.raceOf(state)['a']!.stage, 1);
    expect(ResearchRules.raceOf(state)['b']!.stage, 0);
    expect(ResearchRules.raceOf(state.copyWith(researchVictory: false)), isEmpty);
  });
}
