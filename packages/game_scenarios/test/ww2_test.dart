import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions.dart' show at;
import 'support/solutions_ww2.dart';
import 'package:game_ai/internals.dart';

/// Chapter 9: a test player wins each mission and waiting wins none.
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
  setUp(() => GameRng.seed(5));

  test('every side of every mission starts in its era', () {
    for (final m in ww2Missions) {
      final state = Bot.of(m).state;
      for (final player in state.playerManager.players.keys) {
        expect(EraRules.eraOf(state, player), 5, reason: '${m.id} $player');
        final known = state.researchOf(player).completed;
        for (final id in known) {
          expect(known, containsAll(TechTree.standard.byId(id)!.requires), reason: '${m.id} $player $id');
        }
        // No single technology lifts the side into the next era.
        for (final t in TechTree.standard.technologies) {
          final one = state.copyWith(research: {player: PlayerResearch(completed: {...known, t.id, ...t.requires})});
          if (t.requires.every(known.contains)) expect(EraRules.eraOf(one, player), 5, reason: '${m.id} $player after ${t.id}');
        }
      }
    }
  });

  for (final m in ww2Missions) {
    test('${m.id} can be won', () {
      final bot = Bot.of(m);
      final verdict = bot.play(ww2Solutions[m.id]!(), rounds: m.objectives!.roundLimit! + 5);
      print('${m.id}: ${verdict == null ? 'open in ${bot.state.turn}' : '${verdict.won ? 'WON' : 'LOST'} round ${verdict.round} stars ${verdict.stars}'} '
          'stage ${bot.state.scenario!.objectives!.stage} units ${bot.mine().length}');
      expect(verdict?.won, isTrue);
      // Every bonus star can be earned: the test player earns them all in one run.
      expect(verdict?.stars, 1 + m.objectives!.stars.length);
    }, timeout: const Timeout(Duration(minutes: 10)));

    test('${m.id} is not won by waiting', () {
      final bot = Bot.of(m);
      final verdict = bot.play((_) {}, rounds: m.objectives!.roundLimit! + 5);
      expect(verdict?.won ?? false, isFalse);
    }, timeout: const Timeout(Duration(minutes: 10)));
  }

  // The order of mission 8 may be given early or late: the greater wave of the late order can be beaten as well. Its
  // boats arrive in round 14, so the star for the early win is out of reach; the one for the destroyers is not.
  test('ike_08 can be won with the late order', () {
    final m = ww2Missions.firstWhere((x) => x.id == 'ike_08');
    final bot = Bot.of(m);
    final verdict = bot.play(decide(12), rounds: m.objectives!.roundLimit! + 5);
    final progress = bot.state.scenario!.objectives!;
    print('ike_08 late: ${verdict?.won} round ${verdict?.round} stars ${verdict?.stars}');
    expect(progress.fired, containsAll(['late', 'lateBoats']));
    expect(progress.fired, isNot(contains('early')));
    expect(verdict?.won, isTrue);
    final kept = m.objectives!.stars.firstWhere((s) => s.id == 'destroyers');
    expect(kept.when.holds(ObjectiveView(bot.state, progress, verdict!.round)), isTrue);
  }, timeout: const Timeout(Duration(minutes: 10)));

  // What its hint says.
  test('ike_10: bombers reach the bunkers of one beach from each airfield and can move to the others', () {
    final bot = Bot.of(ww2Missions.singleWhere((m) => m.id == 'ike_10'));
    final state = bot.state;
    final bombers = [for (final u in state.units) if (u.ownerID == bot.me && u.type == UnitType.bomber) u];
    final radius = AirFlight.radiusOf(state, bombers.first);
    final bunkers = [for (final b in state.buildings) if (b.ownerID != bot.me && b.position.x == 14) b.position];
    final reached = {
      for (final base in AirBases.positionsOf(state, bot.me))
        base: {for (final b in bunkers) if (base.manhattanDistance(b) <= radius) b},
    };
    expect(reached, {
      at(7, 5): {at(14, 4), at(14, 7)},
      at(7, 18): {at(14, 14), at(14, 17)},
      at(7, 26): {at(14, 24), at(14, 27)},
    });
    expect(bombers.map((u) => u.position).toSet(), {at(7, 18)});
    for (final base in [at(7, 5), at(7, 26)]) {
      expect(AirOrders.relocate(state, bot.me, [for (final u in bombers) u.id], base).error, isNull, reason: '$base');
    }
  });

  // Nobody appears out of nowhere: who comes later is announced and enters over the edge, or was shown waiting. Only
  // paratroopers come down in the middle of the map, with the same notice.
  test('every unit that arrives later comes over the edge with notice, or waits on the map', () {
    for (final m in ww2Missions) {
      final rows = (m.start as PlacedStart).rows;
      final objectives = m.objectives!;
      for (final trigger in objectives.allTriggers) {
        for (final spawn in trigger.then.whereType<Spawn>()) {
          for (final (type, x, y) in spawn.units) {
            if (objectives.waiting.any((w) => w.trigger == trigger.id && w.type == type && w.x == x && w.y == y)) continue;
            expect(trigger.warning, 2, reason: '${m.id} ${trigger.id}');
            if (type == UnitType.paratrooper) continue;
            // The outer ring is sea, where only ships can enter; a column of arrivals is at most a few tiles deep.
            final depth = [x, y, rows.first.length - 1 - x, rows.length - 1 - y].reduce((a, b) => a < b ? a : b);
            final ship = UnitSpecs.of(type).domain == UnitDomain.water;
            expect(depth, inInclusiveRange(ship ? 0 : 1, 3), reason: '${m.id} ${trigger.id} ${type.name} at $x,$y');
          }
        }
      }
    }
  });

  test('an army that waits for its reinforcement names the trigger that brings it', () {
    for (final m in ww2Missions) {
      if (m.objectives!.battle?.waitsFor case final wait?) {
        expect([for (final t in m.objectives!.allTriggers) t.id], contains(wait), reason: m.id);
      }
    }
  });
}
