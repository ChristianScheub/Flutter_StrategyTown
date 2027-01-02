import 'package:game_core/game_core.dart';

import 'airfields.dart';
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
  'varga_01b': () => (bot) {
        // The landing behind the base is announced: the commander gets out of its way, the marines and the
        // helicopters turn on it, and the ships hold off the boats.
        final raid = foes(bot, {'league'}).where((p) => p.x <= 13).toList();
        final commander = bot.mine(UnitType.commander).firstOrNull;
        if (commander != null && bot.state.turn >= 3 && group(bot, 'raid').isNotEmpty) bot.march(commander.id, at(12, 6));
        // Boats far out are not chased: the ships wait and meet them together.
        final boats = [for (final id in group(bot, 'boats')) if (bot.unit(id)!.position.x <= 18) bot.unit(id)!.position];
        sortie(bot, raid.isNotEmpty ? raid : (boats.isNotEmpty ? boats : foes(bot, {'league'})), at(8, 12));
        if (raid.isNotEmpty) {
          hunt(bot, ground(bot), raid);
        } else if (bot.state.turn >= 3 && bot.state.turn < 7 && stageOf(bot) == 'boats') {
          // They wait for the landing where it is announced.
          for (final (i, id) in ground(bot).indexed) {
            bot.march(id, at(2 + i % 2, 8 + i % 8));
          }
          bot.strike();
        } else {
          hunt(bot, ground(bot), [at(11, 11)]);
        }
        boats.sort((a, b) => Bot.distance(a, at(16, 10)).compareTo(Bot.distance(b, at(16, 10))));
        // The last boats are left to a part of the ships, the destroyers go out to meet the submarine.
        final sub = [for (final id in group(bot, 'sub')) bot.unit(id)!.position];
        final out = [for (final id in escorts(bot)) if (bot.unit(id)!.type == UnitType.destroyer && boats.length <= 4 && sub.isNotEmpty) id];
        hunt(bot, out, sub);
        hunt(bot, [for (final id in escorts(bot)) if (!out.contains(id)) id], boats.isNotEmpty ? [boats.first] : (stageOf(bot) == 'sub' ? sub : [at(16, 10)]));
      },
  'varga_02': () => (bot) {
        final troops = ground(bot);
        ferry(bot, troops, load: 8, land: 12);
        final landed = ashore(bot, troops, 12);
        final enemies = foes(bot, stageOf(bot) == 'radar' ? {'garrison'} : {'korr'});
        // Hurt aircraft stay at the front once the engineers have laid the field there.
        sortie(bot, enemies, AirBases.hasBaseAt(bot.state, bot.me, at(16, 11)) ? at(16, 11) : at(4, 12));
        hunt(bot, escorts(bot), enemies);
        hunt(bot, landed, stageOf(bot) == 'radar' ? [...enemies, ...buildingsAt(bot, [(28, 11)])] : enemies);
        for (final id in landed) {
          if (stageOf(bot) == 'radar' && foes(bot, {'garrison'}).isEmpty) bot.march(id, at(28, 11));
        }
      },
  'varga_03': () => (bot) {
        final enemies = foes(bot, {'ridge', 'ford', 'third'});
        // The flak comes first: without it the drones strike at their ease.
        final flak = [for (final u in bot.state.units) if (u.ownerID != bot.me && u.type == UnitType.mobileFlak && u.position.x <= 26) u.position];
        sortie(bot, flak.isNotEmpty ? flak : enemies, at(10, 12));
        final raid = [for (final id in group(bot, 'raid')) bot.unit(id)!.position];
        final home = [
          if (stageOf(bot) == 'breakout')
            for (final id in ground(bot)) if (bot.unit(id)!.type == UnitType.motorizedInfantry) id
        ];
        if (raid.isNotEmpty) {
          hunt(bot, home, raid);
        } else {
          for (final (i, id) in home.indexed) {
            bot.march(id, at(3 + i % 3, 9 + i));
          }
        }
        together(bot, [for (final id in ground(bot)) if (!home.contains(id)) id], {'ridge', 'ford', 'third'}, at(14, 12), bold: true);
      },
  'varga_04': () => (bot) {
        // The ships stay between the supply ships and whatever comes; the missile submarine is hunted once it is in.
        final boomer = [for (final p in foes(bot, {'boomer'})) if (p.x <= 20) p];
        final enemies = [...foes(bot, {'pack', 'boats'}), if (stageOf(bot) == 'missile') ...boomer];
        final near = enemies.where((p) => p.x <= 26).toList();
        sortie(bot, near.isNotEmpty ? near : enemies, at(15, 8));
        hunt(bot, escorts(bot), near.isNotEmpty ? near : [at(12, 8)]);
        hunt(bot, ground(bot), near);
      },
  'varga_05': () => (bot) {
        if (stageOf(bot) == 'check') {
          // One recon drone looks, the others stay on the field, ready for their orders.
          final drone = group(bot, 'eyes').firstWhere((id) => bot.unit(id)!.type == UnitType.reconDrone);
          bot.run(AirScout(bot.me, [drone], at(16, 10)));
          return;
        }
        final launchers = [for (final id in group(bot, 'launchers')) bot.unit(id)!.position];
        final column = foes(bot, {'flank'});
        final near = column.where((p) => p.x <= 14).toList();
        // The aircraft take the launchers one after the other, and the column once it comes close.
        // (first the air defence, so that the bombers are not shot out of the sky)
        final defence = [for (final id in group(bot, 'airdefence')) bot.unit(id)!.position];
        sortie(bot, near.isNotEmpty ? near : (defence.isNotEmpty ? defence : (launchers.isNotEmpty ? launchers : column)), at(10, 12),
            hold: {if (defence.isNotEmpty) UnitType.stealthBomber});
        // The troops wait together in front of the airfield, and march only when the column is beaten.
        final done = bot.state.scenario!.objectives!.fired.contains('flank') && column.isEmpty;
        hunt(bot, ground(bot), near.isNotEmpty ? near : (done ? launchers : [at(11, 11)]));
      },
  'varga_06': () => (bot) {
        final stage = stageOf(bot);
        final enemies = foes(bot, stage == 'relay' ? {'ambush'} : {'brigade'}).where((p) => p.x <= 30).toList();
        sortie(bot, foes(bot, {'jammer', 'brigade'}), at(4, 12));
        // A party comes in from the west for the headquarters: the commander leaves it in time and joins the army.
        final commander = bot.mine(UnitType.commander).firstOrNull;
        if (commander != null && stage == 'post') bot.march(commander.id, at(8, 4));
        if (stage == 'post' && enemies.length > 8) {
          together(bot, ground(bot), {'brigade', 'jammer', 'ambush'}, at(20, 12), bold: true);
        } else {
          hunt(bot, ground(bot), enemies.isNotEmpty ? enemies : (stage == 'relay' ? buildingsAt(bot, [(20, 6)]) : foes(bot, {'jammer', 'brigade'})));
        }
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
          sortie(bot, radar, at(6, 16), only: true);
          hunt(bot, escorts(bot), radar);
          for (final (i, id) in escorts(bot).indexed) {
            if (radar.isNotEmpty) bot.march(id, at(18, radar[i % radar.length].y));
          }
          bot.strike();
        } else if (stage == 'corridor') {
          final navy = foes(bot, {'navy'});
          // Only at these: a siege army that is struck comes out at once.
          sortie(bot, navy.isNotEmpty ? navy : foes(bot, {'battery'}), at(6, 16), only: true);
          hunt(bot, escorts(bot), navy.isNotEmpty ? navy : [at(15, 8)]);
          for (final (i, id) in group(bot, 'people').indexed) {
            bot.march(id, at(9 + i % 5, 2 + i ~/ 5));
          }
        } else {
          final rockets = [for (final id in group(bot, 'rockets')) bot.unit(id)!.position];
          sortie(bot, rockets.isNotEmpty ? rockets : foes(bot, {'siege'}), at(6, 16), only: rockets.isNotEmpty);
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
        if (stage == 'port') {
          // The carrier comes up the coast behind the landing, out of reach of the launchers.
          for (final carrier in bot.mine(UnitType.carrier)) {
            bot.march(carrier.id, at(26, 9));
          }
        }
        // Aircraft go forward to the strip on the middle island, or to the carrier.
        moveUp(bot);
      },
};
