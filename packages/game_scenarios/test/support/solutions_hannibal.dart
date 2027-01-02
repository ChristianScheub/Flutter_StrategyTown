import 'package:game_core/game_core.dart';

import 'army_plays.dart';
import 'army_tactics.dart';
import 'bot.dart';
import 'solutions.dart';
import 'solutions_caesar.dart';

final Map<String, Policy Function()> hannibalSolutions = {
  'hannibal_01': () => (bot) {
        if (stageOf(bot) == 'silver') {
          for (final cart in bot.mine(UnitType.farmer)) {
            bot.march(cart.id, at(4, 12));
          }
          huntAll(bot, at(5, 10));
          return;
        }
        final near = group(bot, 'near');
        if (near.isNotEmpty || bot.state.buildings.any((b) => b.position == at(12, 5) && b.ownerID != bot.me)) {
          go(bot, at(12, 5));
        } else if (group(bot, 'far').isNotEmpty) {
          // The far warriors cut riders down: the foot takes their village, the riders stay back.
          final riders = [for (final u in bot.mine(UnitType.rider)) u.id];
          detached.addAll(riders);
          huntArmy(bot, group(bot, 'far'), at(27, 14));
          detached.removeAll(riders);
        } else {
          go(bot, at(27, 14));
        }
      },
  'hannibal_02': () => (bot) {
        skirmish(bot);
        for (final id in fighters(bot)) {
          final u = bot.unit(id)!;
          final gate = stageOf(bot) == 'gate' ? at(26, 11) : at(35, 11);
          final siege = u.type == UnitType.catapult || u.type == UnitType.ram;
          if (siege) {
            bot.march(id, at(gate.x - (u.type == UnitType.ram ? 1 : 3), gate.y));
            bot.run(Attack(bot.me, id, gate));
            continue;
          }
          final foe = nearestFoe(bot, u.position);
          final near = foe != null && Bot.distance(foe, u.position) <= 5;
          bot.march(id, near ? foe : at(gate.x - 4, gate.y));
        }
        skirmish(bot);
      },
  'hannibal_03': () => (bot) {
        if (stageOf(bot) == 'river') {
          walk(bot, at(34, 10));
          return;
        }
        final commander = bot.mine(UnitType.commander).firstOrNull;
        final friend = bot.state.scenario!.objectives!.fired.contains('friendship');
        if (commander != null && !friend) bot.march(commander.id, at(21, 17));
        huntArmy(bot, friend ? group(bot, 'tribe') : [at(18, 16)], at(22, 5));
      },
  'hannibal_04': () => (bot) {
        final flanked = bot.state.scenario!.objectives!.fired.contains('flank');
        final riders = [for (final u in bot.mine(UnitType.rider)) u.id];
        final others = [for (final id in fighters(bot)) if (!riders.contains(id)) id];
        bot.strike();
        for (final id in riders) {
          final u = bot.unit(id)!;
          bot.march(id, !flanked || u.position.x < 22 ? at(22, 3) : (nearestFoe(bot, u.position) ?? at(22, 12)));
        }
        if (flanked) {
          for (final id in others) {
            final u = bot.unit(id);
            if (u == null) continue;
            // The elephants get over the water first, then they go on to the enemy like the rest.
            final crosses = u.type == UnitType.warElephant && u.position.x < 20;
            bot.march(id, crosses ? at(21, 14) : (nearestFoe(bot, u.position) ?? at(21, 14)));
          }
        }
        bot.strike();
      },
  'hannibal_05': () => (bot) {
        const way = [(9, 12), (9, 5), (17, 5), (24, 5), (24, 11), (31, 12), (40, 12)];
        skirmish(bot);
        for (final id in fighters(bot)) {
          final u = bot.unit(id)!;
          final foe = nearestFoe(bot, u.position);
          if (foe != null && Bot.distance(foe, u.position) <= 3 && u.type != UnitType.commander) {
            bot.march(id, foe);
            continue;
          }
          // The next point of the way after the nearest one.
          var best = 0;
          for (var i = 0; i < way.length; i++) {
            if (Bot.distance(u.position, at(way[i].$1, way[i].$2)) < Bot.distance(u.position, at(way[best].$1, way[best].$2))) best = i;
          }
          final next = way[(Bot.distance(u.position, at(way[best].$1, way[best].$2)) <= 4 ? best + 1 : best).clamp(0, way.length - 1)];
          // Nobody goes down into the plain before the elephants have caught up.
          final herd = bot.mine(UnitType.warElephant);
          final waits = u.type != UnitType.warElephant && next.$1 > 34 && herd.where((e) => e.position.x >= 36).length < 2;
          bot.march(id, waits ? at(31, 12) : at(next.$1, next.$2));
        }
        // The commander comes up behind the last of them.
        for (final c in bot.mine(UnitType.commander)) {
          final rear = [for (final id in fighters(bot)) bot.unit(id)!.position]..sort((a, b) => a.x.compareTo(b.x));
          if (rear.isNotEmpty && rear.first.x > c.position.x + 3) bot.march(c.id, rear.first);
        }
        skirmish(bot);
      },
  'hannibal_06': () => (bot) {
        if (stageOf(bot) != 'ford') {
          // Let them come to the riders' line.
          final horse = group(bot, 'horse');
          if (horse.any((p) => p.x <= 14)) {
            huntArmy(bot, horse, at(10, 9));
          } else {
            stand(bot, at(10, 9));
          }
        } else {
          // Wounded riders fall back and leave the ford to the others.
          final hurt = [for (final u in bot.mine(UnitType.rider)) if (u.currentHealth < u.maxHealth ~/ 2) u.id];
          detached.addAll(hurt);
          for (final id in hurt) {
            bot.march(id, at(16, 10));
          }
          huntArmy(bot, group(bot, 'foot'), at(26, 9));
          if (group(bot, 'foot').length < 3) walk(bot, at(26, 10));
          detached.removeAll(hurt);
        }
      },
  'hannibal_07': () => (bot) {
        final ambush = bot.state.scenario!.objectives!.fired.contains('mago');
        if (!ambush) {
          stand(bot, at(14, 11));
        } else {
          huntAll(bot, at(20, 12));
        }
      },
  'hannibal_08': () => (bot) {
        final stage = stageOf(bot);
        if (stage == 'posts') {
          skirmish(bot);
          for (final id in fighters(bot)) {
            final u = bot.unit(id)!;
            final posts = [at(12, 7), at(22, 7), at(32, 7)]
                .where((p) => bot.state.buildings.any((b) => b.position == p && b.ownerID != bot.me));
            final post = nearest(posts, u.position) ?? at(8, 8);
            bot.march(id, at(post.x, post.y - 1));
            bot.run(Attack(bot.me, id, post));
          }
          skirmish(bot);
        } else if (stage == 'close') {
          walk(bot, at(6, 12));
        } else {
          huntArmy(bot, group(bot, 'column'), at(30, 12));
        }
      },
  'hannibal_09': () => (bot) {
        final lit = bot.state.scenario!.objectives!.fired.contains('torches');
        for (final ox in bot.mine(UnitType.farmer)) {
          bot.march(ox.id, at(20, 16));
        }
        skirmish(bot);
        for (final id in fighters(bot)) {
          final u = bot.unit(id)!;
          if (!lit || bot.state.turn < 8) {
            bot.march(id, at(20, 7));
          } else {
            bot.march(id, u.position.x < 27 ? at(29, 6) : at(34, 8));
          }
        }
        skirmish(bot);
      },
  'hannibal_10': () => (bot) {
        final riders = [for (final u in bot.mine(UnitType.rider)) u.id];
        final others = [for (final id in fighters(bot)) if (!riders.contains(id)) id];
        final horse = group(bot, 'rome.horse');
        final army = horse.length + group(bot, 'rome.legions').length + group(bot, 'rome.bows').length;
        final stage = stageOf(bot);
        for (final c in bot.mine(UnitType.commander)) {
          bot.march(c.id, at(2, 13));
        }
        bot.strike(others);
        // The foot gives way a step at a time; once the legions are deep in the crescent everybody closes on them.
        for (final id in others) {
          final u = bot.unit(id);
          if (u == null) continue;
          final foe = nearestFoe(bot, u.position);
          if (foe == null) continue;
          if (stage == 'hold' || (u.type == UnitType.soldierTroop && stage == 'ring' && bot.mine(UnitType.soldierTroop).length <= 10)) {
            // The centre is what must not be lost: it keeps giving way.
            if (Bot.distance(foe, u.position) <= 3) bot.march(id, at((u.position.x - 2).clamp(2, 44), u.position.y));
          } else if (Bot.distance(foe, u.position) <= 8) {
            bot.march(id, foe);
          }
        }
        bot.strike(others);
        // The riders only shoot at the horse, and at the consul: every other fight costs them.
        if (horse.isNotEmpty || stage == 'destroy') bot.strike(riders);
        for (final id in riders) {
          final u = bot.unit(id);
          if (u == null) continue;
          final north = u.position.y < 14;
          final foe = nearest(horse.where((p) => (p.y < 14) == north), u.position);
          if (foe != null) {
            if (Bot.distance(foe, u.position) <= 9) bot.march(id, foe);
          } else if (u.currentHealth < u.maxHealth ~/ 2) {
            // A wounded rider gets out to the flank: dead ones cannot hold the ring.
            bot.march(id, at(40, north ? 3 : 24));
          } else if (stage == 'destroy') {
            bot.march(id, group(bot, 'rome.consul').firstOrNull ?? nearestFoe(bot, u.position) ?? at(36, 13));
          } else {
            // Round the flank; in behind them once the legions are worn down.
            // Not at once: the riders that set off early ride into the whole army.
            if (bot.state.turn >= 9) bot.march(id, u.position.x < 34 || army > 48 ? at(38, north ? 3 : 24) : at(38, north ? 9 : 17));
          }
        }
        if (horse.isNotEmpty || stage == 'destroy') bot.strike(riders);
      },
};
