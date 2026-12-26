import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/blunt.dart';
import 'support/blunt_play.dart';
import 'support/bot.dart';
import 'support/gunner.dart';
import 'support/solutions_ww1.dart';

/// Chapter 8: every mission is won by a test player and not by waiting or by stupid play.
void main() {
  setUpAll(() {
    Campaign.install();
    for (final m in ww1Missions) {
      ObjectiveLibrary.register(m.id, m.objectives!);
      final start = m.start as PlacedStart;
      Maps.register(start.mapId, SketchWorld(start.rows));
    }
    TurnOrchestrator.verbose = false;
  });
  setUp(() => GameRng.seed(5));

  test('every side of every mission starts in era IV', () {
    for (final m in ww1Missions) {
      final state = Bot.of(m).state;
      for (final player in state.playerManager.players.keys) {
        expect(EraRules.eraOf(state, player), 4, reason: '${m.id} $player');
        final known = state.researchOf(player).completed;
        for (final id in known) {
          expect(known, containsAll(TechTree.standard.byId(id)!.requires), reason: '${m.id} $player $id');
        }
        // No single technology lifts the side into the next era.
        for (final t in TechTree.standard.technologies) {
          final one = state.copyWith(research: {player: PlayerResearch(completed: {...known, t.id, ...t.requires})});
          if (t.requires.every(known.contains)) expect(EraRules.eraOf(one, player), 4, reason: '${m.id} $player after ${t.id}');
        }
      }
    }
  });

  for (final m in ww1Missions) {
    test('${m.id} can be won', () {
      final bot = Bot.of(m);
      final verdict = bot.play(ww1Solutions[m.id]!(), rounds: m.objectives!.roundLimit! + 5);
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

  // Charging without a plan wins nothing, whether the commander stays behind or walks after the army.
  for (final m in ww1Missions) {
    test('${m.id} is not won by stupid play', () {
      for (final MapEntry(key: name, value: policy) in const {
        'as one': blunt, 'each for himself': headlong, 'with ships and workers': everyone, 'for the goals': rush, 'workers to the goal': errand,
      }.entries) {
        for (final (commander, play) in [('at home', policy), ('behind', trailing(policy))]) {
          GameRng.seed(5);
          final verdict = Bot.of(m).play(play, rounds: m.objectives!.roundLimit! + 5);
          expect(verdict?.won ?? false, isFalse, reason: '$name, commander $commander: round ${verdict?.round}');
        }
      }
    }, timeout: const Timeout(Duration(minutes: 10)));
  }

  // Guns that only shoot from outside every enemy's reach do not take a defending group apart for free: at the last
  // moment without a loss of their own, two thirds of it still stand.
  for (final (m, groups) in const [
    ('foch_01', ['ridge']),
    ('foch_02', ['column']),
    ('foch_03', ['village']),
    ('foch_04', ['dike', 'post']),
    ('foch_05', ['line', 'battery']),
    ('foch_06', ['first']),
    ('foch_07', ['villages']),
    ('foch_09', ['spear', 'field']),
    ('foch_10', ['argonne', 'garrison', 'general', 'amiens']),
  ]) {
    test('$m: long-range guns alone do not shoot down its defenders for nothing', () {
      final mission = ww1Missions.firstWhere((x) => x.id == m);
      for (final of in groups) {
        GameRng.seed(5);
        final bot = Bot.of(mission);
        int left() {
          final ids = bot.state.scenario!.objectives!.tags[of];
          return bot.state.units.where((u) => ids?.contains(u.id) ?? bot.state.scenario!.factionOf[u.ownerID] == of).length;
        }

        final start = left();
        var free = start;
        expect(start, isPositive, reason: of);
        bot.play((b) {
          sniper(of)(b);
          if (b.state.scenario!.objectives!.lost[b.me] == null) free = left();
        }, rounds: mission.objectives!.roundLimit!);
        expect(free * 3, greaterThanOrEqualTo(start * 2), reason: '$of: $free of $start left without a loss');
      }
    }, timeout: const Timeout(Duration(minutes: 10)));
  }

  test('foch_01: the crossing is judged when the flank corps is there, not while it is only announced', () {
    GameRng.seed(5);
    final bot = Bot.of(ww1Missions.first);
    var announced = 0;
    var arrived = false;
    // The ridge is stormed with everything, nobody stays behind.
    bot.play((b) {
      final objectives = b.state.scenario!.objectives!;
      if (objectives.due.containsKey('flank')) {
        announced++;
        expect(objectives.fired, isNot(contains('cut')));
      }
      if (objectives.fired.contains('flank') && !arrived) {
        arrived = true;
        expect(objectives.fired, contains('cut'));
      }
      headlong(b);
    }, rounds: 45);
    expect(announced, isPositive);
    expect(arrived, isTrue);
  });

  // Nobody appears out of nowhere: who comes later is announced and enters over the edge, or was shown waiting.
  test('every unit that arrives later comes over the edge with notice, or waits on the map', () {
    for (final m in ww1Missions) {
      final rows = (m.start as PlacedStart).rows;
      final objectives = m.objectives!;
      for (final trigger in objectives.allTriggers) {
        for (final spawn in trigger.then.whereType<Spawn>()) {
          for (final (type, x, y) in spawn.units) {
            if (objectives.waiting.any((w) => w.type == type && w.x == x && w.y == y)) continue;
            expect(trigger.warning, 2, reason: '${m.id} ${trigger.id}');
            // The outer ring is sea; a column of arrivals is at most a few tiles deep.
            final depth = [x, y, rows.first.length - 1 - x, rows.length - 1 - y].reduce((a, b) => a < b ? a : b);
            expect(depth, inInclusiveRange(1, 3), reason: '${m.id} ${trigger.id} ${type.name} at $x,$y');
          }
        }
      }
    }
  });

  // Guns wreck houses and airfields: what is to be taken counts as taken when it is gone.
  for (final (m, stage, places) in const [
    ('foch_03', 'village', [(33, 12)]),
    ('foch_07', 'villages', [(22, 7), (22, 19)]),
    ('foch_09', 'flank', [(36, 7)]),
  ]) {
    test('$m: shooting down what is to be taken fulfils its goal', () {
      final mission = ww1Missions.firstWhere((x) => x.id == m);
      final goal = mission.objectives!.stages.firstWhere((x) => x.id == stage).goals.single;
      final state = Bot.of(mission).state;
      final gone = state.copyWith(buildings: [
        for (final b in state.buildings)
          if (!places.contains((b.position.x, b.position.y))) b,
      ]);
      expect(goal.when.holds(ObjectiveView(state, state.scenario!.objectives!, state.turn)), isFalse);
      expect(goal.when.holds(ObjectiveView(gone, gone.scenario!.objectives!, gone.turn)), isTrue);
    });
  }
}
