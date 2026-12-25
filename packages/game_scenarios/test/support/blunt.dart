import 'package:game_core/game_core.dart';

import 'bot.dart';

/// No plan at all: the whole army, but the commander, marches as one at the enemy nearest its middle and hits what it
/// reaches.
void blunt(Bot bot) {
  final army = [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u];
  if (army.isEmpty) return;
  final middle = Position(
      x: army.map((u) => u.position.x).reduce((a, b) => a + b) ~/ army.length,
      y: army.map((u) => u.position.y).reduce((a, b) => a + b) ~/ army.length);
  final foes = [
    for (final u in bot.state.units) if (DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position,
  ]..sort((a, b) => Bot.distance(a, middle).compareTo(Bot.distance(b, middle)));
  bot.strike([for (final u in army) u.id]);
  if (foes.isNotEmpty) {
    for (final u in army) {
      bot.march(u.id, foes.first);
    }
  }
  bot.strike([for (final u in army) u.id]);
}

/// No plan either: every fighter but the commander marches at the enemy nearest to itself and hits what it reaches.
void headlong(Bot bot) {
  bot.strike();
  for (final id in [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u.id]) {
    final from = bot.unit(id)?.position;
    if (from == null) continue;
    final foes = [
      for (final u in bot.state.units) if (DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position,
    ]..sort((a, b) => Bot.distance(a, from).compareTo(Bot.distance(b, from)));
    if (foes.isNotEmpty) bot.march(id, foes.first);
  }
  bot.strike();
}
