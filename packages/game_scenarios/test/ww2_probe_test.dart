import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart' hide group;

import 'support/bot.dart';
import 'support/solutions_ww1.dart';
import 'support/solutions_ww2.dart';
import 'package:game_ai/internals.dart';

/// Where the enemy's units and buildings stand.
List<Position> enemies(Bot bot) => [
      for (final u in bot.state.units)
        if (DiplomacyRules.atWar(bot.state, bot.me, u.ownerID) && !bot.state.isEmbarked(u.id)) u.position,
      for (final b in bot.state.buildings)
        if (DiplomacyRules.atWar(bot.state, bot.me, b.ownerID)) b.position,
    ];

Position nearest(Iterable<Position> places, Position from) =>
    places.reduce((a, b) => Bot.distance(a, from) <= Bot.distance(b, from) ? a : b);

/// Marches at [target], or, where there is no way, to the tile in reach nearest to it.
void toward(Bot bot, String id, Position target) {
  final u = bot.unit(id);
  if (u == null) return;
  final before = u.position;
  bot.march(id, target);
  final now = bot.unit(id);
  if (now == null || now.position != before || !now.canMove) return;
  final places = PathFinder.moveCosts(bot.state, now).keys.toList();
  if (places.isEmpty) return;
  final best = nearest(places, target);
  if (Bot.distance(best, target) < Bot.distance(now.position, target)) bot.run(MoveUnit(bot.me, id, best));
}

/// Where the commander is while the army runs at the enemy: never leaving home, walking along behind it, or trailing
/// it from far back, out of the enemy's way.
enum Lead { home, behind, farBehind }

/// No plan at all. Everybody goes at the enemy: each unit at the one nearest to itself, or ([asOne]) the army as one at
/// the one nearest its middle. Aircraft fly at what they reach, ships sail at it, boats carry whoever waits across. The
/// commander stays at home, or ([trail]) walks along behind the army.
void Function(Bot bot) stupid(String id, {required bool asOne, required Lead lead}) {
  const shores = {'ike_01': (7, 10), 'ike_05': (7, 10), 'ike_10': (8, 11)};
  Position? base;
  final drop = <String>{};
  return (bot) {
    base ??= bot.built(BuildingType.airfield).firstOrNull?.position;
    var foes = enemies(bot);
    if (foes.isEmpty) return;
    final commander = bot.mine(UnitType.commander).firstOrNull;
    bot.strike();
    // The order of mission 8 is the one thing asked for before there is an enemy to run at.
    if (id == 'ike_08' && commander != null) bot.march(commander.id, at(5, 13));
    final boats = group(bot, 'boat');
    final shore = shores[id];
    var troops = ground(bot);
    if (shore != null) {
      ferry(bot, [...troops, if (lead != Lead.home && commander != null) commander.id], load: shore.$1, land: shore.$2);
      troops = ashore(bot, troops, shore.$2);
    }
    if (id == 'ike_09') troops = _airdrop(bot, drop, foes);
    final warships = [for (final s in ships(bot)) if (!boats.contains(s)) s];
    if (base != null) sortie(bot, foes, base!);
    for (final party in [troops, warships]) {
      if (party.isEmpty) continue;
      final xs = [for (final m in party) bot.unit(m)!.position.x], ys = [for (final m in party) bot.unit(m)!.position.y];
      final middle = at(xs.reduce((a, b) => a + b) ~/ xs.length, ys.reduce((a, b) => a + b) ~/ ys.length);
      final one = nearest(foes, middle);
      for (final m in party) {
        final u = bot.unit(m);
        if (u == null) continue;
        toward(bot, m, asOne ? one : nearest(foes, u.position));
      }
      bot.strike(party);
      foes = enemies(bot);
      if (foes.isEmpty) return;
    }
    final c = bot.mine(UnitType.commander).firstOrNull;
    if (lead != Lead.home && id != 'ike_08' && c != null) {
      final army = [for (final m in troops) if (bot.unit(m) != null) bot.unit(m)!.position];
      if (army.isNotEmpty) {
        final middle = at(army.map((p) => p.x).reduce((a, b) => a + b) ~/ army.length,
            army.map((p) => p.y).reduce((a, b) => a + b) ~/ army.length);
        final far = lead == Lead.farBehind;
        if (Bot.distance(c.position, middle) > (far ? 9 : 3) && (!far || Bot.distance(c.position, nearest(foes, c.position)) > 7)) {
          toward(bot, c.id, middle);
        }
      }
    }
    bot.strike();
  };
}

