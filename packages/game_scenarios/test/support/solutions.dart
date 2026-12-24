import 'package:game_core/game_core.dart';

import 'bot.dart';

typedef Policy = void Function(Bot bot);

Position at(int x, int y) => Position(x: x, y: y);

/// Workers walk to their tile and build there.
void work(Bot bot, UnitType worker, BuildingType type, Position place) {
  if (bot.built(type).any((b) => b.position == place)) return;
  final units = bot.mine(worker);
  if (units.isEmpty) {
    bot.train(worker);
    return;
  }
  bot.march(units.first.id, place);
  if (bot.unit(units.first.id)?.position == place) bot.run(BuildWithUnit(bot.me, units.first.id, type));
}

/// Holds a place: keeps training, fighters gather at [post] and hit what comes near.
Policy holdAt(Position post, {List<UnitType> recruits = const [UnitType.soldierTroop], int army = 10}) => (bot) {
      bot.strike();
      final fighters = [for (final u in bot.mine()) if (u.isCombatUnit) u.id];
      if (fighters.length < army) {
        for (final type in recruits) {
          bot.train(type);
        }
      }
      for (final id in fighters) {
        if (Bot.distance(bot.unit(id)!.position, post) > 1) bot.march(id, post);
      }
      bot.strike();
    };

