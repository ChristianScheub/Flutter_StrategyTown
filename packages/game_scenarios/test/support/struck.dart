import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'bot.dart';

/// In the mission [id] the waiting units of [group] set off as soon as one of them is shot from as far as a gun reaches:
/// the trigger [fired] fires (none for a free side, which has no cue) and they leave their places. With [loss] above one they stand that many losses: the shot
/// makes the last of them.
void ridesWhenStruck(String id, String group, String? fired, {int loss = 0}) {
  test('$id: the waiting $group moves when shot at from afar', () {
    final bot = Bot(id);
    final ids = bot.state.scenario!.objectives!.tags[group]!.toSet();
    bot.play((_) {}, rounds: 1);
    if (loss > 0) {
      // All but one have fallen before; whoever is shot at has no health left to spare.
      final dead = ids.take(loss - 1).toSet();
      bot.state = bot.state.copyWith(units: [
        for (final u in bot.state.units)
          if (!dead.contains(u.id)) ids.contains(u.id) ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: 1)) : u,
      ]);
    }
    if (fired != null) expect(bot.state.scenario!.objectives!.fired, isNot(contains(fired)));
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
    if (fired != null) expect(bot.state.scenario!.objectives!.fired, contains(fired));
    expect(bot.state.units.any((u) => before[u.id] != null && before[u.id] != u.position), isTrue);
  });
}
