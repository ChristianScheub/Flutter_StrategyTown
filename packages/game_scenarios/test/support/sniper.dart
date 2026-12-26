import 'package:game_core/game_core.dart';

import 'bot.dart';

/// Shooting a waiting body of troops from as far as the guns reach: all cannons of the player are put four tiles from
/// [group] at the start and do nothing but fire on it and keep that distance, while the rest of the enemy is held where
/// it began. What came of it after [rounds] rounds.
({int of, int fallen, int guns, int gunsLost}) snipe(Bot bot, String group, {int rounds = 30}) {
  Set<String> ids() => bot.state.scenario!.objectives!.tags[group]!.toSet();
  List<Unit> foes() => [for (final u in bot.state.units) if (ids().contains(u.id)) u];

  /// Free tiles four away from the nearest of the group, the nearest to [from] first.
  List<Position> posts(Position from) {
    final there = [for (final u in foes()) u.position];
    final taken = {for (final u in bot.state.units) u.position, for (final b in bot.state.buildings) b.position};
    final found = <Position>{};
    for (final p in there) {
      for (var dx = -4; dx <= 4; dx++) {
        for (final dy in {4 - dx.abs(), dx.abs() - 4}) {
          final at = Position(x: p.x + dx, y: p.y + dy);
          if (!bot.state.map.isValidPosition(at) || !bot.state.map.getTile(at).isWalkable || taken.contains(at)) continue;
          final safe = there.every((q) => Bot.distance(q, at) >= 4) &&
              bot.state.units.every((u) => u.ownerID == bot.me || ids().contains(u.id) || Bot.distance(u.position, at) > 4);
          if (safe) found.add(at);
        }
      }
    }
    return found.toList()..sort((a, b) => Bot.distance(a, from).compareTo(Bot.distance(b, from)));
  }

  final guns = [for (final u in bot.mine(UnitType.cannon)) u.id];
  for (final id in guns) {
    final at = posts(bot.unit(id)!.position).firstOrNull;
    if (at == null) continue;
    bot.state = bot.state.copyWith(units: [for (final u in bot.state.units) u.id == id ? u.copyWith(position: at) : u]);
  }
  final of = foes().length;
  // Everybody else of the enemy is held where it began: what is measured is this body alone.
  final others = [for (final u in bot.state.units) if (u.ownerID != bot.me && !ids().contains(u.id)) u];
  final rest = {for (final u in others) u.id};
  bot.play((b) {
    b.state = b.state.copyWith(units: [for (final u in b.state.units) if (!rest.contains(u.id)) u, ...others]);
    for (final id in guns) {
      var shot = false;
      for (var again = true; again && b.unit(id) != null;) {
        final targets = foes()..sort((a, c) => a.currentHealth.compareTo(c.currentHealth));
        again = targets.any((t) => b.run(Attack(b.me, id, t.position)));
        shot = shot || again;
      }
      final u = b.unit(id);
      if (!shot && u != null && foes().isNotEmpty) {
        final to = posts(u.position);
        if (to.isNotEmpty) b.march(id, to.first);
      }
    }
  }, rounds: rounds);
  return (of: of, fallen: of - foes().length, guns: guns.length, gunsLost: guns.where((id) => bot.unit(id) == null).length);
}
