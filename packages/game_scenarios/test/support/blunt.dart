import 'package:game_core/game_core.dart';

import 'bot.dart';

/// No plan at all: the whole army, but the commander, marches as one at the enemy nearest its middle and hits what it
/// reaches.
void blunt(Bot bot) {
  final army = _army(bot);
  if (army.isEmpty) return;
  final middle = Position(
      x: army.map((u) => u.position.x).reduce((a, b) => a + b) ~/ army.length,
      y: army.map((u) => u.position.y).reduce((a, b) => a + b) ~/ army.length);
  final foe = _nearestFoe(bot, middle);
  bot.strike([for (final u in army) u.id]);
  if (foe != null) {
    for (final u in army) {
      bot.march(u.id, foe);
    }
  }
  bot.strike([for (final u in army) u.id]);
}

/// No plan either: one after the other, every unit but the commander goes at the enemy nearest to it and hits what it
/// reaches.
void bluntEach(Bot bot) {
  for (final u in _army(bot)) {
    bot.strike([u.id]);
    final now = bot.unit(u.id);
    if (now == null) continue;
    final foe = _nearestFoe(bot, now.position);
    if (foe != null) bot.march(u.id, foe);
    bot.strike([u.id]);
  }
}

List<Unit> _army(Bot bot) => [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u];

Position? _nearestFoe(Bot bot, Position from) {
  Position? best;
  for (final u in bot.state.units) {
    if (!DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) continue;
    if (best == null || Bot.distance(u.position, from) < Bot.distance(best, from)) best = u.position;
  }
  return best;
}
