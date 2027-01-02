import 'package:game_core/game_core.dart';

import 'bot.dart';

/// Archers against a garrison of [guards], the [gone] units taken off the map: six of them shoot from as far as they can
/// and step back, never within the reach of the fort at [fort]. Returns the rounds it took and the archers lost.
({int rounds, int lost, int left}) stepBack(Bot bot, Set<String> guards, Set<String> gone, Position fort) {
  final archers = [for (final u in bot.mine(UnitType.archer).take(6)) u.id];
  var row = 0;
  bot.state = bot.state.copyWith(units: [
    for (final u in bot.state.units)
      if (!gone.contains(u.id)) archers.contains(u.id) ? u.copyWith(position: Position(x: 22, y: 7 + row++)) : u
  ]);
  // The rest of the army is put back every round: the mission goes on, and only the archers fight.
  final rest = [for (final u in bot.mine()) if (!archers.contains(u.id)) u];
  final restIds = {for (final u in rest) u.id};
  List<Unit> foes() => [for (final u in bot.state.units) if (guards.contains(u.id)) u]
    ..sort((a, b) => a.currentHealth.compareTo(b.currentHealth));
  var rounds = 0;
  while (rounds < 60 && foes().isNotEmpty && archers.any((a) => bot.unit(a) != null) && !bot.state.isGameOver) {
    rounds++;
    for (final id in archers) {
      final u = bot.unit(id);
      if (u == null) continue;
      final from = u.position;
      final spots = [
        for (var dx = -2; dx <= 2; dx++)
          for (var dy = -2; dy <= 2; dy++)
            if (dx.abs() + dy.abs() <= 2) Position(x: from.x + dx, y: from.y + dy)
      ].where((p) => bot.state.map.isValidPosition(p) && Bot.distance(p, fort) > 5).toList()
        ..sort((a, b) => a.x - b.x);
      var shot = false;
      for (final p in spots) {
        final kept = bot.state;
        if (p != from && !bot.run(MoveUnit(bot.me, id, p))) continue;
        if (foes().any((f) => bot.run(Attack(bot.me, id, f.position)))) {
          shot = true;
          break;
        }
        bot.state = kept;
      }
      if (!shot && foes().isNotEmpty) {
        final near = foes().reduce((a, b) => Bot.distance(a.position, from) <= Bot.distance(b.position, from) ? a : b);
        if (Bot.distance(near.position, from) > 4) bot.march(id, near.position);
      }
    }
    bot.state = TurnService.finishRound(bot.orchestrator.runAiPlayers(bot.state));
    bot.state = bot.state.copyWith(units: [for (final u in bot.state.units) if (!restIds.contains(u.id)) u, ...rest]);
  }
  return (rounds: rounds, lost: archers.where((a) => bot.unit(a) == null).length, left: foes().length);
}
