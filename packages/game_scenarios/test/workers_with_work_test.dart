import 'package:game_ai/internals.dart';
import 'package:game_core/ai_support.dart' show ComputerRound;
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';

/// "The Hill Forts" has no forest and no stone: a computer player that takes over the side of the human trains no
/// lumberjack and no miner there.
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });

  test('alexander_09 played by the computer trains no worker without work', () {
    GameRng.seed(5);
    final bot = Bot('alexander_09');
    for (var round = 0; round < 30 && !bot.state.isGameOver; round++) {
      bot.state = ComputerRound.turn(ComputerRound.beginTurn(bot.state, bot.me), bot.orchestrator, bot.me,
          const AiSetting(AiDifficulty.hardRules));
      bot.state = TurnService.finishRound(bot.orchestrator.runAiPlayers(bot.state));
      expect([...bot.mine(UnitType.lumberjack), ...bot.mine(UnitType.miner)], isEmpty, reason: 'round ${bot.state.turn}');
    }
    expect(bot.state.turn, greaterThan(24));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
