import 'package:game_core/game_core.dart';

import 'bot.dart';
import 'solutions_ww1.dart';

/// Aircraft of the player strike what they can, fly towards the nearest of [targets] as far as the fuel carries them
/// and strike again, then fly home to [base].
void sortie(Bot bot, Iterable<Position> targets, Position base) {
  for (final plane in [for (final u in bot.mine()) if (u.isAir && u.isCombatUnit) u]) {
    bot.strike([plane.id]);
    final at = bot.unit(plane.id);
    if (at == null || !at.canAct) continue;
    Position? best;
    for (final t in targets) {
      if (Bot.distance(t, base) <= at.spec.fuel + 2 && (best == null || Bot.distance(t, at.position) < Bot.distance(best, at.position))) best = t;
    }
    if (best != null && at.currentHealth > at.maxHealth ~/ 2) {
      bot.march(plane.id, best);
      bot.strike([plane.id]);
    }
    bot.march(plane.id, base);
  }
}

/// The fighters that are neither aircraft nor ships.
List<String> ground(Bot bot) => [for (final id in fighters(bot)) if (!bot.unit(id)!.isAir && !bot.unit(id)!.isNaval) id];

List<String> ships(Bot bot) => [for (final id in fighters(bot)) if (bot.unit(id)!.isNaval) id];

List<Position> buildingsAt(Bot bot, List<(int, int)> places) =>
    [for (final (x, y) in places) if (bot.state.buildings.any((b) => b.position == at(x, y) && b.ownerID != bot.me)) at(x, y)];

/// Ships of the group [tag] take the waiting [passengers] from the near shore (water column [load]) to the far one
/// (column [land]) and put them ashore there.
void ferry(Bot bot, List<String> passengers, {required int load, required int land, String tag = 'boat'}) {
  Set<String> aboard() => {for (final ids in bot.state.cargo.values) ...ids};
  for (final boatId in group(bot, tag)) {
    var boat = bot.unit(boatId)!;
    final carried = [...?bot.state.cargo[boatId]];
    if (carried.isNotEmpty && boat.position.x >= land - 1) {
      for (final id in carried) {
        for (final (dx, dy) in const [(1, 0), (1, 1), (1, -1), (0, 1), (0, -1)]) {
          if (bot.run(Disembark(bot.me, id, Position(x: boat.position.x + dx, y: boat.position.y + dy)))) break;
        }
      }
    }
    final waiting = [for (final id in passengers) if (bot.unit(id) != null && !aboard().contains(id) && bot.unit(id)!.position.x < load) id];
    boat = bot.unit(boatId)!;
    for (final id in waiting) {
      if (boat.position.x <= load) bot.run(Embark(bot.me, id, boatId));
    }
    final full = (bot.state.cargo[boatId]?.length ?? 0);
    final goHome = full == 0 && waiting.isNotEmpty;
    final onward = full > 0 && (full >= UnitSpecs.of(boat.type).capacity || waiting.isEmpty || boat.position.x > load);
    for (var dy = 0; dy < 8 && (goHome || onward); dy++) {
      final y = (boat.position.y + (dy.isEven ? dy ~/ 2 : -(dy ~/ 2 + 1)));
      if (y < 1 || y > 26) continue;
      final to = Position(x: goHome ? load : land, y: y);
      final before = bot.unit(boatId)!.position;
      bot.march(boatId, to);
      if (bot.unit(boatId)!.position != before) break;
    }
  }
  // Those still ashore walk to the nearest ship with room.
  for (final id in passengers) {
    final u = bot.unit(id);
    if (u == null || aboard().contains(id) || u.position.x >= load) continue;
    final boats = [for (final b in group(bot, tag)) if ((bot.state.cargo[b]?.length ?? 0) < UnitSpecs.of(bot.unit(b)!.type).capacity) bot.unit(b)!.position]
      ..sort((a, b) => Bot.distance(a, u.position).compareTo(Bot.distance(b, u.position)));
    if (boats.isNotEmpty) bot.march(id, Position(x: load - 1, y: boats.first.y));
    for (final b in group(bot, tag)) {
      if (bot.run(Embark(bot.me, id, b))) break;
    }
  }
}

/// The troops of [ids] that have reached the far shore (east of [shore]).
List<String> ashore(Bot bot, List<String> ids, int shore) {
  final aboard = {for (final c in bot.state.cargo.values) ...c};
  return [for (final id in ids) if (bot.unit(id) != null && !aboard.contains(id) && bot.unit(id)!.position.x > shore) id];
}

