import 'package:game_core/game_core.dart';

import 'army_plays.dart';
import 'army_tactics.dart';
import 'solutions.dart';
import 'solutions_caesar.dart';

final Map<String, Policy Function()> napoleonSolutions = {
  'napoleon_01': () => (bot) {
        if (stageOf(bot) == 'fort') {
          against(bot, ['fort'], at(19, 6));
          for (final u in bot.mine(UnitType.soldierTroop)) {
            bot.march(u.id, at(19, 6));
            bot.run(Attack(bot.me, u.id, at(19, 5)));
          }
        } else if (stageOf(bot) == 'guns') {
          for (final u in bot.mine(UnitType.cannon)) {
            bot.march(u.id, at(19, 6));
          }
          stand(bot, at(17, 9));
        } else {
          // Back into the mouth of the fort, the guns behind the infantry: let them come to it.
          skirmish(bot);
          for (final u in bot.mine()) {
            if (u.isCombatUnit && u.type != UnitType.commander) bot.march(u.id, u.type == UnitType.cannon ? at(19, 4) : at(19, 6));
          }
          skirmish(bot);
        }
      },
  'napoleon_02': () => (bot) => stageOf(bot) == 'cross' ? walk(bot, at(22, 9)) : against(bot, ['guns', 'returning'], at(22, 9)),
  'napoleon_03': () => (bot) => stageOf(bot) == 'charges'
      ? stand(bot, at(13, 12))
      // Bar the road to the river before going for them.
      : (group(bot, 'camp').any((p) => p.x < 13) ? against(bot, ['camp'], at(7, 12)) : stand(bot, at(7, 12))),
  'napoleon_04': () => (bot) => stageOf(bot) == 'back' ? walk(bot, at(14, 10)) : against(bot, ['austrians', 'flank'], at(20, 10)),
  'napoleon_05': () => (bot) {
        switch (stageOf(bot)) {
          case 'leave':
            walk(bot, at(12, 13));
          case 'heights':
            walk(bot, at(23, 13));
          default:
            against(bot, ['russian', 'allies.columns', 'allies.centre', 'allies.general'], at(30, 14));
        }
      },
  'napoleon_06': () => (bot) => stageOf(bot) == 'first' ? against(bot, ['first'], at(24, 5)) : against(bot, ['ruechel', 'second'], at(24, 8)),
  'napoleon_07': () => (bot) {
        final enemy = bot.state.getBuildingAt(at(24, 8))?.ownerID;
        final target = stageOf(bot) == 'fleches'
            ? (enemy != null && enemy != bot.me ? at(24, 8) : at(24, 17))
            : at(31, 12);
        skirmish(bot);
        for (final u in [...bot.mine()]) {
          if (!u.isCombatUnit || u.type == UnitType.commander || bot.unit(u.id) == null) continue;
          // The Guard stays back; the dragoons take the redoubts.
          if (u.type == UnitType.soldierTroop) continue;
          final gun = u.type == UnitType.cannon;
          final melee = u.type == UnitType.dragoon;
          bot.march(u.id, Position(x: target.x - (gun ? 3 : melee ? 0 : 2), y: target.y));
          bot.run(Attack(bot.me, u.id, target));
        }
        skirmish(bot);
      },
  'napoleon_08': () => (bot) {
        huntAll(bot, at(24, 7));
        if (bot.state.turn > 5) {
          for (final cart in [...bot.mine(UnitType.farmer)]) {
            bot.march(cart.id, cart.position.x < 19 ? at(20, 6) : at(27, 7));
          }
        }
      },
  'napoleon_09': () => (bot) => stageOf(bot) == 'storm' ? stand(bot, at(19, 12)) : walk(bot, at(19, 26)),
  'napoleon_10': () => (bot) {
        switch (stageOf(bot)) {
          case 'farms':
            walk(bot, at(28, 7));
          case 'centre':
            against(bot, ['bulow'], at(30, 17));
            for (final u in bot.mine(UnitType.dragoon).take(3)) {
              bot.march(u.id, at(33, 17));
              bot.run(Attack(bot.me, u.id, at(33, 17)));
            }
          default:
            walk(bot, at(3, 16));
            for (final u in bot.mine(UnitType.commander)) {
              bot.march(u.id, at(3, 15));
            }
        }
      },
};
