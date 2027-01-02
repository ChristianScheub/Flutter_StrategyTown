import 'package:game_core/game_core.dart';

import 'army_plays.dart';
import 'army_tactics.dart';
import 'bot.dart';
import 'firing_line.dart';
import 'solutions.dart';

final Map<String, Policy Function()> frederickSolutions = {
  'frederick_01': () => (bot) => stageOf(bot) == 'charge' ? stand(bot, at(12, 9)) : against(bot, ['foot'], at(20, 9)),
  'frederick_02': () => (bot) => stageOf(bot) == 'village' ? stand(bot, at(11, 9)) : against(bot, ['line', 'first'], at(22, 9)),
  // Straight at the Saxons: they must be beaten by dawn.
  'frederick_03': () {
    final line = FiringLine(patience: -1);
    return (bot) => stageOf(bot) == 'saxons'
        ? line.play(bot, group(bot, 'saxons'), at(18, 6))
        : line.play(bot, group(bot, 'austrians'), at(20, 9));
  },
  // The Austrians are free to come: turn on them from farther off.
  'frederick_04': () => _near(10, (bot) => stageOf(bot) == 'guns' && group(bot, 'field').length >= 4
      // The field army first, before it reaches the camp.
      ? against(bot, ['field'], at(24, 12))
      : against(bot, ['battery', 'hussars', 'field'], at(20, 7))),
  // Wait at the river: the column comes into the fire. Whoever is hurt goes back early.
  'frederick_05': () {
    final line = FiringLine(hurt: 50);
    return (bot) => stageOf(bot) == 'relief'
        ? line.play(bot, group(bot, 'column'), at(21, 9))
        : line.play(bot, group(bot, 'saxons'), at(8, 9));
  },
  // The guns at the ponds draw the wing into the line, then the army.
  'frederick_06': () {
    final line = FiringLine();
    return (bot) => stageOf(bot) == 'wing'
        ? line.play(bot, group(bot, 'wing'), at(18, 12))
        : line.play(bot, [...group(bot, 'army'), ...group(bot, 'reserve')], at(24, 12));
  },
  // The ridge and the battery sally: hold the body together and turn only on who comes close.
  'frederick_07': () => _near(4, (bot) {
        if (stageOf(bot) == 'try') {
          against(bot, ['battery'], at(20, 11));
        } else if (group(bot, 'horse').length > 7 && bot.mine().any((u) => group(bot, 'horse').any((h) => Bot.distance(h, u.position) <= 5))) {
          // Their horse comes on: turn and make it pay before going on.
          against(bot, ['horse'], at(3, 12));
        } else {
          walk(bot, at(3, 12));
        }
      }),
  // Draw up across their way first, then fall on them; once they turn on the army, let them come.
  'frederick_08': () {
    final line = FiringLine(hurt: 50);
    return (bot) {
      if (bot.state.turn < 13) return stand(bot, at(30, 10));
      line.patience = bot.state.scenario!.objectives!.fired.contains('rear') ? 1 : -1;
      line.play(bot, group(bot, 'column'), at(34, 14));
    };
  },
  'frederick_09': () {
    final line = FiringLine(patience: 0, hurt: 20);
    return (bot) {
      if (stageOf(bot) == 'bakery') return line.play(bot, group(bot, 'garrison'), at(21, 11));
      // The corps across the road first: there is no way round it.
      group(bot, 'corps').length > 3 ? line.play(bot, group(bot, 'corps'), at(28, 11)) : walk(bot, at(35, 11));
    };
  },
  'frederick_10': () {
    final north = along([at(21, 6), at(29, 6)]);
    final south = along([at(21, 8), at(21, 17), at(21, 28), at(29, 28)]);
    return (bot) {
      switch (stageOf(bot)) {
        case 'feint':
          north(bot);
        case 'march':
          south(bot);
        default:
          against(bot, ['austria.left', 'austria.centre', 'austria.right', 'austria.horse', 'austria.general'], _leuthenGate);
          for (final u in bot.mine(UnitType.dragoon).take(2)) {
            bot.march(u.id, _leuthenGate);
            bot.run(Attack(bot.me, u.id, at(36, 17)));
          }
      }
    };
  },
};

/// [policy] with its own [engageRadius].
Policy _near(int radius, Policy policy) => (bot) {
      final was = engageRadius;
      engageRadius = radius;
      policy(bot);
      engageRadius = was;
    };

/// Walks from place to place, keeping west of the hills: on to the next once twelve are near the last.
Policy along(List<Position> places) {
  var next = 0;
  return (bot) {
    final near = fighters(bot).where((id) => Bot.distance(bot.unit(id)!.position, places[next]) <= 5).length;
    if (next < places.length - 1 && near >= 12) next++;
    walk(bot, places[next]);
  };
}

const _leuthenGate = Position(x: 36, y: 17);
