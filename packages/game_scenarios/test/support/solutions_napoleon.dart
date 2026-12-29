import 'package:game_core/game_core.dart';

import 'army_plays.dart';
import 'army_tactics.dart';
import 'bot.dart';
import 'solutions.dart';
import 'solutions_caesar.dart';

final Map<String, Policy Function()> napoleonSolutions = {
  'napoleon_01': () => (bot) {
        // The guns stay at the foot of the hill until the fort is taken: the garrison comes out at them.
        final guns = [for (final u in bot.mine(UnitType.cannon)) u.id];
        final rest = [for (final u in bot.mine()) if (u.isCombatUnit && !guns.contains(u.id)) u.id];
        final storming = stageOf(bot) == 'fort';
        detached.addAll(guns);
        bot.strike(guns);
        for (final id in guns) {
          bot.march(id, storming ? at(19, 10) : at(19, 6));
        }
        bot.strike(rest);
        if (!storming) {
          // Everybody into the mouth of the fort: let them come to it.
          for (final id in rest) {
            bot.march(id, at(19, 6));
          }
          bot.strike(rest);
        } else if (bot.state.turn <= 5) {
          // Close up in front of the hill first.
          walk(bot, at(19, 9));
        } else {
          against(bot, ['fort'], at(19, 6));
          for (final u in bot.mine(UnitType.soldierTroop)) {
            bot.march(u.id, at(19, 6));
            bot.run(Attack(bot.me, u.id, at(19, 5)));
          }
        }
        bot.strike(guns);
        detached.clear();
      },
  'napoleon_02': () => (bot) {
        // Meet their horse with the line first.
        if (bot.state.turn <= 3) return stand(bot, at(12, 10));
        // Three horsemen over the ford, to hold its far end.
        final riders = [if (group(bot, 'guns').length <= 2) for (final u in bot.mine(UnitType.dragoon)) u.id];
        for (final id in riders) {
          bot.march(id, at(21, 17));
          bot.strike([id]);
        }
        detached.addAll(riders);
        stageOf(bot) == 'cross' ? walk(bot, at(22, 9)) : against(bot, ['guns', 'returning'], at(22, 9));
        detached.clear();
        generalBehind(bot, 1);
      },
  'napoleon_03': () => (bot) => holdPost(bot, 4, at(4, 12), () {
        final camp = group(bot, 'camp');
        final gone = camp.any((p) => p.x < 28);
        if (stageOf(bot) != 'camp' && !camp.any((p) => p.x < 14)) {
          stand(bot, at(13, 16));
        } else if (camp.any((p) => p.x < 13)) {
          // Bar the road to the river.
          against(bot, ['camp'], at(7, 12));
        } else {
          stand(bot, at(7, 12));
        }
        // The dragoons leave the square to head off the train.
        if (gone) {
          final van = camp.reduce((a, b) => a.x <= b.x ? a : b);
          for (final u in bot.mine(UnitType.dragoon)) {
            bot.strike([u.id]);
            bot.march(u.id, at(van.x - 2, van.y));
            bot.strike([u.id]);
          }
        }
      }),
  'napoleon_04': () => _engaging(4, (bot) => stageOf(bot) == 'back' ? walk(bot, at(14, 10)) : against(bot, ['austrians', 'flank'], at(20, 10))),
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
  'napoleon_06': () => _engaging(9, (bot) => holdPost(bot, stageOf(bot) == 'first' ? 7 : 0, at(3, 9), () {
        stageOf(bot) == 'first' ? against(bot, ['first'], at(24, 5)) : against(bot, ['ruechel', 'second'], at(24, 8));
        // Ruechel comes in behind the army: the general stays with the men, a little behind their middle.
        // At the camp while the first corps is beaten; then with the men, as the hint asks.
        if (stageOf(bot) == 'first') return generalAway(bot, at(3, 9));
        final men = [for (final id in fighters(bot)) bot.unit(id)!.position]..sort((a, b) => a.x - b.x);
        for (final u in bot.mine(UnitType.commander)) {
          if (men.isNotEmpty) bot.march(u.id, at(men[men.length ~/ 2].x - 4, men[men.length ~/ 2].y));
        }
      })),
  'napoleon_07': () => (bot) => holdPost(bot, 6, at(4, 12), () {
        final enemy = bot.state.getBuildingAt(at(24, 8))?.ownerID;
        final target = stageOf(bot) == 'fleches'
            ? (enemy != null && enemy != bot.me ? at(24, 8) : at(24, 17))
            : at(31, 12);
        skirmish(bot);
        for (final u in [...bot.mine().where((u) => !detached.contains(u.id))]) {
          if (!u.isCombatUnit || u.type == UnitType.commander || bot.unit(u.id) == null) continue;
          // The Guard stays back; the dragoons take the redoubts.
          if (u.type == UnitType.soldierTroop) continue;
          final gun = u.type == UnitType.cannon;
          final melee = u.type == UnitType.dragoon;
          bot.march(u.id, Position(x: target.x - (gun ? 3 : melee ? 0 : 2), y: target.y));
          bot.run(Attack(bot.me, u.id, target));
        }
        skirmish(bot);
      }),
  'napoleon_08': () => _engaging(4, (bot) {
        huntAll(bot, at(24, 7));
        if (bot.state.turn > 5) {
          for (final cart in [...bot.mine(UnitType.farmer)]) {
            bot.march(cart.id, cart.position.x < 19 ? at(20, 6) : at(27, 7));
          }
        }
      }),
  'napoleon_09': () => (bot) => stageOf(bot) == 'storm' ? stand(bot, at(19, 12)) : walk(bot, at(19, 26)),
  'napoleon_10': () => (bot) {
        /// The [count] units nearest to Plancenoit guard it against the Prussians; the others are returned.
        List<String> guardTown(int count) {
          final men = fighters(bot)..sort((a, b) => Bot.distance(bot.unit(a)!.position, at(14, 25)).compareTo(Bot.distance(bot.unit(b)!.position, at(14, 25))));
          final prussians = [...group(bot, 'bulow'), ...group(bot, 'blucher')];
          for (final id in men.take(count)) {
            final from = bot.unit(id)?.position;
            if (from == null) continue;
            bot.strike([id]);
            final foe = nearest(prussians.where((p) => Bot.distance(p, at(14, 25)) <= 9), from);
            bot.march(id, foe ?? at(15, 24));
            bot.strike([id]);
          }
          return men.skip(count).toList();
        }

        switch (stageOf(bot)) {
          case 'farms':
            // The rearguard for Plancenoit stays behind from the start.
            for (final id in guardTown(12)) {
              bot.march(id, at(28, 7));
              bot.strike([id]);
            }
          case 'centre':
            final others = guardTown(bot.state.scenario!.objectives!.tags['bulow'] != null && group(bot, 'bulow').isEmpty ? 0 : 12);
            final farm = group(bot, 'lahaye');
            if (farm.length < 3 && bot.state.getBuildingAt(at(33, 17))?.ownerID == null) {
              // The farm is taken: out of reach of the ridge.
              for (final id in others) {
                bot.strike([id]);
                bot.march(id, at(14, 20));
              }
              return;
            }
            bot.assault(others, farm.firstOrNull ?? at(33, 17));
            for (final id in others) {
              bot.run(Attack(bot.me, id, at(33, 17)));
            }
          default:
            for (final id in guardTown(16)) {
              bot.strike([id]);
              bot.march(id, at(3, 16));
            }
            for (final u in bot.mine(UnitType.commander)) {
              bot.march(u.id, at(3, 15));
            }
        }
      },
};

