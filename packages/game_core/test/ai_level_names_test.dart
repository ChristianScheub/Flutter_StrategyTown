// The engine knows the levels and doctrines by name, the computer players know the dials behind them. What the engine
// states as a constant must agree with the dials, and the saved names must stay as they are.
import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/neural/neural_agent.dart' show hardIsTrained;
import 'package:game_core/src/agents/rule_based/ai_difficulty.dart';
import 'package:game_core/src/agents/rule_based/doctrine.dart';
import 'package:test/test.dart';

void main() {
  test('the saved names of levels and doctrines', () {
    expect([for (final d in AiDifficulty.values) d.name],
        ['veryEasy', 'easy', 'medium', 'hardRules', 'mediumEnhanced', 'hard', 'mediumNext', 'veryHard']);
    expect([for (final d in Doctrine.values) d.name], ['balanced', 'rusher', 'turtle', 'boomer', 'skyAndSea', 'raider']);
  });

  test('every offered level has dials, and its handicap is the one of the dials', () {
    for (final level in AiDifficulty.values.where((l) => l.available)) {
      expect(level.profile.level, level, reason: level.name);
      expect(identical(level.handicap, level.profile.handicap), isTrue, reason: level.name);
    }
  });

  test('a fixed play style is offered where the dials play a doctrine of their own', () {
    for (final level in AiDifficulty.values) {
      expect(level.allowsPlaystyle, level.available && level.profile.doctrines && !level.profile.neural, reason: level.name);
    }
  });

  test('the network of the Adaptive AI is built in, or the level is not offered', () {
    expect(AiDifficulty.hard.available, hardIsTrained);
    expect(AiDifficulty.hard.profile.neural, isTrue);
  });

  test('a setting gives the dials of its level, with the play style when there is one', () {
    expect(const AiSetting(AiDifficulty.medium).profile, same(AiDifficulty.medium.profile));
    final styled = const AiSetting(AiDifficulty.medium, style: 'raider').profile;
    expect((styled.level, styled.fixedDoctrine), (AiDifficulty.medium, 'raider'));
    expect(styled.setting, const AiSetting(AiDifficulty.medium, style: 'raider'));
    expect(AiSeat.resolve('hard', style: 'raider'), const AiSetting(AiDifficulty.hard));
  });

  test('the dials of every doctrine are its own', () {
    expect({for (final d in Doctrine.values) d.knobs}.length, Doctrine.values.length);
  });
}
