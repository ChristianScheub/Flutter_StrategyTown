import 'package:game_core/game_core.dart';

import 'army_tactics.dart';
import 'bot.dart';
import 'solutions.dart';

/// How a sensible player leads an army with firearms: muskets step only as near as they need to shoot and keep the
/// action for the shot, the shots of a round go together on one foe after the other, nobody walks alone into the reach
/// of the enemy line, and the badly hurt fall back.
class FiringLine {
  FiringLine({this.patience = 1, this.hurt = 35, this.cover = 99, this.standing});

  /// For how many quiet rounds the line waits before the foe's reach, so that he comes into its fire, before it goes in.
  int patience;

  /// Below this share of its health (percent) a man falls back behind the line.
  final int hurt;

  /// How many enemies may reach the place a gun fires from.
  int cover;

  /// The side that never leaves its place (redoubts): only its range counts, not a step before the shot.
  final String? standing;
  int _quiet = 0;

  /// Goes for the nearest of [foes], else for [place]. [men] is the army (left out: all [fighters]).
  void play(Bot bot, Iterable<Position> foes, Position place, {List<String>? men}) {
    final ids = men ?? fighters(bot);
    if (ids.isEmpty) return;
    final centre = centreOf([for (final id in ids) bot.unit(id)!.position], place);
    final target = nearest(foes, centre) ?? place;
    final struck = fire(bot, ids);
    final near = _enemies(bot).where((e) => ids.any((id) => _gap(bot, id, e.position) <= 7)).isNotEmpty;
    _quiet = struck || !near ? 0 : _quiet + 1;
    final press = _quiet > patience;
    _walk(bot, ids, target, press: press);
    fire(bot, ids);
  }

  /// The shots of this round; true when there was one.
  bool fire(Bot bot, List<String> ids) {
    var any = false;
    final done = <String>{};
    while (true) {
      // Who can hit whom, and from where.
      final shots = <String, List<(String, int)>>{};
      for (final id in ids) {
        final u = bot.unit(id);
        if (u == null || done.contains(id) || !u.canAct || _weak(u)) continue;
        final tiles = _stands(bot, u);
        final range = u.combatCapability!.attackRange;
        for (final e in _enemies(bot)) {
          if (!tiles.any((t) => Bot.distance(t, e.position) <= range)) continue;
          (shots[e.id] ??= []).add((id, CombatSystem.attackDamage(bot.state, u, e)));
        }
      }
      if (shots.isEmpty) break;
      String? best;
      var most = -1.0;
      for (final MapEntry(key: foe, value: list) in shots.entries) {
        final e = bot.unit(foe)!;
        final sum = list.fold(0, (a, s) => a + s.$2);
        final share = sum / e.currentHealth;
        // A sure kill comes first, the one that takes the fewest shots before all.
        final worth = share >= 1 ? 1000 - e.currentHealth * list.length / sum : share;
        if (worth > most) {
          most = worth;
          best = foe;
        }
      }
      // The ones with the fewest other targets first.
      final choices = <String, int>{};
      for (final (id, _) in shots.values.expand((l) => l)) {
        choices[id] = (choices[id] ?? 0) + 1;
      }
      final list = shots[best]!..sort((a, b) => choices[a.$1]!.compareTo(choices[b.$1]!));
      for (final (id, _) in list) {
        final e = bot.unit(best!);
        if (e == null) break;
        done.add(id);
        any = _shoot(bot, bot.unit(id)!, e.position) || any;
      }
    }
    return any;
  }

  bool _weak(Unit u) => u.currentHealth * 100 < u.maxHealth * hurt;

  /// Where [u] can stand and still act.
  List<Position> _stands(Bot bot, Unit u) {
    final tiles = [
      u.position,
      if (u.canMove && u.actionsLeft > 1) ...PathFinder.reachable(bot.state, u, u.actionsLeft - 1).keys,
    ];
    return u.type == UnitType.cannon && cover < 99 ? [for (final t in tiles) if (danger(bot, t, standing) <= cover) t] : tiles;
  }