/// The general keeps just behind the men ([towards] 1: the enemy stands to the right of them; -1: they face a foe
/// from behind, so he goes to the far end).
void generalBehind(Bot bot, int towards) {
  final men = [for (final id in fighters(bot)) bot.unit(id)!.position]..sort((a, b) => (a.x - b.x) * towards);
  if (men.isEmpty) return;
  final rear = men.first;
  for (final u in bot.mine(UnitType.commander)) {
    bot.march(u.id, at(rear.x - towards, rear.y));
  }
}

/// [count] fighters, the ones nearest to [post], go there, stay and hit whoever comes; [army] is played with the rest.
void holdPost(Bot bot, int count, Position post, void Function() army) {
  final men = fighters(bot)
    ..sort((a, b) => Bot.distance(bot.unit(a)!.position, post).compareTo(Bot.distance(bot.unit(b)!.position, post)));
  final guard = men.take(count).toList();
  for (final id in guard) {
    if (Bot.distance(bot.unit(id)!.position, post) > 1) bot.march(id, post);
    bot.strike([id]);
  }
  detached.addAll(guard);
  try {
    army();
  } finally {
    detached.clear();
  }
}


/// The general stays at [place], out of the way of the fight.
void generalAway(Bot bot, Position place) {
  for (final u in bot.mine(UnitType.commander)) {
    bot.march(u.id, place);
  }
}

/// The test player turns on what comes within [radius] of the army.
Policy _engaging(int radius, Policy policy) => (bot) {
      final was = engageRadius;
      engageRadius = radius;
      policy(bot);
      engageRadius = was;
    };
