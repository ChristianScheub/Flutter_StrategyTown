import 'package:game_core/game_core.dart';

import 'army_tactics.dart';
import 'bot.dart';
import 'solutions.dart';
import 'solutions_caesar.dart';

final Map<String, Policy Function()> genghisSolutions = {
  'genghis_01': () => (bot) {
        if (bot.state.scenario!.objectives!.stage == 'camp') {
          huntArmy(bot, group(bot, 'camp'), at(24, 4));
          return;
        }
        bot.strike();
        for (final cart in bot.mine(UnitType.farmer)) {
          bot.march(cart.id, at(5, 15));
        }
        final cart = bot.mine(UnitType.farmer).firstOrNull?.position ?? at(5, 15);
        huntArmy(bot, group(bot, 'hunt').where((p) => Bot.distance(p, cart) < 8).toList(), cart);
      },
  'genghis_02': () => (bot) {
        bot.strike();
        final all = [for (final u in bot.mine()) u.id];
        for (final (i, id) in all.indexed) {
          final u = bot.unit(id);
          if (u == null || u.position.x >= 35) continue;
          bot.march(id, u.position.x >= 30 ? at(36 + i % 3, 7 + i % 5) : at(31, 9));
        }
        bot.strike();
      },
  'genghis_03': () => (bot) {
        final stage = bot.state.scenario!.objectives!.stage;
        if (stage == 'army') {
          huntArmy(bot, group(bot, 'army'), at(26, 10));
        } else {
          huntArmy(bot, [...group(bot, 'band'), ...group(bot, 'tents')], at(36, 10));
        }
      },
  'genghis_04': () => (bot) => huntArmy(bot, group(bot, 'guard'), at(35, 8)),
  'genghis_05': () => (bot) {
        // Meet the Naimans well forward in the plain, as one body; then hunt them down.
        if (bot.state.turn < 8) {
          army(bot, at(17, 12));
        } else {
          huntArmy(bot, [...group(bot, 'naiman'), ...group(bot, 'guard'), ...group(bot, 'tayang')], at(24, 11));
        }
      },
  'genghis_06': () => (bot) {
        final home = at(6, 10);
        final all = [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u.id];
        for (final type in [UnitType.knight, UnitType.knight, UnitType.archer]) {
          if (all.length < 28) bot.train(type);
        }
        // Six knights and archers stay at home; the rest goes to the walls.
        final guard = [...bot.mine(UnitType.knight).take(2), ...bot.mine(UnitType.archer).take(4)].map((u) => u.id).toSet();
        bot.strike(guard);
        final relief = group(bot, 'relief');
        for (final id in guard) {
          final foe = nearest(relief, home);
          bot.march(id, foe != null && Bot.distance(foe, home) < 9 ? foe : home);
        }
        bot.strike(guard);
        if (bot.state.turn < 4) return;
        for (final id in all.where((id) => !guard.contains(id))) {
          final u = bot.unit(id);
          if (u == null) continue;
          final foe = nearest(relief, u.position);
          if (foe != null && Bot.distance(foe, home) < 9 && Bot.distance(u.position, home) < 14) {
            bot.strike([id]);
            bot.march(id, foe);
            continue;
          }
          // The engines come forward only for the last wall and the keep, once the relief is beaten.
          if (u.type == UnitType.catapult && (relief.isNotEmpty || bot.state.turn < 14)) continue;
          final walls = [
            for (final b in bot.state.buildings)
              if (b.ownerID != bot.me && b.position.y >= 9 && b.position.y <= 11 && (b.position.x == 27 || b.position.x == 30 || b.position.x == 33))
                b.position,
          ]..sort((a, b) => a.x.compareTo(b.x));
          final goal = walls.firstOrNull ?? at(33, 10);
          bot.march(id, at(goal.x - (u.type == UnitType.catapult || u.type == UnitType.archer ? 3 : 1), goal.y));
          if (!bot.run(Attack(bot.me, id, goal))) bot.strike([id]);
        }
      },
  'genghis_07': () => (bot) => huntArmy(bot, [...group(bot, 'centre'), ...group(bot, 'general'), ...group(bot, 'guard')], at(24, 12)),
  'genghis_08': () => (bot) {
        // Riders and knights chase the carts and leave the walls alone.
        skirmish(bot);
        final carts = [...group(bot, 'grain1'), ...group(bot, 'grain2'), ...group(bot, 'grain3')];
        for (final id in fighters(bot)) {
          final u = bot.unit(id);
          if (u == null) continue;
          final goal = nearest(carts, u.position) ?? nearest(group(bot, 'jin'), u.position);
          if (goal != null) bot.march(id, goal);
        }
        skirmish(bot);
      },
  'genghis_09': () => (bot) {
        final stage = bot.state.scenario!.objectives!.stage;
        final fired = bot.state.scenario!.objectives!.fired;
        if (stage == 'sally') {
          // The catapults stay well behind: the elephants would run them down.
          for (final u in bot.mine(UnitType.catapult)) {
            detached.add(u.id);
            bot.march(u.id, at(17, 11));
            bot.strike([u.id]);
          }
          if (!fired.contains('lure')) {
            army(bot, at(23, 11));
          } else {
            huntArmy(bot, group(bot, 'elephants'), at(20, 11));
          }
          detached.clear();
          return;
        }
        final enemies = [...group(bot, 'gate'), ...group(bot, 'sally'), ...group(bot, 'city')];
        final near = enemies.where((p) => p.x < 30).toList();
        huntArmy(bot, near.isNotEmpty ? near : [at(34, 11)], at(34, 11));
      },
  'genghis_10': () => indusPolicy,
};