/// The thoughtless drop of mission 9: everybody boards, a scout looks toward the nearest enemy and the planes jump as
/// near to them as they reach. Gives the paratroopers on the ground.
List<String> _airdrop(Bot bot, Set<String> dropped, List<Position> foes) {
  final paras = group(bot, 'army');
  final planes = group(bot, 'planes');
  Set<String> aboard() => {for (final c in bot.state.cargo.values) ...c};
  for (final id in paras) {
    if (aboard().contains(id) || dropped.contains(id)) continue;
    for (final plane in planes) {
      if (bot.run(Embark(bot.me, id, plane))) break;
    }
    if (aboard().contains(id)) continue;
    bot.march(id, at(8, 12));
    for (final plane in planes) {
      if (bot.run(Embark(bot.me, id, plane))) break;
    }
  }
  if (paras.every((id) => aboard().contains(id) || dropped.contains(id))) {
    for (final plane in planes) {
      final from = bot.unit(plane);
      final load = [...?bot.state.cargo[plane]];
      if (from == null || load.isEmpty) continue;
      final goal = nearest(foes, from.position);
      final radius = AirFlight.radiusOf(bot.state, from);
      final spots = [
        for (var dx = -radius; dx <= radius; dx++)
          for (var dy = -radius; dy <= radius; dy++)
            if (dx.abs() + dy.abs() <= radius) at(from.position.x + dx, from.position.y + dy),
      ]..sort((a, b) => Bot.distance(a, goal).compareTo(Bot.distance(b, goal)));
      for (final spot in spots) {
        if (bot.run(AirJump(bot.me, plane, spot))) {
          dropped.addAll(load);
          break;
        }
      }
    }
  }
  return [for (final id in paras) if (!aboard().contains(id) && dropped.contains(id)) id];
}

String outcome(Bot bot) {
  final v = bot.verdict;
  return '${bot.state.scenario!.objectives!.fired} ${v == null ? 'open' : v.won ? 'WON' : 'LOST'} round ${v?.round ?? bot.state.turn} stage ${stageOf(bot)} mine ${bot.mine().length}';
}

void main() {
  setUpAll(() {
    Campaign.install();
    for (final m in ww2Missions) {
      ObjectiveLibrary.register(m.id, m.objectives!);
      final start = m.start as PlacedStart;
      Maps.register(start.mapId, SketchWorld(start.rows));
    }
    CentralPlayers.verbose = false;
  });

  for (final m in ww2Missions) {
    for (final asOne in [true, false]) {
      for (final lead in Lead.values) {
        final how = '${asOne ? 'as one' : 'each at the nearest'}, commander ${lead.name}';
        test('${m.id} is not won without a plan: $how', () {
          for (final seed in [1, 5, 11]) {
            GameRng.seed(seed);
            final bot = Bot.of(m);
            bot.play(stupid(m.id, asOne: asOne, lead: lead), rounds: m.objectives!.roundLimit! + 5);
            print('${m.id} $how seed $seed: ${outcome(bot)}');
            expect(bot.verdict?.won ?? false, isFalse, reason: 'seed $seed');
          }
        }, timeout: const Timeout(Duration(minutes: 10)));
      }
    }
  }

  // Nobody who waits can be shot to pieces from outside its reach: wounded, it comes out (or gets away).
  test('every enemy that waits answers fire', () {
    // The flak of mission 7 is what answers there, and its battery fires as far as the ships. The general of mission 10
    // counts only from the last act, and only then gets away.
    const stays = {
      'ike_07': {UnitType.mobileFlak, UnitType.howitzer, UnitType.machineGunTeam},
      'ike_10': {UnitType.commander},
    };
    for (final m in ww2Missions) {
      final bot = Bot.of(m);
      final progress = bot.state.scenario!.objectives!;
      final roles = bot.state.scenario!.seats;
      for (final unit in bot.state.units) {
        final role = roles[unit.ownerID];
        if (role == null || !DiplomacyRules.atWar(bot.state, bot.me, unit.ownerID)) continue;
        if (stays[m.id]?.contains(unit.type) ?? false) continue;
        final hurt = bot.state.copyWith(units: [
          for (final u in bot.state.units)
            u.id == unit.id ? u.copyWith(combatCapability: u.combatCapability!.copyWith(currentHealth: u.currentHealth - 1)) : u,
        ]);
        final view = ObjectiveView(hurt, progress, hurt.turn);
        final side = bot.state.scenario!.factionOf[unit.ownerID];
        final order = m.objectives!.orders
            .where((o) =>
                o.side == side &&
                (o.groups == null || o.groups!.any((g) => progress.tags[g]?.contains(unit.id) ?? false)) &&
                (o.when?.holds(view) ?? true))
            .firstOrNull;
        // Without an order, what the mission says for the side.
        final otherwise = m.objectives!.briefs[side]?.otherwise;
        final answers = switch (order?.behaviour ?? otherwise) {
          null => role == SeatRole.assault,
          Assault() || Flee() || Advance() || Free() => true,
          Stand() || Hold() || Protect() => false,
        };
        expect(answers, isTrue, reason: '${m.id} $side ${unit.type.name} at ${unit.position.x},${unit.position.y}');
      }
    }
  });

  // An army that has fled stays fled: whatever brings it fresh troops asks first whether it has broken.
  test('no reinforcements for an army that has broken', () {
    bool guarded(Condition c, String breaks) => switch (c) {
          Not(of: Fired(:final trigger)) => trigger == breaks,
          AllOf(:final of) => of.any((x) => guarded(x, breaks)),
          _ => false,
        };
    for (final m in ww2Missions) {
      final battle = m.objectives!.battle;
      final breaks = battle?.breaks;
      if (battle == null || breaks == null) continue;
      for (final trigger in m.objectives!.allTriggers) {
        if (trigger.then.whereType<Spawn>().any((s) => s.side == battle.side)) {
          expect(guarded(trigger.when, breaks), isTrue, reason: '${m.id} ${trigger.id}');
        }
      }
    }
  });
}
