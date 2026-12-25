import 'package:game_core/game_core.dart';

import 'bot.dart';
import 'solutions_ww1.dart';
import 'solutions_ww2.dart';

/// Ships without the cargo vessels and the unarmed boats.
List<String> escorts(Bot bot) => [for (final id in ships(bot)) if (!group(bot, 'boat').contains(id)) id];

/// Ground fighters and ships hunt the sides' units; aircraft fly sorties from [base].
void battle(Bot bot, Set<String> sides, Position base, {List<(int, int)> otherwise = const [], int reach = 99}) {
  final enemies = foes(bot, sides);
  sortie(bot, enemies, base);
  final near = enemies.where((p) => p.x <= reach).toList();
  final targets = near.isNotEmpty ? near : [for (final (x, y) in otherwise) at(x, y)];
  hunt(bot, escorts(bot), targets);
  hunt(bot, ground(bot), targets);
}

/// The test players of chapter 10.
final Map<String, void Function(Bot bot) Function()> modernSolutions = {
  'varga_01': () => (bot) {
        // The submarine out at sea is left alone until it shows itself.
        if (stageOf(bot) == 'boats') {
          final boats = [for (final id in group(bot, 'boats')) bot.unit(id)!.position];
          sortie(bot, boats, at(4, 12));
          // The ships stay together and take one boat after the other.
          boats.sort((a, b) => Bot.distance(a, at(12, 10)).compareTo(Bot.distance(b, at(12, 10))));
          hunt(bot, escorts(bot), boats.isNotEmpty ? [boats.first] : [at(12, 10)]);
          hunt(bot, ground(bot), boats);
        } else {
          battle(bot, {'league'}, at(4, 12), otherwise: [(12, 10)]);
        }
      },
  'varga_02': () => (bot) {
        final troops = ground(bot);
        ferry(bot, troops, load: 8, land: 12);
        final landed = ashore(bot, troops, 12);
        final enemies = foes(bot, stageOf(bot) == 'radar' ? {'garrison'} : {'korr'});
        sortie(bot, enemies, at(4, 12));
        hunt(bot, escorts(bot), enemies);
        hunt(bot, landed, stageOf(bot) == 'radar' ? [...enemies, ...buildingsAt(bot, [(28, 11)])] : enemies);
        for (final id in landed) {
          if (stageOf(bot) == 'radar' && foes(bot, {'garrison'}).isEmpty) bot.march(id, at(28, 11));
        }
      },
  'varga_03': () => (bot) {
        battle(bot, {'ridge', 'ford', 'third'}, at(7, 14), reach: 26, otherwise: [(16, 4), (16, 20)]);
        guardHome(bot, ground(bot));
      },
  'varga_04': () => (bot) {
        // The ships stay between the supply ships and whatever comes; the missile submarine is hunted once it is in.
        final boomer = [for (final p in foes(bot, {'boomer'})) if (p.x <= 20) p];
        final enemies = [...foes(bot, {'pack', 'boats'}), if (stageOf(bot) == 'missile') ...boomer];
        final near = enemies.where((p) => p.x <= 22).toList();
        sortie(bot, near.isNotEmpty ? near : enemies, at(2, 8));
        hunt(bot, escorts(bot), near.isNotEmpty ? near : [at(10, 11)]);
        hunt(bot, ground(bot), near);
      },
  'varga_05': () => (bot) {
        if (stageOf(bot) == 'check') {
          for (final id in group(bot, 'eyes')) {
            bot.march(id, at(16, 9));
          }
          return;
        }
        final launchers = [for (final id in group(bot, 'launchers')) bot.unit(id)!.position];
        final column = foes(bot, {'flank'});
        final near = column.where((p) => p.x <= 14).toList();
        // The aircraft take the launchers one after the other, and the column once it comes close.
        sortie(bot, near.isNotEmpty ? near : (launchers.isNotEmpty ? launchers : column), at(6, 12));
        // The troops wait together by the airfield, and march only when the column is beaten.
        final done = bot.state.scenario!.objectives!.fired.contains('flank') && column.isEmpty;
        hunt(bot, ground(bot), near.isNotEmpty ? near : (done ? launchers : [at(7, 11)]));
      },
  'varga_06': () => (bot) {
        final stage = stageOf(bot);
        final enemies = foes(bot, stage == 'relay' ? {'ambush'} : {'brigade'}).where((p) => p.x <= 30).toList();
        sortie(bot, foes(bot, {'jammer', 'brigade'}), at(4, 12));
        hunt(bot, ground(bot), enemies.isNotEmpty ? enemies : (stage == 'relay' ? buildingsAt(bot, [(20, 6)]) : foes(bot, {'jammer', 'brigade'})));
      },
  'varga_07': () => (bot) {
        final batteries = [for (final g in ['north', 'south']) for (final id in group(bot, g)) bot.unit(id)!.position];
        final boats = foes(bot, {'boats', 'second'});
        sortie(bot, batteries.isNotEmpty ? batteries : boats, at(6, group(bot, 'north').isNotEmpty ? 3 : 20));
        hunt(bot, escorts(bot), boats.isNotEmpty ? boats : [at(20, 12)]);
        if (stageOf(bot) == 'ships') {
          for (final id in group(bot, 'supply')) {
            bot.march(id, at(32, 12));
          }
        }
      },
  'varga_08': () => (bot) {
        final workers = group(bot, 'workers');
        final enemies = foes(bot, {'screen', 'pursuit'});
        sortie(bot, enemies, at(8, 12));
        if (stageOf(bot) == 'compound') {
          hunt(bot, ground(bot), [...foes(bot, {'screen'}), ...buildingsAt(bot, [(28, 11)])]);
          final commander = bot.mine(UnitType.commander).firstOrNull;
          if (commander != null) bot.march(commander.id, at(4, 12));
        } else {
          for (final (i, id) in workers.indexed) {
            bot.march(id, at(3, 9 + i));
          }
          final near = enemies.where((p) => workers.any((w) => bot.unit(w) != null && Bot.distance(p, bot.unit(w)!.position) <= 5)).toList();
          hunt(bot, ground(bot), near.isNotEmpty ? near : [at(6, 12)]);
        }
      },
  'varga_09': () => (bot) {
        bot.train(UnitType.stealthFighter);
        for (final b in bot.built(BuildingType.airfield)) {
          bot.run(TrainUnit(bot.me, b.id, UnitType.stealthFighter));
        }
        final near = foes(bot, {'landing', 'militia', 'fleet'}).where((p) => p.x <= 20).toList();
        final commander = bot.mine(UnitType.commander).firstOrNull;
        if (commander != null) bot.march(commander.id, at(5, 11));
        sortie(bot, near.isNotEmpty ? near : foes(bot, {'base'}), at(8, 12));
        final troops = ground(bot);
        if (stageOf(bot) == 'strike' && near.isEmpty) {
          ferry(bot, troops, load: 12, land: 25);
          final landed = ashore(bot, troops, 24);
          hunt(bot, landed, [...foes(bot, {'base'}), at(25, 12)]);
          hunt(bot, escorts(bot), [at(23, 12)]);
        } else {
          hunt(bot, escorts(bot), near.isNotEmpty ? near : [at(15, 12)]);
          hunt(bot, troops, near.isNotEmpty ? near : [at(10, 12)]);
        }
      },
  'varga_10': () => (bot) {
        final stage = stageOf(bot);
        final commander = bot.mine(UnitType.commander).firstOrNull;
        if (stage == 'blind') {
          final radar = [for (final id in group(bot, 'radar')) bot.unit(id)!.position];
          sortie(bot, radar, at(6, 16));
          hunt(bot, escorts(bot), radar);
          for (final (i, id) in escorts(bot).indexed) {
            if (radar.isNotEmpty) bot.march(id, at(18, radar[i % radar.length].y));
          }
          bot.strike();
        } else if (stage == 'corridor') {
          final navy = foes(bot, {'navy'});
          sortie(bot, navy.isNotEmpty ? navy : foes(bot, {'battery'}), at(6, 16));
          hunt(bot, escorts(bot), navy.isNotEmpty ? navy : [at(15, 8)]);
          for (final (i, id) in group(bot, 'people').indexed) {
            bot.march(id, at(9 + i % 5, 2 + i ~/ 5));
          }
        } else {
          final rockets = [for (final id in group(bot, 'rockets')) bot.unit(id)!.position];
          sortie(bot, rockets.isNotEmpty ? rockets : foes(bot, {'siege'}), at(6, 16));
          final troops = ground(bot);
          ferry(bot, troops, load: 8, land: 28);
          final landed = ashore(bot, troops, 27);
          if (commander != null && commander.position.x > 27) landed.add(commander.id);
          final enemies = foes(bot, {'siege'}).where((p) => p.x <= 36).toList();
          hunt(bot, landed, [...rockets, ...enemies]);
          for (final id in landed) {
            if (rockets.isEmpty) bot.march(id, at(34, 10 + landed.indexOf(id) % 6));
          }
          hunt(bot, escorts(bot), foes(bot, {'navy'}));
        }
      },
};