/// The Indus: draw up at the tree and the rocks, meet the charge with the whole army, send riders round by the path,
/// then go for the nearest enemy and the general.
void indusPolicy(Bot bot) {
  final stage = bot.state.scenario!.objectives!.stage;
  skirmish(bot);
  final men = fighters(bot);
  final enemies = [for (final u in bot.state.units) if (DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position];
  for (final (i, id) in men.indexed) {
    final u = bot.unit(id);
    if (u == null) continue;
    final Position goal;
    if (stage == 'lineup') {
      goal = i.isEven ? at(15, 10) : at(15, 22);
    } else if (stage == 'charge') {
      final near = nearest(enemies, at(16, 16));
      goal = near != null && Bot.distance(near, at(16, 16)) < 10 ? near : at(17, 16);
    } else {
      final home = nearest(group(bot, 'late'), at(5, 14));
      final back = home != null && i % 4 == 0;
      goal = back ? home : (nearest(enemies, u.position) ?? at(37, 15));
    }
    if (u.type == UnitType.archer && Bot.distance(u.position, goal) <= 3 && stage != 'lineup') continue;
    bot.march(id, goal);
  }
  skirmish(bot);
}

var _flank = <String>{};

/// The Indus for all three stars: the archers hold in one body while the charge spends itself, riders only finish what
/// is hurt, and in the last act the line goes forward together while a few fast riders make for the river bank.
void indusBoldPolicy(Bot bot) {
  // The eight riders of the first round take the mountain path to the river and stay on that errand.
  final flank = bot.state.turn == 1 ? {for (final u in bot.mine(UnitType.rider).take(8)) u.id} : _flank;
  _flank = flank;
  final stage = bot.state.scenario!.objectives!.stage;
  skirmish(bot);
  final men = fighters(bot);
  final enemies = [for (final u in bot.state.units) if (DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u.position];
  for (final (i, id) in men.indexed) {
    final u = bot.unit(id);
    if (u == null) continue;
    final archer = u.type == UnitType.archer;
    final Position goal;
    // Eight riders take the mountain path to the river, from the start.
    if (flank.contains(id)) {
      bot.march(id, u.position.x < 13 && u.position.y > 3 ? at(12, 3) : (u.position.x < 36 ? at(36, 3) : at(38, 3)));
      continue;
    }
    if (stage == 'lineup') {
      goal = i.isEven ? at(15, 10) : at(15, 22);
    } else if (stage == 'charge') {
      final near = nearest(enemies, at(16, 16));
      goal = near != null && Bot.distance(near, at(16, 16)) < (archer ? 8 : 5) ? near : at(archer ? 15 : 17, 16);
    } else {
      final home = nearest(group(bot, 'late'), u.position);
      goal = home != null && Bot.distance(home, u.position) < 8 ? home : (nearest(enemies, at(30, 16)) ?? at(37, 15));
    }
    if (archer && stage != 'lineup' && Bot.distance(u.position, goal) <= 3) continue;
    bot.march(id, goal);
  }
  skirmish(bot);
}