final Map<String, Policy Function()> solutions = {
  'foundations_01': () => (bot) {
        final settlers = bot.mine(UnitType.settler);
        if (settlers.isNotEmpty) {
          bot.run(FoundCity(bot.me, settlers.first.id));
          return;
        }
        for (final u in bot.mine(UnitType.farmer)) {
          bot.run(Harvest(bot.me, u.id));
        }
        work(bot, UnitType.farmer, BuildingType.farm, at(9, 9));
        work(bot, UnitType.lumberjack, BuildingType.lumberCamp, at(6, 5));
      },
  'foundations_02': () => (bot) {
        final home = bot.built(BuildingType.cityCenter).first;
        if (!bot.run(UpgradeBuilding(bot.me, home.id))) {
          for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1)]) {
            if (bot.run(BuildAt(bot.me, BuildingType.housing, at(home.position.x + dx, home.position.y + dy)))) break;
          }
        }
        work(bot, UnitType.farmer, BuildingType.farm, at(5 + bot.built(BuildingType.farm).length % 2, 10));
      },
  'foundations_03': () => holdAt(at(9, 6), recruits: const [UnitType.soldierTroop, UnitType.archer], army: 14),
  'foundations_04': () => (bot) {
        final stage = bot.state.scenario!.objectives!.stage;
        final (lead, place) = switch (stage) {
          'first' => (UnitType.pikeman, at(8, 7)),
          'second' => (UnitType.rider, at(15, 4)),
          _ => (UnitType.archer, at(22, 9)),
        };
        bot.assault([for (final u in bot.mine(lead)) u.id], place);
        bot.assault([for (final u in bot.mine()) if (u.type != lead) u.id], at(place.x - 3, place.y));
      },
  'foundations_05': () => (bot) {
        for (final u in bot.built(BuildingType.university)) {
          for (final tech in const ['tools', 'writing', 'bronze_weapons', 'archery', 'sawmilling', 'milling', 'quarrying', 'mathematics', 'medicine', 'granaries', 'masonry']) {
            if (bot.run(StartResearch(bot.me, u.id, tech))) break;
          }
        }
        holdAt(at(9, 7), army: 5)(bot);
      },
  'foundations_06': () => (bot) {
        bot.train(UnitType.soldierTroop);
        final army = [for (final u in bot.mine()) if (u.isCombatUnit || u.type == UnitType.ram) u.id];
        if (bot.state.turn < 4) return;
        bot.assault(army, at(19, 7));
      },
  'foundations_07': () => (bot) {
        for (final other in const ['ai_player_1', 'ai_player_2', 'ai_player_3']) {
          bot.run(Respond(bot.me, other, true));
        }
        for (final other in const ['ai_player_1', 'ai_player_2']) {
          bot.run(Propose(bot.me, other, ProposalKind.alliance));
        }
        holdAt(at(17, 14), army: 16)(bot);
      },
  'foundations_08': () => (bot) {
        final harbour = bot.built(BuildingType.harbour).first;
        if (bot.mine(UnitType.galley).isEmpty) bot.run(TrainUnit(bot.me, harbour.id, UnitType.galley));
        final boats = bot.mine(UnitType.galley);
        if (boats.isEmpty) return;
        final boat = boats.first.id;
        final stage = bot.state.scenario!.objectives!.stage;
        final rider = bot.mine(stage == 'search' ? UnitType.soldierTroop : UnitType.settler).firstOrNull;
        if (rider == null) return;
        if (!bot.state.isEmbarked(rider.id)) {
          if (rider.position.x > 18) {
            if (stage == 'search') {
              bot.assault([rider.id], at(26, 6));
            } else {
              if (!bot.run(FoundCity(bot.me, rider.id))) bot.march(rider.id, at(22, 9));
            }
          } else if (!bot.run(Embark(bot.me, rider.id, boat))) {
            bot.march(boat, at(11, 9));
            bot.march(rider.id, at(10, 9));
          }
        } else {
          bot.march(boat, at(18, 7));
          for (var y = 5; y <= 9; y++) {
            if (bot.run(Disembark(bot.me, rider.id, at(19, y)))) break;
          }
        }
      },
  'foundations_09': () => (bot) {
        final spots = [at(5, 9), at(5, 10), at(13, 12), at(13, 13), at(20, 11), at(19, 11), at(8, 8), at(16, 11)];
        for (final (i, farmer) in bot.mine(UnitType.farmer).indexed) {
          final free = spots.where((p) => !bot.built(BuildingType.farm).any((b) => b.position == p)).toList();
          if (free.length <= i) break;
          bot.march(farmer.id, free[i]);
          bot.run(BuildWithUnit(bot.me, farmer.id, BuildingType.farm));
          bot.run(Harvest(bot.me, farmer.id));
        }
        if (bot.mine(UnitType.farmer).isEmpty) bot.train(UnitType.farmer);
        bot.strike();
        for (final u in bot.mine()) {
          if (u.isCombatUnit) bot.march(u.id, at(24, 9));
        }
        bot.strike();
      },
  // The computer player runs the economy and every barracks adds a soldier a round; the fighters gather at home and,
  // once sixteen, march as one and hit the town first.
  'foundations_10': () {
    var marching = false;
    return (bot) {
      for (final b in bot.built(BuildingType.barracks)) {
        bot.run(TrainUnit(bot.me, b.id, UnitType.soldierTroop));
      }
      final army = [for (final u in bot.mine()) if (u.isCombatUnit) u.id];
      marching = marching || army.length >= 16;
      if (marching) {
        final town = at(26, 11);
        void hitTown() {
          for (final id in army) {
            for (var shot = 0; shot < 4 && bot.run(Attack(bot.me, id, town)); shot++) {}
          }
        }

        hitTown();
        bot.assault(army, town);
        hitTown();
      } else {
        for (final id in army) {
          bot.march(id, at(9, 11));
        }
        bot.strike();
      }
      bot.state = bot.orchestrator.playPlayer(bot.state, bot.me, profile: AiLevels.medium);
    };
  },

  'caesar_11': () => (bot) {
        if (bot.state.scenario!.objectives!.stage == 'hold') {
          holdAt(at(8, 7), recruits: const [UnitType.legionary], army: 14)(bot);
        } else {
          hunt(bot, recruits: UnitType.legionary);
        }
      },
  'caesar_12': () => campaignOn(at(22, 8), wave: 16, recruit: UnitType.legionary),
  'caesar_13': () => (bot) {
        for (final spot in [at(9, 8), at(9, 9), at(9, 10)]) {
          if (bot.built(BuildingType.wall).any((w) => w.position == spot)) continue;
          if (bot.run(BuildAt(bot.me, BuildingType.wall, spot))) continue;
          for (final architect in bot.mine(UnitType.architect)) {
            bot.march(architect.id, spot);
            bot.run(BuildWithUnit(bot.me, architect.id, BuildingType.wall));
          }
          break;
        }
        if (bot.state.scenario!.objectives!.stage == 'dig') {
          holdAt(at(7, 8), recruits: const [UnitType.legionary], army: 12)(bot);
        } else {
          hunt(bot, recruits: UnitType.legionary);
        }
      },
  'caesar_14': () => (bot) {
        for (final harbour in bot.built(BuildingType.harbour)) {
          if (bot.mine(UnitType.galley).length < 6) bot.run(TrainUnit(bot.me, harbour.id, UnitType.galley));
        }
        bot.train(UnitType.legionary);
        final boats = [for (final u in bot.mine(UnitType.galley)) u.id];
        bot.strike(boats);
        if (boats.length >= 4) {
          final ashore = [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.galley && u.position.x >= 20) u.id];
          bot.strike(ashore);
          // Loaded boats lie off the shore beside the town and put their men ashore: only a foot soldier takes it.
          for (final id in boats) {
            if ((bot.state.cargo[id] ?? const <String>[]).isEmpty) continue;
            bot.march(id, at(19, boats.indexOf(id).isEven ? 7 : 9));
            for (final man in [...bot.state.cargo[id] ?? const <String>[]]) {
              for (final spot in [at(20, 7), at(20, 9)]) {
                if (bot.run(Disembark(bot.me, man, spot))) break;
              }
            }
          }
          ferry(bot, from: at(11, 9), quay: at(10, 9), to: at(20, 8));
          bot.assault([for (final id in boats) if ((bot.state.cargo[id] ?? const <String>[]).isEmpty) id], at(19, 8));
          bot.assault([for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.galley && u.position.x >= 19) u.id], at(20, 8));
        }
      },
  'caesar_15': () => (bot) {
        bot.strike();
        if (bot.state.scenario!.objectives!.stage == 'return') {
          for (final u in bot.mine()) {
            if (u.isCombatUnit && u.position.x >= 12) bot.march(u.id, at(8, u.position.y.clamp(7, 8)));
          }
        } else {
          bot.train(UnitType.legionary);
        }
      },
  'caesar_16': () => (bot) {
        final ashore = [for (final u in bot.mine()) if (u.isCombatUnit && u.type != UnitType.galley && u.position.x >= 18) u.id];
        bot.strike();
        ferry(bot, from: at(11, 8), quay: at(10, 8), to: at(18, 8));
        for (final id in ashore) {
          bot.march(id, at(19, 8));
        }
        bot.strike();
      },
  'caesar_17': () => holdAt(at(11, 8), recruits: const [UnitType.legionary, UnitType.archer], army: 22),
  'caesar_18': () => campaignOn(at(23, 8), wave: 12, recruit: UnitType.legionary),
  'caesar_19': () => (bot) {
        final stage = bot.state.scenario!.objectives!.stage;
        if (stage == 'outwork') {
          final army = [for (final u in bot.mine()) if (u.isCombatUnit) u.id];
          bot.assault(army, at(20, 8));
        } else {
          bot.strike();
          for (final u in bot.mine()) {
            if (u.isCombatUnit && u.position.x > 9) bot.march(u.id, at(8, 8));
          }
        }
        bot.train(UnitType.legionary);
      },
  'caesar_20': () {
    var charging = false;
    return (bot) {
      bot.train(UnitType.legionary);
      bot.strike();
      final army = [for (final u in bot.mine()) if (u.isCombatUnit) u.id];
      charging = charging || bot.state.turn >= 18 || army.length >= 30;
      if (charging) {
        final east = [for (final id in army) if (bot.unit(id)!.position.x >= 12) id];
        bot.assault(east, at(24, 12));
      }
      for (final id in army) {
        final u = bot.unit(id);
        if (u != null && u.position.x < 8 && Bot.distance(u.position, at(6, 12)) > 4) bot.march(id, at(6, 12));
      }
      bot.strike();
    };
  },
};

