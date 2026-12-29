import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart';
import 'package:game_ai/internals.dart';

/// Every star of Gaugamela can be earned, also "Lose at most 4 riders".
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  test('is won with all three stars', () {
    final verdict = Bot('alexander_06').play(solutions['alexander_06']!(), rounds: 80);
    expect((verdict?.won, verdict?.stars), (true, 3));
  });
}
