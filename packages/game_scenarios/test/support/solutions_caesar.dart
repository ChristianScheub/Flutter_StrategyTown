import 'package:game_core/game_core.dart';

import 'bot.dart';
import 'solutions.dart';
import 'solutions_life.dart';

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
  ...lifeSolutions,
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
