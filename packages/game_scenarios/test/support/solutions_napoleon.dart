import 'package:game_core/game_core.dart';

import 'army_plays.dart';
import 'army_tactics.dart';
import 'bot.dart';
import 'solutions.dart' hide hunt;
import 'solutions_caesar.dart';
import 'solutions_ww1.dart' show foes, hunt;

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
  // The guns draw the guard of Hougoumont out onto the line; then the whole army meets the Prussians before Plancenoit.
  // Only when they are gone and 17 men stand at the inn with the Emperor does the rest take La Haye Sainte and leave.
  'napoleon_10': () => (bot) {
        const town = (18, 23);
        bool isType(String id, UnitType type) => bot.unit(id)?.type == type;
        bool gun(String id) => isType(id, UnitType.cannon);
        List<String> nearestTo(Position place, Iterable<String> ids) => [...ids]
          ..sort((a, b) => Bot.distance(bot.unit(a)!.position, place).compareTo(Bot.distance(bot.unit(b)!.position, place)));
        // In line at ([x], [y]), two deep and [rows] long, the guns behind it.
        void line(List<String> ids, int x, int y, {int rows = 6}) {
          bot.strike(ids);
          final guns = ids.where(gun).toList(), men = [for (final id in ids) if (!gun(id)) id];
          for (final (i, id) in guns.indexed) {
            bot.march(id, at(x - 1, y - 1 + i % 3));
          }
          for (final (i, id) in men.indexed) {
            bot.march(id, at(x + i % 2, y - rows ~/ 2 + (i ~/ 2) % rows));
          }
          bot.strike(ids);
        }

        void toInn(Iterable<String> ids) {
          for (final (i, id) in ids.indexed) {
            bot.march(id, at(2 + i % 4, 14 + (i ~/ 4) % 5));
          }
          for (final u in bot.mine(UnitType.commander)) {
            bot.march(u.id, at(3, 15));
          }
        }

        final all = fighters(bot);
        switch (stageOf(bot)) {
          case 'farms':
            final guard = group(bot, 'hougoumont');
            if (guard.length >= 6 && bot.state.turn < 14) {
              final out = guard.where((p) => p.x <= 26).toList();
              if (out.isNotEmpty) return hunt(bot, all, out);
              line([for (final id in all) if (!gun(id)) id], 23, 6);
              hunt(bot, all.where(gun).toList(), guard);
            } else {
              hunt(bot, all, guard.isEmpty ? [at(26, 6)] : guard);
              if (guard.length < 4) {
                for (final id in all.take(20)) {
                  bot.march(id, at(25, 6));
                }
              }
            }
          case 'centre':
            final bulow = group(bot, 'bulow');
            final arrived = bot.state.scenario!.objectives!.tags['bulow'] != null;
            if (!arrived || bulow.isNotEmpty) {
              // Not too far out: their horse would be in the town behind the army's back.
              final near = bulow.where((p) => Bot.distance(p, at(town.$1, town.$2)) <= (bulow.length < 6 ? 14 : 10)).toList();
              final post = nearestTo(at(14, 25), all.where((id) => isType(id, UnitType.musketeer))).take(6).toList();
              final field = [for (final id in all) if (!post.contains(id)) id];
              final close = bulow.where((p) => Bot.distance(p, at(14, 25)) <= 4).toList();
              close.isEmpty ? line(post, 14, 25, rows: 3) : hunt(bot, post, close);
              return near.isEmpty ? line(field, town.$1, town.$2) : hunt(bot, field, near);
            }
            final foot = nearestTo(at(14, 25), all.where((id) => isType(id, UnitType.musketeer)));
            final guard = foot.take(4).toList(), home = nearestTo(at(4, 16), foot.skip(4)).take(17).toList();
            final rest = [for (final id in all) if (!guard.contains(id) && !home.contains(id)) id];
            toInn(home);
            line(guard, 14, 25, rows: 2);
            final there = home.where((id) => bot.unit(id)!.position.x <= 6 && (bot.unit(id)!.position.y - 16).abs() <= 3);
            if (there.length < 16) return line(rest, 20, 18);
            // Fire only at the farm and at who comes out: a shot at the ridge brings all of it down.
            final farm = group(bot, 'lahaye');
            final out = foes(bot, {'wellington'}).where((p) => p.x <= 31 && !farm.contains(p)).toList();
            void fire(String id) {
              while (bot.unit(id) != null && [...out, ...farm, at(33, 17)].any((p) => bot.run(Attack(bot.me, id, p)))) {}
            }

            for (final id in [...rest.where(gun), ...rest.where((id) => !gun(id))]) {
              fire(id);
              final from = bot.unit(id)?.position;
              if (from == null) continue;
              final to = nearest(out.isNotEmpty ? out : farm, from) ?? at(33, 17);
              if (!gun(id) || Bot.distance(from, to) > 4) bot.march(id, to);
              fire(id);
            }
          default:
            final guard = nearestTo(at(14, 25), all).where((id) => Bot.distance(bot.unit(id)!.position, at(14, 25)) <= 3).take(5).toList();
            final near = foes(bot, {'wellington', 'prussians'}).where((p) => Bot.distance(p, at(14, 25)) <= 5).toList();
            near.isEmpty ? line(guard, 14, 25, rows: 2) : hunt(bot, guard, near);
            bot.strike();
            toInn([for (final id in all) if (!guard.contains(id)) id]);
            bot.strike();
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
