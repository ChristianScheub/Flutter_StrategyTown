import 'package:game_core/game_core.dart';

import 'bot.dart';
import 'solutions.dart';

/// Every fighter of [who] marches on [place] and hits what it reaches.
void go(Bot bot, Position place, [Iterable<String>? who]) =>
    bot.assault(who ?? [for (final u in bot.mine()) if (u.isCombatUnit) u.id], place);

/// The nearest foe of [owners] to [from] (units first, then anything), or null.
Position? nearestFoe(Bot bot, Position from, {bool Function(Unit)? where}) {
  final foes = [
    for (final u in bot.state.units)
      if (u.ownerID != bot.me && DiplomacyRules.atWar(bot.state, bot.me, u.ownerID) && (where?.call(u) ?? true)) u.position
  ]..sort((a, b) => Bot.distance(a, from).compareTo(Bot.distance(b, from)));
  return foes.firstOrNull;
}

/// Every fighter hits the enemy units in reach and leaves walls and houses alone.
void skirmish(Bot bot) {
  for (final u in [...bot.mine()]) {
    if (!u.isCombatUnit) continue;
    for (var shot = 0; shot < 4; shot++) {
      final me = bot.unit(u.id);
      if (me == null) break;
      final near = [for (final o in bot.state.units) if (o.ownerID != bot.me && Bot.distance(o.position, me.position) <= 4) o]
        ..sort((a, b) => a.currentHealth.compareTo(b.currentHealth));
      if (!near.any((o) => bot.run(Attack(bot.me, u.id, o.position)))) break;
    }
  }
}

/// The whole army hunts the foe nearest to its first unit.
void huntTogether(Bot bot) {
  final army = [for (final u in bot.mine()) if (u.isCombatUnit) u];
  if (army.isEmpty) return;
  final foe = nearestFoe(bot, army.first.position);
  if (foe == null) return;
  go(bot, foe);
}

