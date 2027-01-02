import 'package:game_core/game_core.dart';

import 'bot.dart';
import 'solutions.dart';
import 'solutions_caesar.dart';

List<String> fighters(Bot bot, {bool ships = false}) =>
    [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander && (ships || u.type != UnitType.galley)) u.id];

/// The whole army marches on [place], fighting on the way.
void army(Bot bot, Position place) {
  bot.strike();
  go(bot, place, fighters(bot));
  bot.strike();
}

/// Holds together at [place] and hits what comes into reach.
void stand(Bot bot, Position place) {
  bot.strike();
  for (final id in fighters(bot)) {
    bot.march(id, place);
  }
  bot.strike();
}

/// The nearest of [side]'s group [tag] that is still alive.
Position? member(Bot bot, String tag) {
  final ids = bot.state.scenario!.objectives!.tags[tag] ?? const <String>[];
  return bot.state.units.where((u) => ids.contains(u.id)).map((u) => u.position).firstOrNull;
}

/// Carries the land fighters over the water: fills the galleys on the shore at [load], sails to [sail], steps off.
void ferry(Bot bot, Position load, Position shore, Position sail, bool Function(Unit) ashore) {
  final boats = [for (final u in bot.mine(UnitType.galley)) u.id];
  final men = [for (final id in fighters(bot)) if (!ashore(bot.unit(id)!)) id];
  for (final (i, boat) in boats.indexed) {
    final waiting = [for (final id in men) if (!bot.state.isEmbarked(id)) id];
    final aboard = bot.state.cargo[boat] ?? const <String>[];
    if (aboard.length < 3 && waiting.isNotEmpty) {
      bot.march(boat, Position(x: load.x, y: load.y + i));
      for (final id in waiting) {
        if (bot.run(Embark(bot.me, id, boat))) continue;
        bot.march(id, shore);
        bot.run(Embark(bot.me, id, boat));
      }
    }
    final full = (bot.state.cargo[boat] ?? const <String>[]).length;
    if (full > 0 && (full >= 3 || [for (final id in men) if (!bot.state.isEmbarked(id)) id].isEmpty)) {
      bot.march(boat, Position(x: sail.x, y: sail.y + i));
      final here = bot.unit(boat)!.position;
      for (final id in [...bot.state.cargo[boat] ?? const <String>[]]) {
        for (final (dx, dy) in const [(1, 0), (1, 1), (1, -1), (0, -1), (-1, -1), (0, 1)]) {
          if (bot.run(Disembark(bot.me, id, Position(x: here.x + dx, y: here.y + dy)))) break;
        }
      }
    }
  }
}

