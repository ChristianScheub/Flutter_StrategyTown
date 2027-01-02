import 'package:game_core/game_core.dart';

import 'army_plays.dart';
import 'army_tactics.dart';
import 'bot.dart';
import 'firing_line.dart';
import 'solutions.dart' hide hunt;
import 'solutions_ww1.dart' show foes, hunt;

final Map<String, Policy Function()> napoleonSolutions = {
  'napoleon_01': () {
    final line = FiringLine(patience: 4), hill = FiringLine(patience: _never);
    // The guns stay out of the muskets' reach and go back early; in the fort they may fire from the second row.
    final battery = FiringLine(patience: _never, hurt: 60);
    return (bot) {
      final guns = [for (final u in bot.mine(UnitType.cannon)) u.id];
      detached.addAll(guns);
      if (stageOf(bot) == 'fort') {
        final fort = group(bot, 'fort');
        battery.cover = 0;
        if (fort.isNotEmpty) {
          // Wait at the mouth of the fort for the garrison; go in for the last of it.
          line.patience = fort.length <= 5 ? -1 : 4;
          battery.play(bot, const [], at(19, 10), men: guns);
          line.play(bot, fort, at(19, 9));
        } else {
          for (final id in [...guns, ...fighters(bot)]) {
            if (bot.run(Attack(bot.me, id, at(19, 5)))) continue;
            bot.march(id, at(19, guns.contains(id) ? 9 : 6));
            bot.run(Attack(bot.me, id, at(19, 5)));
          }
        }
      } else {
        // The landing has to come up through the mouth: hold the hill, and go out once it is thinned.
        final landing = group(bot, 'landing');
        battery.cover = 4;
        battery.play(bot, const [], at(19, 5), men: guns);
        line.patience = -1;
        landing.isNotEmpty && landing.length <= 8 ? line.play(bot, landing, at(19, 6)) : hill.play(bot, const [], at(19, 6));
      }
      detached.clear();
    };
  },
  'napoleon_02': () {
    final line = FiringLine(patience: -1);
    return (bot) {
      final guns = group(bot, 'guns');
      if (stageOf(bot) == 'guns' && guns.length <= 2) {
        // The horse over the ford, to hold its far end; when the guns are gone, whoever is near goes with it.
        final near = fighters(bot)
          ..sort((a, b) => Bot.distance(bot.unit(a)!.position, at(21, 17)).compareTo(Bot.distance(bot.unit(b)!.position, at(21, 17))));
        for (final id in {for (final u in bot.mine(UnitType.dragoon)) u.id, if (guns.isEmpty) ...near.take(4)}) {
          bot.march(id, at(21, 17));
          bot.strike([id]);
          detached.add(id);
        }
      }
      line.play(bot, stageOf(bot) == 'cross' ? group(bot, 'rearguard') : guns, at(22, 9));
      detached.clear();
      generalSafe(bot);
    };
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
  'napoleon_06': () {
    final line = FiringLine();
    return (bot) {
      final first = stageOf(bot) == 'first';
      holdPost(bot, first ? 7 : 0, at(3, 9), () {
        first
            ? line.play(bot, group(bot, 'first'), at(24, 5))
            : line.play(bot, [...group(bot, 'ruechel'), ...group(bot, 'second')], at(24, 8));
        // Ruechel comes in behind the army. The general is at the camp while the first corps is beaten; then with the men,
        // as the hint asks, but out of the enemy's reach.
        first ? generalAway(bot, at(3, 9)) : generalSafe(bot);
      });
    };
  },
  'napoleon_07': () {
    // The guns keep out of reach: one enemy at most may answer where they fire from.
    final line = FiringLine(hurt: 35, standing: 'redoubts', cover: 1);
    return (bot) => holdPost(bot, 4, at(4, 12), () {
          final south = bot.state.getBuildingAt(at(24, 17))?.ownerID;
          final target = stageOf(bot) == 'fleches' ? (south != null && south != bot.me ? at(24, 17) : at(24, 8)) : at(31, 12);
          // Their fresh men and reserve come out between the redoubts: meet them there before going on.
          final came = [for (final p in [...group(bot, 'reserve'), ...group(bot, 'fresh'), ...group(bot, 'platov')]) if (p.x < 29) p];
          // The Guard stays back; the dragoons take the redoubts, everybody else keeps as far off as he shoots.
          final men = [for (final id in fighters(bot)) if (bot.unit(id)!.type != UnitType.soldierTroop) id];
          line.fire(bot, men);
          for (final id in men) {
            final u = bot.unit(id);
            if (u == null) continue;
            final range = u.combatCapability!.attackRange;
            bot.march(id, came.length > 6 ? at(range > 1 ? 22 - range : 20, 12) : at(target.x - (range > 1 ? range : 0), target.y));
            bot.run(Attack(bot.me, id, target));
          }
          line.fire(bot, men);
        });
  },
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

/// So much patience that the line never goes in by itself.
const _never = 99;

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