/// Every fighter goes for the nearest foe.
void hunt(Bot bot, {required UnitType recruits}) {
  bot.train(recruits);
  bot.strike();
  for (final u in bot.mine()) {
    if (!u.isCombatUnit) continue;
    final foes = [for (final o in bot.state.units) if (o.ownerID != bot.me) o.position]
      ..sort((a, b) => Bot.distance(a, u.position).compareTo(Bot.distance(b, u.position)));
    if (foes.isNotEmpty) bot.march(u.id, foes.first);
  }
  bot.strike();
}

/// The computer player runs the economy; the army waits until [wave] strong and then marches on [place] as one.
Policy campaignOn(Position place, {required int wave, required UnitType recruit}) {
  var charging = false;
  return (bot) {
    final army = [for (final u in bot.mine()) if (u.isCombatUnit || u.type == UnitType.ram || u.type == UnitType.catapult) u.id];
    charging = army.length >= wave || (charging && army.length >= wave ~/ 3);
    if (charging) {
      bot.assault(army, place);
      for (final b in bot.built(BuildingType.barracks)) {
        bot.run(TrainUnit(bot.me, b.id, recruit));
      }
    }
    bot.state = bot.orchestrator.playPlayer(bot.state, bot.me, profile: AiLevels.hard);
  };
}

/// Galleys carry the fighters of the home shore to the far one.
void ferry(Bot bot, {required Position from, required Position quay, required Position to}) {
  for (final boat in bot.mine(UnitType.galley)) {
    final aboard = bot.state.cargo[boat.id] ?? const <String>[];
    final waiting = [
      for (final u in bot.mine())
        if (u.isCombatUnit && u.type != UnitType.galley && u.type != UnitType.archer && u.position.x <= quay.x && !bot.state.isEmbarked(u.id)) u.id
    ];
    if (aboard.length < 3 && waiting.isNotEmpty && boat.position.x < from.x + 2) {
      bot.march(boat.id, from);
      for (final id in waiting) {
        if (bot.run(Embark(bot.me, id, boat.id))) continue;
        bot.march(id, quay);
        bot.run(Embark(bot.me, id, boat.id));
      }
    } else if (aboard.isNotEmpty) {
      bot.march(boat.id, Position(x: to.x - 1, y: bot.unit(boat.id)!.position.y));
      for (final id in [...aboard]) {
        for (var y = 6; y <= 11; y++) {
          if (bot.run(Disembark(bot.me, id, Position(x: to.x, y: y)))) break;
        }
      }
    } else if (waiting.isNotEmpty) {
      bot.march(boat.id, from);
    }
  }
}
