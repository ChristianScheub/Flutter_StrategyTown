import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart';
import 'package:game_ai/internals.dart';

void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  test('Jena: Ruechel goes on fighting when the general is no longer at the camp', () {
    final bot = Bot('napoleon_06');
    final policy = solutions['napoleon_06']!();
    List<Unit> ruechel() {
      final ids = bot.state.scenario!.objectives!.tags['ruechel'] ?? const <String>[];
      return [for (final u in bot.state.units) if (ids.contains(u.id)) u];
    }

    bot.play((b) {
      if (ruechel().isEmpty) policy(b);
    }, rounds: 40);
    expect(ruechel(), isNotEmpty);
    // Nobody is ordered about any more: whoever stands about at the camp would stay there.
    bot.play((_) {}, rounds: 10);
    const camp = Area(3, 6, 9, 12);
    expect(ruechel().where((u) => !camp.contains(u.position)), isNotEmpty);
    expect(ruechel().any((u) => u.position.x > 12) || bot.verdict != null, isTrue, reason: '${[for (final u in ruechel()) u.position]}');
  });
}
