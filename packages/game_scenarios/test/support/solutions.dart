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
  // The computer player runs the economy; the army waits until it is large and then marches as one.
  'foundations_10': () {
    var charging = false;
    return (bot) {
      final army = [for (final u in bot.mine()) if (u.isCombatUnit) u.id];
      charging = army.length >= 40 || (charging && army.length >= 13);
      if (charging) {
        bot.assault(army, at(26, 11));
        for (final b in bot.built(BuildingType.barracks)) {
          bot.run(TrainUnit(bot.me, b.id, UnitType.soldierTroop));
        }
      }
      bot.state = bot.orchestrator.playPlayer(bot.state, bot.me, profile: AiLevels.hard);
    };
  },
};
