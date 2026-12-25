import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';

/// The great battle at the end of a life must not fall to a player without a plan: every round the whole army marches,
/// side by side, at whoever of the enemy is nearest to its middle. The commander stays at home; nothing is trained.
void main() {
  setUpAll(() {
    Campaign.install();
    TurnOrchestrator.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  void march(Bot bot, {required bool shootFirst}) {
    final men = [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u];
    if (men.isEmpty) return;
    final middle = Position(
        x: men.fold(0, (sum, u) => sum + u.position.x) ~/ men.length,
        y: men.fold(0, (sum, u) => sum + u.position.y) ~/ men.length);
    final foes = [
      for (final u in bot.state.units)
        if (u.ownerID != bot.me && DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position,
    ]..sort((a, b) => Bot.distance(a, middle).compareTo(Bot.distance(b, middle)));
    final ids = [for (final u in men) u.id];
    if (shootFirst) bot.strike(ids);
    if (foes.isNotEmpty) {
      for (final id in ids) {
        bot.march(id, foes.first);
      }
    }
    bot.strike(ids);
  }

  for (final id in ['alexander_10', 'caesar_05', 'caesar_07', 'caesar_10']) {
    for (final shootFirst in [true, false]) {
      test('$id is not won by marching at the nearest enemy${shootFirst ? ', shooting first' : ''}', () {
        expect(Bot(id).play((bot) => march(bot, shootFirst: shootFirst), rounds: 100)?.won, isFalse);
      });
    }
  }
}
