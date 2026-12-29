import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'package:game_ai/internals.dart';

/// The Hydaspes as a great battle: there is no way round the army to the king.
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  // Over the ford, then above or below the army.
  const ways = {
    'above': [Position(x: 22, y: 4), Position(x: 28, y: 3), Position(x: 37, y: 6)],
    'below': [Position(x: 22, y: 4), Position(x: 23, y: 24), Position(x: 37, y: 22)],
  };

  for (final MapEntry(key: way, value: points) in ways.entries) {
    for (final start in const [1, 8, 12, 18]) {
      for (final everybody in const [false, true]) {
        test('keeps the king from ${everybody ? 'everybody' : 'riders'} going $way from round $start', () {
          final bot = Bot('alexander_10');
          final king = bot.state.scenario!.objectives!.tags['porus.king']!.single;
          final place = bot.unit(king)!.position;
          final reached = <String, int>{};
          bot.play((b) {
            if (b.state.turn < start) return b.strike();
            for (final u in b.mine()) {
              if (!u.isCombatUnit || u.type == UnitType.commander) continue;
              if (!everybody && u.type != UnitType.rider) continue;
              var next = reached[u.id] ?? 0;
              if (next < points.length && Bot.distance(u.position, points[next]) <= 3) next++;
              reached[u.id] = next;
              if (b.run(Attack(b.me, u.id, place))) continue;
              b.march(u.id, next < points.length ? points[next] : place);
            }
            b.strike();
          }, rounds: 90);
          expect(bot.unit(king), isNotNull);
        });
      }
    }
  }
}