final Map<String, Policy Function()> caesarSolutions = {
  'caesar_11': () => (bot) {
        final carts = bot.mine(UnitType.farmer);
        final army = [for (final u in bot.mine()) if (u.isCombatUnit) u.id];
        bool atFord(Unit u) => u.position.x >= 14 && u.position.y <= 5;
        final blocked = bot.state.units.any((u) => u.ownerID != bot.me && atFord(u));
        Position next(Position p) {
          if (p.y >= 9 && p.x < 16) return at(17, 11);
          if (p.y >= 6 && p.x >= 14) return at(17, 5);
          if (p.x > 13) return at(12, 3);
          return at(6, 3);
        }

        skirmish(bot);
        for (final id in army) {
          final u = bot.unit(id);
          if (u == null) continue;
          final foe = nearestFoe(bot, u.position);
          final goal = foe != null && Bot.distance(foe, u.position) <= 6
              ? foe
              // The ford first; then stay with the carts, a few steps ahead of them.
              : (blocked ? nearestFoe(bot, u.position, where: atFord) : null) ??
                  next(carts.isEmpty ? u.position : carts.first.position);
          bot.march(id, goal);
        }
        // The carts wait at the start until the army has cleared the ford, then follow.
        for (final (i, cart) in carts.indexed) {
          if (blocked) continue;
          bot.march(cart.id, cart.position.x <= 13 && cart.position.y <= 5 ? const [Position(x: 6, y: 2), Position(x: 8, y: 2), Position(x: 6, y: 3), Position(x: 8, y: 3)][i] : next(cart.position));
        }
        skirmish(bot);
      },
  'caesar_12': () => (bot) {
        final riders = [for (final u in bot.mine(UnitType.rider)) u.id];
        final rest = [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.rider) u.id];
        bot.strike();
        // The long way through the southern valley.
        Position next(Position p) => p.x < 15 ? at(16, 19) : (p.x < 27 ? at(28, 18) : at(38, 18));
        // The column stays together: whoever is ahead of its rear quarter waits (own land goes twice as far, so the riders
        // would set out alone).
        final xs = [for (final u in bot.mine()) if (u.isCombatUnit) u.position.x]..sort();
        for (final id in [...riders, ...rest]) {
          final u = bot.unit(id);
          if (u != null && u.position.x <= xs[xs.length ~/ 4] + 2) bot.march(id, next(u.position));
        }
        bot.strike();
      },
  'caesar_13': () => (bot) {
        bot.strike();
        final army = [for (final u in bot.mine()) if (u.isCombatUnit) u.id];
        final foe = nearestFoe(bot, at(7, 10));
        if (bot.state.turn < 3 || foe == null) {
          for (final id in army) {
            bot.march(id, at(10, 8));
          }
        } else {
          go(bot, foe, army);
        }
        bot.strike();
      },
  'caesar_14': () => (bot) {
        bot.strike();
        final boats = [for (final u in bot.mine(UnitType.galley)) u.id];
        for (final harbour in bot.built(BuildingType.harbour)) {
          if (boats.length < 7) bot.run(TrainUnit(bot.me, harbour.id, UnitType.galley));
        }
        if (bot.mine(UnitType.galley).isEmpty) return;
        final lead = bot.mine(UnitType.galley).first.position;
        final foe = nearestFoe(bot, lead);
        go(bot, foe ?? at(20, 4), boats);
      },
  'caesar_15': () => (bot) {
        bot.strike();
        final all = [for (final u in bot.mine()) if (u.isCombatUnit || u.type == UnitType.ram) u.id];
        if (bot.state.scenario!.objectives!.stage == 'back') {
          for (final (i, id) in all.indexed) {
            bot.march(id, at(9, 6 + i % 7));
          }
          return;
        }
        final standing = [
          for (final p in [at(21, 4), at(24, 9), at(20, 14)])
            if (bot.state.buildings.any((b) => b.position == p && b.ownerID != bot.me)) p
        ];
        if (standing.isEmpty) return;
        final foe = nearestFoe(bot, at(18, 9), where: (u) => u.position.x >= 25);
        final band = foe != null && Bot.distance(foe, at(20, 9)) <= 6;
        go(bot, band ? foe : standing.first, all);
      },
  'caesar_16': () => (bot) {
        bot.strike();
        final boats = [for (final u in bot.mine(UnitType.galley)) u.id];
        final men = [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.galley) u.id];
        final ashore = [for (final id in men) if (!bot.state.isEmbarked(id) && bot.unit(id)!.position.x >= 10) id];
        for (final (i, boat) in boats.indexed) {
          final aboard = [...bot.state.cargo[boat] ?? const <String>[]];
          final waiting = [for (final id in men) if (!bot.state.isEmbarked(id) && bot.unit(id)!.position.x <= 6) id];
          if (aboard.length < 3 && waiting.isNotEmpty) {
            bot.march(boat, at(7, 9 + i));
            for (final id in waiting) {
              if (bot.run(Embark(bot.me, id, boat))) continue;
              bot.march(id, at(6, 9 + i));
              bot.run(Embark(bot.me, id, boat));
            }
          }
          if ((bot.state.cargo[boat] ?? const <String>[]).isNotEmpty && (aboard.length >= 3 || waiting.isEmpty)) {
            bot.march(boat, at(11, 4 + i));
            final here = bot.unit(boat)!.position;
            for (final id in [...bot.state.cargo[boat] ?? const <String>[]]) {
              for (final (dx, dy) in const [(1, 0), (1, 1), (1, -1), (0, 1), (0, -1)]) {
                if (bot.run(Disembark(bot.me, id, Position(x: here.x + dx, y: here.y + dy)))) break;
              }
            }
          }
        }
        final boss = bot.mine(UnitType.commander).firstOrNull;
        final allied = bot.state.scenario!.objectives!.fired.contains('envoy');
        for (final id in ashore) {
          bot.march(id, id == boss?.id && !allied ? at(24, 5) : at(23, 15));
        }
        bot.strike();
      },
  'caesar_17': () => (bot) {
        bot.strike();
        final army = [for (final u in bot.mine()) if (u.isCombatUnit) u.id];
        final foe = nearestFoe(bot, at(23, 11));
        for (final id in army) {
          final u = bot.unit(id)!;
          bot.march(id, u.position.x < 18 ? at(20, 15) : (foe ?? at(21, 11)));
        }
        bot.strike();
      },
  'caesar_18': () => (bot) {
        final fields = [at(9, 6), at(23, 6), at(16, 18)];
        final army = [for (final u in bot.mine()) if (u.isCombatUnit) u.id];
        skirmish(bot);
        // Every fighter has its field and stays on it.
        for (final (i, id) in army.indexed) {
          final field = fields[i % 3];
          bot.march(id, Position(x: field.x + (i ~/ 3) % 3 - 1, y: field.y));
        }
        skirmish(bot);
      },
  'caesar_19': () => (bot) {
        bot.strike();
        final army = [for (final u in bot.mine()) if (u.isCombatUnit) u.id];
        if (bot.state.scenario!.objectives!.stage == 'outwork') {
          go(bot, at(22, 10), army);
          return;
        }
        for (final (i, id) in army.indexed) {
          final u = bot.unit(id)!;
          // Out by the southern way, then round to the camp.
          final target = u.position.x > 14 && u.position.y < 18 && u.position.x < 30
              ? (u.position.y < 16 ? at(25, 17) : at(25, 20))
              : (u.position.y > 17 && u.position.x > 9 ? at(9, 20) : at(3 + i % 5, 9 + i ~/ 5));
          bot.march(id, target);
        }
        bot.strike();
      },
  'caesar_05': () => alesiaPolicy,
};