/// Hunts with those of [ids] that are fit; the hurt (less than [share] of their health) only shoot and fall back to [rear].
void wary(Bot bot, List<String> ids, List<Position> targets, Position rear, double share) {
  final hurt = [for (final id in ids) if (bot.unit(id)!.currentHealth < bot.unit(id)!.maxHealth * share) id];
  hunt(bot, [for (final id in ids) if (!hurt.contains(id)) id], targets);
  for (final id in hurt) {
    bot.strike([id]);
    if (bot.unit(id) != null) bot.march(id, rear);
  }
}

/// The test players of chapter 9.
final Map<String, void Function(Bot bot) Function()> ww2Solutions = {
  'ike_02': () => (bot) {
        sortie(bot, foes(bot, {'corps', 'field', 'paras'}), at(7, 14));
        if (stageOf(bot) == 'airfield') {
          hunt(bot, ground(bot), [...foes(bot, {'corps'}).where((p) => p.x < 34), ...(foes(bot, {'corps'}).where((p) => p.x < 34).isEmpty ? [at(38, 12)] : <Position>[])]);
          if (foes(bot, {'field'}).isEmpty) {
            for (final id in ground(bot)) {
              bot.march(id, at(38, 12));
            }
          }
        } else {
          hunt(bot, ground(bot), foes(bot, {'paras'}));
        }
      },
  'ike_03': () => (bot) {
        if (stageOf(bot) == 'back') {
          bot.strike();
          var i = 0;
          for (final id in [...ground(bot), for (final c in bot.mine(UnitType.commander)) c.id]) {
            bot.march(id, at(10 + i % 4, const [7, 18, 12, 14][i++ % 4]));
          }
          bot.strike();
        } else {
          final near = foes(bot, {'africa'}).where((p) => p.x <= 22).toList();
          wary(bot, ground(bot), near.isNotEmpty ? near : foes(bot, {'africa'}), at(10, 12), 0.7);
        }
      },
  'ike_04': () => (bot) {
        final sea = stageOf(bot) == 'sea';
        sortie(bot, foes(bot, sea ? {'ships'} : {'hill', 'reserve'}), at(20, 13));
        for (final id in ships(bot)) {
          hunt(bot, [id], foes(bot, {'ships'}));
        }
        if (!sea) {
          final near = foes(bot, {'reserve'}).where((p) => p.x <= 28).toList();
          hunt(bot, ground(bot), near.isNotEmpty ? near : buildingsAt(bot, [(27, 8), (27, 18)]));
        } else {
          hunt(bot, ground(bot), foes(bot, {'reserve', 'hill'}));
        }
      },
  'ike_06': () => (bot) {
        final enemies = foes(bot, {'panzer'});
        sortie(bot, enemies, at(9, 17));
        final near = enemies.where((p) => p.x <= 22).toList();
        hunt(bot, [...ground(bot), ...ships(bot)], near.isNotEmpty ? near : [at(12, 8), at(12, 19)]);
      },
  'ike_07': () => (bot) {
        final fields = buildingsAt(bot, [(15, 10), (15, 14)]);
        final targets = stageOf(bot) == 'fields' ? fields : foes(bot, {'battery'});
        sortie(bot, targets.isEmpty ? foes(bot, {'coast'}) : targets, at(7, 12));
        for (final id in ships(bot)) {
          final enemies = foes(bot, {'boats', 'battery'});
          hunt(bot, [id], enemies);
        }
      },
  'ike_08': () => (bot) {
        final commander = bot.mine(UnitType.commander).firstOrNull;
        if (stageOf(bot) == 'order') {
          if (commander != null) bot.march(commander.id, at(5, 13));
          return;
        }
        sortie(bot, foes(bot, {'boats', 'battery'}), at(6, 5));
        final boats = foes(bot, {'boats'});
        hunt(bot, ships(bot), boats.isNotEmpty ? boats : [at(33, 12)]);
      },
  'ike_01': () => (bot) {
        final troops = ground(bot);
        for (final id in ships(bot).where((id) => !group(bot, 'boat').contains(id))) {
          hunt(bot, [id], [at(12, 12)]);
        }
        ferry(bot, troops, load: 7, land: 10);
        final landed = ashore(bot, troops, 10);
        final relief = foes(bot, {'axis'});
        // The column storms on by itself: it is met together at the fort, not one by one on the road.
        if (stageOf(bot) == 'road' && !relief.any((p) => Bot.distance(p, at(20, 12)) <= 7)) {
          bot.strike(landed);
          for (final (i, id) in landed.indexed) {
            bot.march(id, at(19 + i % 3, 9 + i % 7));
          }
          bot.strike(landed);
          return;
        }
        hunt(bot, landed, relief.isNotEmpty ? relief : [...foes(bot, {'vichy'}), ...buildingsAt(bot, [(20, 12)])]);
      },
  'ike_05': () => (bot) {
        final troops = [for (final id in ground(bot)) if (bot.unit(id)!.type == UnitType.marines) id];
        for (final id in ships(bot).where((id) => !group(bot, 'boat').contains(id))) {
          hunt(bot, [id], [at(12, 12)]);
        }
        ferry(bot, troops, load: 7, land: 10);
        final landed = ashore(bot, troops, 10);
        final counter = foes(bot, {'axis'});
        hunt(bot, landed, counter.isNotEmpty ? counter : [...foes(bot, {'italy'}), ...buildingsAt(bot, [(30, 12)])]);
      },
  'ike_09': () => (bot) {
        const towers = [(19, 9), (19, 15)];
        final paras = group(bot, 'army');
        var aboard = {for (final c in bot.state.cargo.values) ...c};
        var drop = 0;
        for (final plane in group(bot, 'planes')) {
          for (final id in [...?bot.state.cargo[plane]]) {
            if (bot.unit(plane)!.position.x >= 14) {
              for (final (x, y) in [(17, 9), (17, 15), (18, 8), (18, 16), (17, 10), (17, 14), (18, 9), (18, 15), (16, 12), (17, 12)].skip(drop++ % 4)) {
                if (bot.run(Disembark(bot.me, id, at(x, y)))) break;
              }
            }
          }
          for (final id in paras) {
            aboard = {for (final c in bot.state.cargo.values) ...c};
            if (bot.unit(id) != null && !aboard.contains(id) && bot.unit(id)!.position.x < 9) bot.run(Embark(bot.me, id, plane));
          }
          final loaded = bot.state.cargo[plane]?.length ?? 0;
          bot.march(plane, loaded > 0 ? at(15, 12) : at(7, 12));
          for (final id in [...?bot.state.cargo[plane]]) {
            if (bot.unit(plane)!.position.x >= 14) {
              for (final (x, y) in [(17, 9), (17, 15), (18, 8), (18, 16), (17, 10), (17, 14), (18, 9), (18, 15), (16, 12), (17, 12)].skip(drop++ % 4)) {
                if (bot.run(Disembark(bot.me, id, at(x, y)))) break;
              }
            }
          }
          if ((bot.state.cargo[plane]?.length ?? 0) == 0) bot.march(plane, at(7, 12));
        }
        aboard = {for (final c in bot.state.cargo.values) ...c};
        for (final id in paras) {
          final u = bot.unit(id);
          if (u != null && !aboard.contains(id) && u.position.x < 9) bot.march(id, at(7, 12));
        }
        final landed = ashore(bot, paras, 14);
        for (final (i, id) in landed.indexed) {
          final (x, y) = towers[i % 2];
          final held = buildingsAt(bot, towers).isEmpty;
          if (held) {
            hunt(bot, [id], foes(bot, {'division'}).where((p) => Bot.distance(p, at(x, y)) <= 5).followedBy([at(x - 1, y)]));
          } else {
            bot.strike([id]);
            if (bot.unit(id) != null && !bot.state.buildings.any((b) => b.position == at(x, y) && b.ownerID == bot.me)) bot.march(id, at(x, y));
            bot.strike([id]);
          }
        }
      },
  'ike_10': () => (bot) {
        final troops = ground(bot);
        for (final id in ships(bot).where((id) => !group(bot, 'boat').contains(id))) {
          hunt(bot, [id], [at(12, 16)]);
        }
        ferry(bot, troops.where((id) => bot.unit(id)!.type != UnitType.commander).toList(), load: 8, land: 11);
        final landed = ashore(bot, troops, 11);
        final stage = stageOf(bot);
        sortie(bot, foes(bot, stage == 'pocket' ? {'columns'} : {'beach', 'seventh'}), at(5, 18));
        const bunkers = [(14, 4), (14, 7), (14, 14), (14, 17), (14, 24), (14, 27)];
        if (stage == 'beaches') {
          hunt(bot, landed, [...buildingsAt(bot, bunkers), ...foes(bot, {'beach'})]);
        } else if (stage == 'port') {
          final armour = foes(bot, {'seventh'}).where((p) => p.x <= 32).toList();
          // The tanks do not wait for the port: they cut into the columns before these get away.
          final fast = [for (final id in landed) if (bot.unit(id)!.type == UnitType.tank) id];
          final rest = [for (final id in landed) if (!fast.contains(id)) id];
          hunt(bot, fast, foes(bot, {'columns'}));
          hunt(bot, rest, armour.isNotEmpty ? armour : buildingsAt(bot, [(26, 4)]));
          for (final id in rest) {
            if (armour.isEmpty) bot.march(id, at(26, 4));
          }
        } else {
          final columns = foes(bot, {'columns'});
          hunt(bot, landed, columns);
          var i = 0;
          for (final id in landed) {
            if (columns.length < 5) bot.march(id, at(37 + i % 4, 20 + i++ % 6));
          }
          bot.strike();
        }
      },
};
