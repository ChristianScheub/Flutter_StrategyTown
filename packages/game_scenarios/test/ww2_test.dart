import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

import 'support/bot.dart';
import 'support/solutions_ww2.dart';

/// Chapter 9 is built but not in the campaign's list yet: its missions are registered here and proven the same way as
/// the others, by a test player that wins each one and by waiting, which wins none.
void main() {
  setUpAll(() {
    Campaign.install();
    for (final m in ww2Missions) {
      ObjectiveLibrary.register(m.id, m.objectives!);
      final start = m.start as PlacedStart;
      Maps.register(start.mapId, SketchWorld(start.rows));
    }
    TurnOrchestrator.verbose = false;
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
}