/// Alesia: close the two gaps, train legions in the ring town, fight together at whatever comes near the rings, and
/// when the relief army has broken meet the last sally and then take the town with everybody.
void alesiaPolicy(Bot bot) {
  final architects = bot.mine(UnitType.architect);
  for (final (i, gap) in [at(29, 11), at(29, 18)].indexed) {
    if (bot.state.buildings.any((b) => b.position == gap) || architects.isEmpty) continue;
    final architect = architects[i % architects.length];
    bot.march(architect.id, gap);
    if (bot.unit(architect.id)?.position == gap) bot.run(BuildWithUnit(bot.me, architect.id, BuildingType.wall));
  }
  final stage = bot.state.scenario!.objectives!.stage;
  bot.train(UnitType.legionary);
  bot.strike();
  final army = [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u.id];
  final Position goal;
  if (stage == 'town') {
    // First what Vercingetorix leads out, where it comes nearest to the ring town; then the town itself.
    goal = nearestFoe(bot, at(20, 15), where: (f) => f.position.x < 38) ?? at(36, 14);
  } else {
    // What has got through, or stands at the outer ring.
    final near = nearestFoe(bot, at(16, 14), where: (f) => f.position.x >= 7 && f.position.x < 29 && f.position.y >= 4 && f.position.y <= 25);
    goal = near ?? at(14, 14);
  }
  for (final id in army) {
    bot.march(id, goal);
  }
  bot.strike();
}

/// Alesia for all three stars: the field army meets the relief outside its walls and presses round the north towards
/// the general, the men at home hold the town's sally off the inner wall, and in the last act each goes for whoever
/// comes nearest before the town is taken.
void alesiaBoldPolicy(Bot bot) {
  final architects = bot.mine(UnitType.architect);
  for (final (i, gap) in [at(29, 11), at(29, 18)].indexed) {
    if (bot.state.buildings.any((b) => b.position == gap) || architects.isEmpty) continue;
    final architect = architects[i % architects.length];
    bot.march(architect.id, gap);
    if (bot.unit(architect.id)?.position == gap) bot.run(BuildWithUnit(bot.me, architect.id, BuildingType.wall));
  }
  final progress = bot.state.scenario!.objectives!;
  final generals = progress.tags['relief.general']!;
  final general = bot.state.units.where((u) => generals.contains(u.id)).firstOrNull?.position;
  bot.train(UnitType.legionary);
  bot.strike();
  var post = 0;
  for (final u in [...bot.mine()]) {
    if (!u.isCombatUnit || u.type == UnitType.commander || bot.unit(u.id) == null) continue;
    final Position goal;
    if (progress.stage == 'town') {
      goal = nearestFoe(bot, u.position, where: (f) => f.position.x < 33) ?? at(36, 14);
    } else if (u.position.x > 18) {
      goal = nearestFoe(bot, u.position, where: (f) => f.position.x >= 29 && f.position.x <= 33) ??
          at(30, const [11, 18, 17, 12, 10, 19][post++ % 6]);
    } else {
      final near = nearestFoe(bot, u.position, where: (f) => f.position.x < 29 && Bot.distance(f.position, u.position) <= 3);
      final onward = bot.state.turn >= 3 && general != null;
      goal = near ?? (onward ? (u.position.x > 7 ? at(7, 9) : general) : at(8, 14));
    }
    bot.march(u.id, goal);
  }
  bot.strike();
}
