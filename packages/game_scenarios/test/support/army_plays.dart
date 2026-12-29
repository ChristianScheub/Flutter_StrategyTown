import 'package:game_core/game_core.dart';

import 'army_tactics.dart';
import 'bot.dart';
import 'solutions_caesar.dart';

/// The army goes for the nearest enemy of the group [tag], else for [otherwise].
void against(Bot bot, List<String> tags, Position otherwise) {
  skirmish(bot);
  huntArmy(bot, [for (final tag in tags) ...group(bot, tag)], otherwise);
}

/// Everybody stands around [post] and hits what comes into reach.
void stand(Bot bot, Position post) {
  skirmish(bot);
  for (final id in fighters(bot)) {
    final u = bot.unit(id)!;
    if (Bot.distance(u.position, post) > 2) bot.march(id, post);
  }
  skirmish(bot);
}

/// Everybody walks to [place], shooting on the way.
void walk(Bot bot, Position place) {
  skirmish(bot);
  for (final id in fighters(bot)) {
    bot.march(id, place);
  }
  skirmish(bot);
}

String stageOf(Bot bot) => bot.state.scenario!.objectives!.stage;

/// Everybody goes for the nearest enemy there is.
void huntAll(Bot bot, Position otherwise) {
  skirmish(bot);
  huntArmy(bot, [for (final u in bot.state.units) if (DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position], otherwise);
}
