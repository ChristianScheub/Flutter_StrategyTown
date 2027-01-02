import 'package:game_core/game_core.dart';

import 'army_tactics.dart' as tactics;
import 'bot.dart';
import 'solutions.dart';
import 'solutions_caesar.dart';
import 'solutions_life.dart';

String _stage(Bot bot) => bot.state.scenario!.objectives!.stage;

/// The army hunts the foe nearest to [from], or marches on [otherwise].
void _hunt(Bot bot, Position from, Position otherwise) => army(bot, nearestFoe(bot, from) ?? otherwise);

/// The army turns on what is near it, else marches on [place]: shooters stop at their range, the others close in.
void _volley(Bot bot, Position place, {int radius = 7}) {
  final men = tactics.fighters(bot);
  bot.strike(men);
  if (men.isEmpty) return;
  final centre = tactics.centreOf([for (final id in men) bot.unit(id)!.position], place);
  final foe = nearestFoe(bot, centre);
  final target = foe != null && Bot.distance(foe, centre) <= radius ? foe : place;
  for (final id in men) {
    final u = bot.unit(id);
    if (u == null) continue;
    final range = u.combatCapability!.attackRange;
    if (range == 1 || Bot.distance(u.position, target) > range) bot.march(id, target);
  }
  bot.strike(tactics.fighters(bot));
}

/// Issus on Hard and above: no waiting and no chasing, the shooters do the work.
void issusOnHard(Bot bot) =>
    _volley(bot, _stage(bot) == 'narrows' ? (member(bot, 'line') ?? at(22, 9)) : at(31, 9), radius: 3);

