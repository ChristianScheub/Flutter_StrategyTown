import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'package:game_ai/internals.dart';

/// Troops that stand on the map from the first round, waiting for their cue, are not helpless, and beating them
/// early does not decide the mission by itself.
void main() {
  setUpAll(() {
    Campaign.install();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  const waiting = {
    'frederick_06': 'reserve',
    'napoleon_03': 'charge2',
    'napoleon_07': 'fresh',
  };

  for (final MapEntry(key: id, value: tag) in waiting.entries) {
    test('$id: $tag fights back when attacked before its cue', () {
      final bot = Bot(id);
      final ids = bot.state.scenario!.objectives!.tags[tag]!;
      final attacker = bot.mine().firstWhere((u) => u.type == UnitType.dragoon || u.type == UnitType.musketeer);
      final target = bot.state.units.firstWhere((u) => ids.contains(u.id));
      final beside = [
        for (final (dx, dy) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) Position(x: target.position.x + dx, y: target.position.y + dy),
      ].firstWhere((p) => bot.state.units.every((u) => u.position != p) && bot.state.map.getTile(p).isWalkable);
      bot.state = bot.state.copyWith(units: [for (final u in bot.state.units) u.id == attacker.id ? u.copyWith(position: beside) : u]);
      final before = bot.unit(attacker.id)!.currentHealth;
      expect(bot.run(Attack(bot.me, attacker.id, target.position)), isTrue);
      bot.play((_) {}, rounds: 1);
      expect(bot.unit(attacker.id)?.currentHealth ?? 0, lessThan(before));
    });

    test('$id: beating $tag early does not decide the mission', () {
      final bot = Bot(id);
      final ids = bot.state.scenario!.objectives!.tags[tag]!;
      bot.state = bot.state.copyWith(units: [for (final u in bot.state.units) if (!ids.contains(u.id)) u]);
      bot.play((_) {}, rounds: 1);
      expect(bot.verdict, isNull);
    });
  }
}
