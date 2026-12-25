import 'package:game_core/game_core.dart';

import 'army_tactics.dart';
import 'bot.dart';
import 'solutions.dart';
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

final Map<String, Policy Function()> frederickSolutions = {
  'frederick_01': () => (bot) => stageOf(bot) == 'charge' ? stand(bot, at(12, 9)) : against(bot, ['foot'], at(20, 9)),
  'frederick_02': () => (bot) => stageOf(bot) == 'village' ? stand(bot, at(11, 9)) : against(bot, ['line', 'first'], at(22, 9)),
  'frederick_03': () => (bot) => stageOf(bot) == 'saxons' ? against(bot, ['saxons'], at(18, 6)) : against(bot, ['austrians'], at(20, 9)),
  'frederick_04': () => (bot) => stageOf(bot) == 'guns' && group(bot, 'field').length >= 4
      // The field army first, before it reaches the camp.
      ? against(bot, ['field'], at(24, 12))
      : against(bot, ['battery', 'hussars', 'field'], at(20, 7)),
  'frederick_05': () => (bot) => stageOf(bot) == 'relief' ? against(bot, ['column'], at(21, 9)) : against(bot, ['saxons'], at(8, 9)),
  'frederick_06': () => (bot) => stageOf(bot) == 'wing' ? against(bot, ['wing'], at(22, 12)) : against(bot, ['reserve', 'army'], at(24, 12)),
  'frederick_07': () => (bot) {
        if (stageOf(bot) == 'try') {
          against(bot, ['battery'], at(20, 11));
        } else if (group(bot, 'horse').length > 7 && bot.mine().any((u) => group(bot, 'horse').any((h) => Bot.distance(h, u.position) <= 5))) {
          // Their horse comes on: turn and make it pay before going on.
          against(bot, ['horse'], at(3, 12));
        } else {
          walk(bot, at(3, 12));
        }
      },
  'frederick_08': () => (bot) => bot.state.turn < 7 ? walk(bot, at(34, 13)) : against(bot, ['column'], at(34, 14)),
  'frederick_09': () => (bot) => stageOf(bot) == 'bakery' ? against(bot, ['garrison'], at(21, 11)) : walk(bot, at(35, 11)),
  'frederick_10': () => (bot) {
        switch (stageOf(bot)) {
          case 'feint':
            walk(bot, at(29, 6));
          case 'march':
            walk(bot, at(29, 28));
          default:
            against(bot, ['austria.left', 'austria.centre', 'austria.right', 'austria.horse', 'austria.general'], _leuthenGate);
            for (final u in bot.mine(UnitType.dragoon).take(2)) {
              bot.march(u.id, _leuthenGate);
              bot.run(Attack(bot.me, u.id, at(36, 17)));
            }
        }
      },
};

const _leuthenGate = Position(x: 36, y: 17);
