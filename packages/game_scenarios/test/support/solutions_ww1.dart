import 'package:game_core/game_core.dart';

import 'bot.dart';
import 'gunner.dart';

Position at(int x, int y) => Position(x: x, y: y);

/// The living units of the player that fight, the commander apart.
List<String> fighters(Bot bot) => [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.commander) u.id];

/// Every unit of [ids] goes for the nearest of [places] and strikes on the way.
void hunt(Bot bot, Iterable<String> ids, Iterable<Position> places) {
  bot.strike();
  for (final id in ids) {
    final u = bot.unit(id);
    if (u == null) continue;
    Position? best;
    for (final p in places) {
      if (best == null || Bot.distance(p, u.position) < Bot.distance(best, u.position)) best = p;
    }
    if (best != null) bot.march(id, best);
  }
  bot.strike();
}

/// The fighters nearest to the commander turn on whoever comes close to it: the home guard against raiders.
List<String> guardHome(Bot bot, List<String> ids, {int reach = 7, int size = 6}) {
  final commander = bot.mine(UnitType.commander).firstOrNull;
  if (commander == null) return ids;
  final raiders = [
    for (final u in bot.state.units)
      if (u.ownerID != bot.me && DiplomacyRules.atWar(bot.state, bot.me, u.ownerID) && Bot.distance(u.position, commander.position) <= reach) u.position,
  ];
  if (raiders.isEmpty) return ids;
  // The commander falls back on the army.
  final army = [for (final id in ids) if (id != commander.id && bot.unit(id) != null) bot.unit(id)!.position];
  if (army.isNotEmpty) {
    army.sort((a, b) => Bot.distance(a, commander.position).compareTo(Bot.distance(b, commander.position)));
    bot.march(commander.id, army[army.length ~/ 2]);
  }
  final sorted = [for (final id in ids) if (id != commander.id && bot.unit(id) != null) id]
    ..sort((a, b) => Bot.distance(bot.unit(a)!.position, commander.position).compareTo(Bot.distance(bot.unit(b)!.position, commander.position)));
  final guard = sorted.take(size).toList();
  hunt(bot, guard, raiders);
  return [for (final id in ids) if (!guard.contains(id)) id];
}

/// The places of the units of the sides [sides] (their faction ids).
List<Position> foes(Bot bot, Set<String> sides) => [
      for (final u in bot.state.units)
        if (sides.contains(bot.state.scenario!.factionOf[u.ownerID])) u.position,
    ];

/// The units of the group [tag].
List<String> group(Bot bot, String tag) =>
    [for (final id in bot.state.scenario!.objectives!.tags[tag] ?? const <String>[]) if (bot.unit(id) != null) id];

String stageOf(Bot bot) => bot.state.scenario!.objectives!.stage;

