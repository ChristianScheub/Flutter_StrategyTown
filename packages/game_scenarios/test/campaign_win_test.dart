import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart';
import 'package:game_ai/internals.dart';

/// Every mission is won by playing it through the same commands a player gives.
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  for (final entry in solutions.entries) {
    test('${entry.key} can be won', () {
      final bot = Bot(entry.key);
      final verdict = bot.play(entry.value(), rounds: 90);
      print('${entry.key}: ${verdict == null ? 'open in ${bot.state.turn}' : '${verdict.won ? 'WON' : 'LOST'} round ${verdict.round} stars ${verdict.stars}'} '
          'stage ${bot.state.scenario!.objectives!.stage} units ${bot.mine().length}');
      expect(verdict?.won, isTrue);
    }, timeout: const Timeout(Duration(minutes: 10)));
  }

  test('every mission has a solution', () {
    expect(solutions.keys.toSet(), {for (final m in Campaign.missions) m.id});
  });
}
