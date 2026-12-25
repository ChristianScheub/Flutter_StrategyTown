import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'bot.dart';

/// A great battle is not won past the army: riders, or everybody, going for the enemy general [general] by one of the
/// [ways], at once or later, never win with the own army as good as untouched.
void noRidePast(Scenario mission, String general, Map<String, List<Position>> ways) {
  for (final MapEntry(key: way, value: points) in ways.entries) {
    for (final start in const [1, 6, 10, 16]) {
      for (final everybody in const [false, true]) {
        test('${mission.id} keeps its general from ${everybody ? 'everybody' : 'riders'} going $way from round $start', () {
          GameRng.seed(5);
          final bot = Bot.of(mission);
          final id = bot.state.scenario!.objectives!.tags[general]!.single;
          final place = bot.unit(id)!.position;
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
          }, rounds: mission.objectives!.roundLimit! + 2);
          final lost = bot.state.scenario!.objectives!.lost[bot.me] ?? const <String, int>{};
          final cheap = (bot.verdict?.won ?? false) && lost.values.fold(0, (a, b) => a + b) <= 8;
          expect(cheap, isFalse, reason: 'round ${bot.verdict?.round}, lost $lost');
        }, timeout: const Timeout(Duration(minutes: 5)));
      }
    }
  }
}