/// The test players of chapter 8.
final Map<String, void Function(Bot bot) Function()> ww1Solutions = {
  // The horse and two troops stay behind before the crossing, so the flank corps cannot close it; the foot and guns
  // storm the ridge, and then everybody goes home, past whatever is left of the corps.
  'foch_01': () => (bot) {
        final stage = stageOf(bot);
        bot.strike();
        final rear = [
          for (final id in fighters(bot)) if (bot.unit(id)!.type == UnitType.dragoon) id,
          ...[for (final id in fighters(bot)) if (bot.unit(id)!.type == UnitType.soldierTroop) id].reversed.take(2),
        ];
        final army = [for (final id in fighters(bot)) if (!rear.contains(id)) id];
        if (stage == 'guns') {
          // The corps that comes too near is met by the horse.
          hunt(bot, rear, [...foes(bot, {'flank'}).where((p) => p.y >= 6 && p.x <= 20), at(12, 9)].take(1));
          hunt(bot, army, [for (final id in group(bot, 'mg')) bot.unit(id)!.position]);
        } else {
          for (final u in [...bot.mine()]) {
            bot.march(u.id, at(3 + (u.position.y % 3), 8 + u.position.y % 8));
          }
        }
        bot.strike();
      },

  'foch_02': () => (bot) {
        final army = fighters(bot);
        if (stageOf(bot) == 'guns') {
          hunt(bot, army, [for (final id in group(bot, 'guns')) bot.unit(id)!.position]);
        } else {
          bot.train(UnitType.soldierTroop);
          // The machine guns and the recruits guard the city against whoever comes round behind it.
          final home = [for (final id in army) if (bot.unit(id)!.type == UnitType.machineGunTeam || bot.unit(id)!.position.x <= 6) id];
          final near = foes(bot, {'sixth'}).where((p) => p.x <= 24).toList();
          final behind = near.where((p) => p.x <= 10).toList();
          hunt(bot, home, behind.isEmpty ? [at(4, 11), at(4, 15)] : behind);
          hunt(bot, [for (final id in army) if (!home.contains(id)) id], near.isEmpty ? [at(14, 7), at(14, 18)] : near);
        }
      },
  // Stop the columns on this side of the marsh and beat the Guard with everything; then the army files over the middle
  // causeway and storms the village. Twelve turn back for the commander when horse rides for it.
  'foch_03': () => (bot) {
        final army = guardHome(bot, fighters(bot), reach: 10, size: 12);
        if (stageOf(bot) == 'guard') {
          final near = foes(bot, {'second', 'guard'}).where((p) => p.x <= 19).toList();
          final guard = foes(bot, {'guard'}).where((p) => p.x <= 19).toList();
          hunt(bot, army, guard.isNotEmpty ? guard : near.isEmpty ? [at(16, 5), at(16, 12), at(16, 19)] : near);
        } else {
          bot.strike(army);
          for (final id in army) {
            final u = bot.unit(id);
            if (u == null) continue;
            bot.march(id, u.position.x >= 22 ? at(33, 12) : u.position.x >= 16 && u.position.y == 12 ? at(23, 12) : at(17, 12));
            if (bot.unit(id)?.position == at(17, 12)) bot.march(id, at(23, 12));
          }
          bot.strike(army);
        }
      },
  // First the Germans at the sluice are cleared, under the guns of the ships, with the keepers held back; then they are
  // walked in with the army around them.
  'foch_04': () => (bot) {
        final keepers = group(bot, 'keepers');
        for (final ship in bot.mine(UnitType.warship)) {
          bot.strike([ship.id]);
        }
        final army = fighters(bot).where((id) => !bot.unit(id)!.isNaval).toList();
        if (stageOf(bot) == 'water') {
          final held = [for (final id in group(bot, 'post')) bot.unit(id)!.position];
          final post = [...held, ...foes(bot, {'fourth'}).where((p) => p.x <= 16)];
          hunt(bot, army, post.isEmpty ? [at(11, 7)] : post);
          for (final id in keepers) {
            bot.march(id, held.isEmpty ? at(10, 4) : at(9, 11));
          }
        } else {
          hunt(bot, army, [for (final id in group(bot, 'dike')) bot.unit(id)!.position, ...foes(bot, {'dike'})]);
        }
      },
  // The commander waits in the wood south of the army until their horse comes, then falls back on the army.
  'foch_05': () => (bot) {
        // The airship stays on its field: struck by it, the line would come out.
        bot.holdAir = true;
        for (final c in bot.mine(UnitType.commander)) {
          if (bot.state.turn < 21) bot.march(c.id, at(22, 22));
        }
        final army = guardHome(bot, fighters(bot).where((id) => !bot.unit(id)!.isAir).toList(), reach: 11);
        final stage = stageOf(bot);
        final targets = stage == 'guns'
            ? [for (final id in group(bot, 'battery')) bot.unit(id)!.position]
            : stage == 'line'
                ? [at(29, 6), at(29, 12), at(29, 18)].where((p) => bot.state.buildings.any((b) => b.position == p && b.ownerID != bot.me)).toList()
                : foes(bot, {'reserve'});
        hunt(bot, army, targets);
      },
  // The guns draw the first line out onto the army, then everything storms what is left of it and goes into the village,
  // where the army draws up; the commander waits south of it, out of the way of what comes from the north and the west.
  'foch_06': () => (bot) {
        final army = fighters(bot);
        final commander = bot.mine(UnitType.commander).firstOrNull;
        void drawUp() {
          for (final (i, id) in army.indexed) {
            bot.march(id, at(21 + i % 5, 10 + (i ~/ 5) % 7));
          }
        }

        bot.strike();
        final line = foes(bot, {'first'}).where((p) => p.x <= 19).toList();
        if (stageOf(bot) == 'reach') {
          final close = foes(bot, {'first', 'second'}).where((p) => p.x <= 14).toList();
          if (close.isNotEmpty) {
            hunt(bot, army, close);
          } else if (line.length > 2 && bot.state.turn < 20) {
            sniper('first')(bot);
          } else if (line.isNotEmpty) {
            hunt(bot, army, line);
            if (commander != null) bot.march(commander.id, at(5, 13));
          } else {
            drawUp();
            if (commander != null) bot.march(commander.id, at(22, 21));
          }
        } else {
          final left = foes(bot, {'second'});
          final near = left.where((p) => Bot.distance(p, at(23, 13)) <= 12).toList();
          if (near.isEmpty && (left.isEmpty || left.any((p) => p.x < 28))) {
            drawUp();
          } else {
            hunt(bot, army, near.isEmpty ? left : near);
          }
          if (commander != null) bot.march(commander.id, at(22, 21));
        }
        bot.strike();
      },
  // The army stands beyond the river, before the villages, and breaks the first two waves there; then it takes the villages
  // one after the other, and receives the last wave between them.
  'foch_07': () => (bot) {
        final army = fighters(bot);
        final waves = foes(bot, {'eighteenth'});
        bot.train(UnitType.soldierTroop);
        // Stands at the column [x], the guns two tiles behind, and meets whoever comes as far as the column [reach].
        void hold(int x, int reach) {
          bot.strike();
          final near = foes(bot, {'eighteenth', 'villages'}).where((p) => p.x <= reach).toList();
          if (near.isNotEmpty) return hunt(bot, army, near);
          for (final (i, id) in army.indexed) {
            final u = bot.unit(id);
            if (u != null) bot.march(id, at(u.type == UnitType.cannon ? x - 2 : x + i % 2, (u.position.y > 13 ? 17 : 5) + i % 5));
          }
          bot.strike();
        }

        if (stageOf(bot) != 'villages') return waves.length > 3 ? hold(20, 30) : hunt(bot, army, waves);
        final second = bot.state.scenario!.objectives!.fired.contains('second');
        if (bot.state.turn < 22 && (!second || waves.isNotEmpty)) return hold(16, 20);
        final near = waves.where((p) => p.x <= 26).toList();
        if (near.isNotEmpty) return hunt(bot, army, near);
        final target = bot.state.buildings.any((b) => b.position == at(22, 7) && b.ownerID != bot.me) ? at(22, 7) : at(22, 19);
        final garrison = foes(bot, {'villages'}).where((p) => Bot.distance(p, target) <= 6).toList();
        hunt(bot, army, garrison.isEmpty ? [target] : garrison);
      },
  // Behind the river the army meets whoever comes over, and goes for the gas guns only when the pursuit is broken.
  'foch_08': () => (bot) {
        final army = fighters(bot);
        if (stageOf(bot) == 'back') {
          bot.strike();
          for (final u in [...bot.mine()]) {
            bot.march(u.id, at(8 + u.position.y % 4, u.position.y < 13 ? 8 : 18));
          }
          bot.strike();
        } else {
          final pursuit = foes(bot, {'seventh'});
          final near = pursuit.where((p) => p.x <= 20).toList();
          if (near.isEmpty && pursuit.length > 6) return bot.strike();
          hunt(bot, army, near.isNotEmpty ? near : [for (final id in group(bot, 'gas')) bot.unit(id)!.position]);
        }
      },
  // The whole army strikes the spearhead in the flank while it fights the allies, then takes the airfield, and receives the
  // relief west of the crossing. Tanks go last, and a hurt one stays back; three men guard the commander.
  'foch_09': () {
        List<String>? guard;
        return (bot) {
          guard ??= [for (final u in bot.mine(UnitType.soldierTroop)) u.id].take(3).toList();
          final raid = foes(bot, {'relief'}).where((p) => p.x <= 14).toList();
          hunt(bot, guard!, raid.isEmpty ? [at(4, 15)] : raid);
          for (final c in bot.mine(UnitType.commander)) {
            bot.march(c.id, at(4, 14));
          }
          bool tank(String id) => bot.unit(id)!.type == UnitType.tank;
          bool hurt(String id) => tank(id) && bot.unit(id)!.currentHealth * 2 < bot.unit(id)!.maxHealth;
          final rest = [for (final id in fighters(bot)) if (!guard!.contains(id)) id];
          final back = rest.where(hurt).toList(), able = rest.where((id) => !hurt(id)).toList();
          final army = [...able.where((id) => !tank(id)), ...able.where(tank)];
          bot.strike(rest);
          for (final id in back) {
            bot.march(id, at(9, 14));
          }
          final spear = foes(bot, {'spear'}), field = foes(bot, {'field'}), stage = stageOf(bot);
          if (stage == 'flank') {
            hunt(bot, army, spear.isNotEmpty ? spear : field.isNotEmpty ? field : [at(36, 7)]);
          } else if (stage == 'cut') {
            for (final (i, id) in army.indexed) {
              bot.march(id, at(i < 8 ? 29 : 27 + i % 2, 12 + i % 5));
            }
            bot.strike(army);
          } else {
            final relief = foes(bot, {'relief'}).where((p) => p.x > 14);
            final near = [...spear, ...relief, ...field].where((p) => p.x <= 33).toList(), far = [...spear, ...relief];
            if (near.isNotEmpty || far.length <= 6) return hunt(bot, army, near.isNotEmpty ? near : far);
            for (final (i, id) in army.indexed) {
              final u = bot.unit(id);
              if (u != null) bot.march(id, at(u.type == UnitType.cannon ? 24 : 26 + i % 2, 11 + i % 7));
            }
            bot.strike(army);
          }
        };
      },
  'foch_10': () => (bot) {
        final all = fighters(bot).where((id) => !bot.unit(id)!.isAir).toList();
        // A guard of infantry stays at home for whoever comes for the city.
        final guard = [for (final id in all) if (bot.unit(id)!.type == UnitType.soldierTroop) id].reversed.take(22).toList();
        final raiders = foes(bot, {'army'}).where((p) => p.x <= 10).toList();
        hunt(bot, guard, raiders.isNotEmpty ? raiders : [at(6, 14), at(6, 16)]);
        final army = [for (final id in all) if (!guard.contains(id)) id];
        final stage = stageOf(bot);
        bot.train(UnitType.soldierTroop);
        final commander = bot.mine(UnitType.commander).firstOrNull;
        final fired = bot.state.scenario!.objectives!.fired;
        if (commander != null) {
          bot.march(commander.id, !fired.contains('haig') ? at(8, 3) : !fired.contains('pershing') ? at(8, 27) : at(9, 15));
        }
        final near = foes(bot, {'army'}).where((p) => p.x <= 10).toList();
        if (stage == 'deploy') {
          for (final id in group(bot, 'tanks')) {
            bot.march(id, at(13, 15));
          }
        } else if (stage == 'battle') {
          final argonne = [for (final id in group(bot, 'argonne')) bot.unit(id)!.position];
          hunt(bot, army, argonne.isNotEmpty ? [...argonne, ...foes(bot, {'army'}).where((p) => p.x <= 26)] : [for (final (x, y) in [(21, 7), (21, 12), (21, 18), (21, 23)]) if (bot.state.buildings.any((b) => b.position == at(x, y) && b.ownerID != bot.me)) at(x, y)]);
        } else {
          hunt(bot, army, near.isNotEmpty ? near : [at(41, 15), ...foes(bot, {'army'})]);
        }
      },
};