  /// From the safest tile in range, the nearest of these.
  bool _shoot(Bot bot, Unit u, Position foe) {
    final range = u.combatCapability!.attackRange;
    final tiles = [for (final t in _stands(bot, u)) if (Bot.distance(t, foe) <= range) (t, danger(bot, t, standing))]
      ..sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : Bot.distance(a.$1, u.position).compareTo(Bot.distance(b.$1, u.position)));
    for (final (tile, _) in tiles) {
      if (tile != u.position && !bot.run(MoveUnit(bot.me, u.id, tile))) continue;
      return bot.run(Attack(bot.me, u.id, foe));
    }
    return false;
  }

  void _walk(Bot bot, List<String> ids, Position target, {required bool press}) {
    final centre = centreOf([for (final id in ids) if (bot.unit(id) != null) bot.unit(id)!.position], target);
    for (final id in ids) {
      final u = bot.unit(id);
      if (u == null || !u.canMove) continue;
      final here = danger(bot, u.position, standing);
      if (here > 0 && (!press || _weak(u))) {
        final tiles = [(u.position, here), for (final t in PathFinder.reachable(bot.state, u, u.actionsLeft).keys) (t, danger(bot, t, standing))]
          ..sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : Bot.distance(a.$1, target).compareTo(Bot.distance(b.$1, target)));
        if (tiles.first.$1 != u.position) bot.run(MoveUnit(bot.me, id, tiles.first.$1));
        continue;
      }
      if (_weak(u)) continue;
      // Whoever is far ahead waits for the others.
      if (Bot.distance(u.position, target) < Bot.distance(centre, target) - 3) continue;
      if (press) {
        final range = u.combatCapability!.attackRange;
        if (Bot.distance(u.position, target) > range) bot.march(id, target);
        continue;
      }
      var path = PathFinder.path(bot.state, u, target);
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        path ??= PathFinder.path(bot.state, u, at(target.x + dx, target.y + dy));
      }
      if (path == null) continue;
      for (final tile in path.reversed) {
        if (danger(bot, tile, standing) == 0 && bot.run(MoveUnit(bot.me, id, tile))) break;
      }
    }
  }
}

/// The general goes where the fewest enemies reach him, as near to his men as that lets him.
void generalSafe(Bot bot) {
  for (final u in bot.mine(UnitType.commander)) {
    if (!u.canMove) continue;
    final men = centreOf([for (final id in fighters(bot)) bot.unit(id)!.position], u.position);
    final tiles = [u.position, ...PathFinder.reachable(bot.state, u, u.actionsLeft).keys]
        .map((t) => (t, danger(bot, t), Bot.distance(t, men)))
        .toList()
      ..sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$3.compareTo(b.$3));
    if (tiles.first.$1 != u.position) bot.run(MoveUnit(bot.me, u.id, tiles.first.$1));
  }
}

int _gap(Bot bot, String id, Position p) => bot.unit(id) == null ? 999 : Bot.distance(bot.unit(id)!.position, p);

List<Unit> _enemies(Bot bot) => [for (final u in bot.state.units) if (u.isCombatUnit && DiplomacyRules.atWar(bot.state, bot.me, u.ownerID)) u];

/// How many enemies could hit [tile] in their next turn, each with one action kept for the blow.
int danger(Bot bot, Position tile, [String? standing]) {
  var n = 0;
  for (final u in _enemies(bot)) {
    final steps = standing != null && bot.state.scenario!.factionOf[u.ownerID] == standing ? 0 : u.maxActions - 1;
    if (Bot.distance(u.position, tile) <= u.combatCapability!.attackRange + steps) n++;
  }
  for (final b in bot.state.buildings) {
    if ((b.type == BuildingType.defensiveTower || b.type == BuildingType.fortress) &&
        DiplomacyRules.atWar(bot.state, bot.me, b.ownerID) &&
        Bot.distance(b.position, tile) <= 5) {
      n += 2;
    }
  }
  return n;
}