final Map<String, Policy Function()> alexanderSolutions = {
  'alexander_01': () => (bot) {
        if (_stage(bot) == 'wing') {
          _hunt(bot, at(18, 14), at(22, 14));
        } else {
          army(bot, member(bot, 'band') ?? at(26, 6));
        }
      },
  'alexander_02': () => (bot) {
        final stage = _stage(bot);
        // Deep over the middle ford, after their horse, then all on the camp.
        tactics.army(
            bot,
            stage == 'cross'
                ? at(17, 10)
                : stage == 'horse'
                    ? (tactics.nearest(tactics.group(bot, 'horse'), at(19, 6)) ?? at(19, 6))
                    : at(30, 11));
      },
  'alexander_03': () => (bot) {
        // The army waits in a tight block before the narrows, so that their line has to come through to it, and
        // turns only on what is close; then all on the tent, whose guard comes out to meet it.
        if (_stage(bot) == 'narrows' && bot.state.turn < 3) {
          stand(bot, at(15, 9));
          return;
        }
        final before = tactics.engageRadius;
        tactics.engageRadius = 3;
        tactics.army(bot, _stage(bot) == 'narrows' ? (member(bot, 'line') ?? at(22, 9)) : at(31, 9));
        tactics.engageRadius = before;
      },
  'alexander_04': () {
        var built = 0;
        return (bot) {
          // Their galleys come out to meet whoever sails up, so the harbour builds a fleet that outnumbers them.
          while (built < 6 && bot.built(BuildingType.harbour).any((h) => bot.run(TrainUnit(bot.me, h.id, UnitType.galley)))) {
            built++;
          }
          bot.strike();
          if (_stage(bot) == 'sea') {
            go(bot, member(bot, 'navy') ?? at(22, 7), [for (final u in bot.mine(UnitType.galley)) u.id]);
          } else {
            go(bot, at(28, 12), fighters(bot));
          }
          bot.strike();
        };
      },
  'alexander_05': () => (bot) {
        final stage = _stage(bot);
        army(bot, stage == 'path' ? at(22, 5) : stage == 'gate' ? at(19, 10) : at(31, 10));
      },
  'alexander_06': () => (bot) {
        // Five riders swing far out and stay out of the fight; the rest holds and hits what comes near, then the foot
        // takes the tent.
        bot.strike();
        final riders = [for (final u in bot.mine(UnitType.rider)) u.id];
        final foot = [for (final id in fighters(bot)) if (!riders.contains(id)) id];
        const spot = Position(x: 12, y: 9);
        if (_stage(bot) == 'hold') {
          for (final id in riders.take(5)) {
            bot.march(id, at(20, 2));
          }
          final foe = nearestFoe(bot, spot);
          final goal = foe != null && Bot.distance(foe, spot) <= 7 ? foe : spot;
          for (final id in [...foot, ...riders.skip(5)]) {
            bot.march(id, goal);
          }
        } else {
          for (final id in foot) {
            bot.march(id, at(36, 13));
          }
          for (final id in riders) {
            bot.march(id, spot);
          }
        }
        bot.strike();
      },
  'alexander_07': () => (bot) {
        bot.strike();
        final guns = [for (final u in bot.mine(UnitType.catapult)) u.id];
        final stage = _stage(bot);
        // Their archers come down to the water and shoot back.
        final atWater = bot.state.units.any((u) => u.ownerID != bot.me && u.position.x == 17);
        if (stage == 'guns' || (stage == 'bank' && atWater)) {
          // Guns and archers on one tile of the bank: only one tile over the river is in reach of it, so they fight
          // their archers together. A hurt one steps back. The others meet the riders who go for the guns.
          final shooters = [for (final u in bot.mine(UnitType.archer)) u.id, ...guns];
          for (final id in shooters) {
            final u = bot.unit(id);
            if (u == null) continue;
            bot.march(id, at(u.currentHealth * 2 < u.maxHealth ? 11 : 14, 11));
            bot.strike([id]);
          }
          final raider = nearestFoe(bot, at(12, 10), where: (u) => u.position.x < 15);
          for (final id in fighters(bot)) {
            if (!shooters.contains(id)) bot.march(id, raider ?? at(12, 10));
          }
        } else {
          final foe = nearestFoe(bot, at(14, 14));
          for (final id in fighters(bot)) {
            final near = foe != null && Bot.distance(foe, at(14, 14)) <= 9;
            bot.march(id, guns.contains(id) ? at(11, 10) : (near ? foe : at(13, 17)));
          }
        }
        bot.strike();
      },
  'alexander_08': () => (bot) {
        bot.strike();
        if (_stage(bot) == 'hold') {
          final posts = [at(13, 4), at(13, 12), at(13, 21)];
          final men = fighters(bot);
          for (final (i, id) in men.indexed) {
            final post = posts[i % 3];
            final foe = nearestFoe(bot, post);
            bot.march(id, foe != null && Bot.distance(foe, post) <= 6 ? foe : post);
          }
        } else {
          go(bot, member(bot, 'spit') ?? at(32, 11), fighters(bot));
        }
        bot.strike();
      },
  'alexander_09': () => (bot) {
        // The north fort first, shooters at their range: its garrison comes out to meet the army.
        if (_stage(bot) == 'forts') {
          final first = bot.state.buildings.any((b) => b.position == at(20, 5) && b.ownerID != bot.me);
          _volley(bot, first ? at(20, 5) : at(20, 16));
        } else {
          _volley(bot, at(36, 10));
        }
      },
  'alexander_10': () => (bot) {
        // Over the ford and hold just beyond it, striking only what comes close, until the elephants are broken; then
        // whoever is nearest.
        const spot = Position(x: 23, y: 5);
        final stage = _stage(bot);
        bot.strike();
        for (final id in fighters(bot)) {
          var goal = at(23, 5);
          if (stage == 'surrender') {
            goal = nearestFoe(bot, bot.unit(id)!.position) ?? spot;
          } else if (stage == 'elephants') {
            final foe = nearestFoe(bot, spot);
            if (foe != null && Bot.distance(foe, spot) <= 3) goal = foe;
          }
          bot.march(id, goal);
        }
        bot.strike();
      },
};
