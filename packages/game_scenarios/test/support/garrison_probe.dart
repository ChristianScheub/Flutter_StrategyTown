import 'dart:convert';

import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

import 'bot.dart';

/// Whether the guards of a mission let themselves, or what they guard, be shot without an answer. The player's ranged
/// land units are put, one shot each, on a free tile no enemy unit reaches (a fort's or a tower's own fire is taken),
/// and shoot at the units that stand guard (`Stand`, or a `garrison`) and at the forts and towers of their side. It
/// ignores the way there: a guard that answers here answers any player.
///
/// A hit is silent when no unit of that side near what was hit moves or strikes in the computer turn that follows. Returns one line for each silent hit.
List<String> silentHits(String id, {int rounds = 12}) {
  GameRng.seed(5);
  final bot = Bot(id);
  final me = bot.me;
  bool enemy(String owner) => owner != me && DiplomacyRules.atWar(bot.state, me, owner);

  // (a side that stands guard after its quiet start counts from the first round: a hit ends the quiet start)
  final briefs = Campaign.byId(id)!.objectives!.briefs;
  final watched = {
    for (final owner in {for (final u in bot.state.units) if (enemy(u.ownerID)) u.ownerID})
      for (final e in OrderRules.of(bot.state, owner).entries)
        if (e.value case Stand(holdFire: false)) e.key
        else if (e.value case Hold(meets: true)) e.key
        else if (e.value is Stand && briefs[bot.state.scenario!.factionOf[owner]]?.otherwise is Stand) e.key
  };
  if (watched.isEmpty) return const [];
  final sides = {for (final u in bot.state.units) if (watched.contains(u.id)) u.ownerID};

  final ranged = [
    for (final u in bot.mine())
      if (u.isCombatUnit && !u.isAir && u.spec.domain == UnitDomain.land && u.combatCapability!.attackRange > 1 &&
          u.spec.role != CombatRole.gas && !u.spec.expendable)
        u.id
  ];
  if (ranged.isEmpty) {
    // A mission without ranged troops lends some: a later one may bring them.
    final at = bot.mine().first.position;
    final lent = [for (var i = 0; i < 4; i++) UnitFactory.createUnit(UnitType.archer, at, ownerID: me)];
    bot.state = bot.state.copyWith(units: [...bot.state.units, ...lent]);
    ranged.addAll([for (final u in lent) u.id]);
  }
  // The rest of the army is put back every round: only what the shooters do counts, and the mission goes on.
  final rest = [for (final u in bot.mine()) if (!ranged.contains(u.id)) u];
  final restIds = {for (final u in rest) u.id};

  final recorder = GameRecorder.start(bot.state, deferState: true);
  final silent = <String>[];
  for (var round = 0; round < rounds && !bot.state.isGameOver; round++) {
    final hit = <(String, String, Position, int)>[]; // what, owner, where, who watches from how far
    final from = <Position, List<Position>>{}; // where the shots at a place came from
    for (final (turn, shooter) in ranged.indexed) {
      final u = bot.unit(shooter);
      if (u == null || !u.canAct) continue;
      final foes = [for (final f in bot.state.units) if (enemy(f.ownerID) && f.combatCapability != null) f];
      final taken = {
        for (final x in bot.state.units) if (x.id != shooter) x.position,
        for (final b in bot.state.buildings) b.position,
      };
      bool safe(Position p) =>
          bot.state.map.isValidPosition(p) &&
          bot.state.map.getTile(p).isWalkable &&
          !taken.contains(p) &&
          foes.every((f) => Bot.distance(f.position, p) > f.combatCapability!.attackRange);
      final forts = <(String, String, Position, int)>[
        for (final b in bot.state.buildings)
          if (sides.contains(b.ownerID) && (b.type == BuildingType.fortress || b.type == BuildingType.defensiveTower))
            (b.type.name, b.ownerID, b.position, _nearFort),
      ];
      final men = <(String, String, Position, int)>[
        for (final f in foes)
          if (watched.contains(f.id)) (f.type.name, f.ownerID, f.position, _near),
      ];
      // Every other shooter takes the forts first, the rest the guards, so that both are shot at.
      final targets = turn.isEven ? [...men, ...forts] : [...forts, ...men];
      final range = u.combatCapability!.attackRange;
      (String, String, Position, int)? done;
      for (final target in targets) {
        // From as far as the shot reaches first.
        for (var n = range; n > 0 && done == null; n--) {
          for (var dx = -n; dx <= n && done == null; dx++) {
            final dy = n - dx.abs();
            for (final p in [Position(x: target.$3.x + dx, y: target.$3.y + dy), Position(x: target.$3.x + dx, y: target.$3.y - dy)]) {
            if (done != null || !safe(p)) continue;
            final kept = bot.state;
            bot.state = kept.copyWith(units: [for (final x in kept.units) x.id == shooter ? x.copyWith(position: p) : x]);
            if (bot.run(Attack(me, shooter, target.$3))) {
              done = target;
            } else {
              bot.state = kept;
            }
            }
          }
        }
        if (done != null) break;
      }
      if (done != null) {
        hit.add(done);
        (from[done.$3] ??= []).add(bot.unit(shooter)!.position);
      }
    }
    if (bot.state.isGameOver) break;
    final before = {for (final u in bot.state.units) if (u.ownerID != me) u.id: (u.ownerID, u.position)};
    final start = recorder.linesSoFar.length;
    var after = bot.state;
    for (final step in bot.orchestrator.runAiPlayersSteps(bot.state)) {
      after = step;
    }
    final orders = [
      for (final line in recorder.linesSoFar.sublist(start))
        if (line.startsWith('{"e":"cmd"')) (jsonDecode(line) as Map<String, dynamic>)['c'] as Map<String, dynamic>
    ];
    final struck = {for (final c in orders) if (c['type'] == 'attack') c['unitId'] as String};
    // (aircraft strike from their base and do not move: their strike answers only where it falls on the shooter or
    // beside what was hit)
    final flown = [
      for (final c in orders)
        if (c['type'] == 'airAttack') (Position(x: c['x'] as int, y: c['y'] as int), (c['unitIds'] as List).cast<String>())
    ];
    final now = {for (final u in after.units) u.id: u.position};
    for (final (what, owner, at, near) in hit.toSet()) {
      final flew = {
        for (final (target, units) in flown)
          if ([at, ...?from[at]].any((p) => Bot.distance(p, target) <= near)) ...units
      };
      final answered = before.entries.any((e) =>
          e.value.$1 == owner &&
          Bot.distance(e.value.$2, at) <= near &&
          (struck.contains(e.key) ||
                  flew.contains(e.key) || (now[e.key] != null && now[e.key] != e.value.$2)));
      final alone = !before.values.any((v) => v.$1 == owner && Bot.distance(v.$2, at) <= near);
      if (!answered && !alone) silent.add('round ${bot.state.turn}: $what at ${at.x},${at.y}');
    }
    bot.state = TurnService.finishRound(after);
    bot.state = bot.state.copyWith(units: [for (final u in bot.state.units) if (!restIds.contains(u.id)) u, ...rest]);
  }
  recorder.stop();
  return silent;
}

const _near = 3, _nearFort = 5;
