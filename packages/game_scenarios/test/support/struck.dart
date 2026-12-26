import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'bot.dart';

/// In the mission [id] the waiting units of [group] set off as soon as one of them is wounded: the trigger [fired] fires
/// and they leave their places.
void ridesWhenStruck(String id, String group, String fired) {
  test('$id: the waiting $group moves as soon as one of them is wounded', () {
    final bot = Bot(id);
    final ids = bot.state.scenario!.objectives!.tags[group]!.toSet();
    bot.play((_) {}, rounds: 1);
    expect(bot.state.scenario!.objectives!.fired, isNot(contains(fired)));
    // A shooter of the player takes a shot from as far as it reaches.
    final shooters = bot.mine().where((u) => u.type == UnitType.cannon || u.type == UnitType.musketeer || u.type == UnitType.archer);
    var shot = false;
    for (final shooter in shooters) {
      for (final target in [for (final u in bot.state.units) if (ids.contains(u.id)) u]) {
        for (final d in const [4, 3, 2]) {
          for (final (dx, dy) in [(-d, 0), (d, 0), (0, -d), (0, d)]) {
            final from = Position(x: target.position.x + dx, y: target.position.y + dy);
            if (shot || !bot.state.map.getTile(from).isWalkable || bot.state.units.any((u) => u.position == from)) continue;
            final kept = bot.state;
            bot.state = kept.copyWith(units: [for (final u in kept.units) u.id == shooter.id ? u.copyWith(position: from) : u]);
            shot = bot.run(Attack(bot.me, shooter.id, target.position));
            if (!shot) bot.state = kept;
          }
        }
      }
    }
    expect(shot, isTrue);
    final before = {for (final u in bot.state.units) if (ids.contains(u.id)) u.id: u.position};
    bot.play((_) {}, rounds: 2);
    expect(bot.state.scenario!.objectives!.fired, contains(fired));
    expect(bot.state.units.any((u) => before[u.id] != null && before[u.id] != u.position), isTrue);
  });
}