final Map<String, Policy Function()> lifeSolutions = {
  'caesar_01': () => (bot) {
        bot.strike();
        final stage = bot.state.scenario!.objectives!.stage;
        final men = fighters(bot);
        if (stage == 'ships') {
          final fired = bot.state.scenario!.objectives!.fired;
          if (men.isNotEmpty) {
            if (!fired.contains('first')) bot.march(men[0], at(11, 4));
            if (!fired.contains('second') && men.length > 1) bot.march(men[1], at(11, 20));
          }
          return;
        }
        final boats = [for (final u in bot.mine(UnitType.galley)) u.id];
        if (stage == 'squadron') {
          go(bot, member(bot, 'squadron') ?? at(24, 12), boats);
          return;
        }
        // Raiders are announced: nobody is put to sea before they are sunk.
        final objectives = bot.state.scenario!.objectives!;
        final raid = member(bot, 'raid');
        if (!objectives.fired.contains('raid') || raid != null) {
          go(bot, raid ?? at(18, 12), boats);
          bot.strike();
          return;
        }
        ferry(bot, at(14, 10), at(13, 10), at(26, 10), (u) => u.position.x >= 27 && !bot.state.isEmbarked(u.id));
        final ashore = [for (final id in men) if (!bot.state.isEmbarked(id) && bot.unit(id)!.position.x >= 27) id];
        go(bot, at(32, 12), ashore);
        bot.strike();
      },
  'caesar_02': () => (bot) {
        final stage = bot.state.scenario!.objectives!.stage;
        if (stage == 'camp') {
          army(bot, at(36, 9));
        } else {
          // Holds just south of the fort and meets whatever comes near.
          final foe = nearestFoe(bot, at(16, 12));
          if (foe != null && Bot.distance(foe, at(16, 12)) <= 7) {
            army(bot, foe);
          } else {
            stand(bot, at(16, 12));
          }
        }
      },
  'caesar_03': () => (bot) {
        bot.strike();
        final stage = bot.state.scenario!.objectives!.stage;
        final all = fighters(bot);
        ferry(bot, at(13, 21), at(13, 22), at(11, 14), (u) => u.position.y <= 13 && !bot.state.isEmbarked(u.id));
        final ashore = [for (final id in all) if (!bot.state.isEmbarked(id) && bot.unit(id)!.position.y <= 13) id];
        if (stage == 'fort') {
          go(bot, at(24, 3), ashore);
        } else {
          final foe = nearestFoe(bot, at(12, 11));
          final strong = ashore.length >= 12;
          for (final id in ashore) {
            final near = foe != null && Bot.distance(foe, at(12, 11)) <= (strong ? 12 : 4);
            bot.march(id, near ? foe : at(12, 11));
          }
        }
        bot.strike();
      },
  'caesar_06': () => (bot) {
        final stage = bot.state.scenario!.objectives!.stage;
        army(bot, stage == 'ariminum' ? at(14, 10) : stage == 'corfinium' ? at(26, 13) : at(39, 10));
      },
  'caesar_07': () => (bot) {
        // Legionaries to the watch tower, the others wait beside them for the riders; then whoever is nearest, then the
        // camp.
        final stage = bot.state.scenario!.objectives!.stage;
        bot.strike();
        for (final id in fighters(bot)) {
          final unit = bot.unit(id)!;
          var goal = at(16, 20);
          if (stage == 'camp') {
            goal = at(35, 12);
          } else if (stage == 'wing' && unit.type == UnitType.legionary) {
            goal = at(10, 20);
          } else if (stage != 'wing' && bot.state.turn > 14) {
            goal = nearestFoe(bot, unit.position) ?? at(35, 12);
          }
          bot.march(id, goal);
        }
        bot.strike();
      },
  'caesar_08': () => (bot) {
        bot.strike();
        final boats = [for (final u in bot.mine(UnitType.galley)) u.id];
        final stage = bot.state.scenario!.objectives!.stage;
        if (stage == 'sea') go(bot, member(bot, 'fleet') ?? at(16, 4), boats);
        final men = fighters(bot);
        if (stage == 'light') {
          go(bot, at(22, 4), men.take(8).toList());
          go(bot, at(22, 4), boats);
        } else {
          final foe = nearestFoe(bot, at(10, 13), where: (u) => u.position.y > 8);
          if (foe != null && Bot.distance(foe, at(10, 13)) <= 7) {
            go(bot, foe, men);
          } else {
            for (final id in men) {
              bot.march(id, at(11, 12));
            }
          }
        }
        bot.strike();
      },
  'caesar_09': () => (bot) {
        final stage = bot.state.scenario!.objectives!.stage;
        final elephant = member(bot, 'elephants');
        army(bot, stage == 'camp' ? at(33, 12) : (elephant ?? at(22, 7)));
      },
  'caesar_10': () => (bot) {
        // Holds at the lower ford until Bogud is in the camp, then goes for whoever stands nearest the middle.
        final o = bot.state.scenario!.objectives!;
        bot.strike();
        var goal = at(24, 20);
        if (o.stage == 'camp') {
          goal = at(40, 15);
        } else if (o.fired.contains('bogud') && bot.state.turn > 14) {
          final foe = nearestFoe(bot, at(22, 15));
          if (foe != null) goal = foe;
        }
        for (final id in fighters(bot)) {
          bot.march(id, goal);
        }
        bot.strike();
      },
};
