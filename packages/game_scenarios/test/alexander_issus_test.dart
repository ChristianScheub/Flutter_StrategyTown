import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions_alexander.dart';

/// The guard of the royal tent comes out: Issus can still be won on the levels above Medium.
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });

  for (final level in const ['hardRules', 'mediumEnhanced']) {
    test('alexander_03 can be won on $level', () {
      GameRng.seed(5);
      final bot = Bot('alexander_03');
      bot.state = bot.state.copyWith(aiLevels: {for (final k in bot.state.aiLevels.keys) k: level});
      expect(bot.play(issusOnHard, rounds: 90)?.won, isTrue);
    });
  }
}
