import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_memory.dart';
import 'package:game_core/src/agents/rule_based/diplomacy_module.dart';
import 'package:game_core/src/agents/rule_based/strategy_knobs.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

/// Plays a short game and hands the state to [visit] every [every] rounds.
void sample(
    {required int seed,
    required int players,
    required List<String> levels,
    required int turns,
    int from = 8,
    int every = 12,
    required void Function(GameState s, List<String> ids, int i) visit}) {
  TurnOrchestrator.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: players, distance: StartDistance.near);
  final notifier = c.read(gameStateProvider.notifier);
  final ctl = c.read(gameControllerProvider);
  final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
  for (var i = 0; i < ids.length; i++) {
    final level = AiDifficulty.byName(levels[i % levels.length])!;
    notifier.setAiPlayerProfile(ids[i], level.profile);
    if (!level.profile.handicap.isNone) {
      notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), ids[i], level.profile.handicap));
    }
  }
  var n = 0;
  for (var t = 0; t < turns; t++) {
    final s = c.read(gameStateProvider);
    if (s.isGameOver) break;
    if (t >= from && (t - from) % every == 0) visit(s, ids, n++);
    ctl.endTurn();
  }
  c.dispose();
}

void main() {
  setUp(() => GameRng.seed(1));

  group('the factors and the answer agree', () {
    final knobSets = [
      StrategyKnobs.neutral,
      const StrategyKnobs(pacts: -0.8, alliances: -0.8),
      const StrategyKnobs(pacts: 0.7, alliances: 0.7, aggression: 0.5),
    ];
    final levelNames = ['veryEasy', 'easy', 'medium', 'hardRules', 'mediumEnhanced', 'mediumNext'];
    var compared = 0;
    var yes = 0, vetoed = 0;
    var kindsSeen = <String>{};

    for (final seed in [3, 11, 52]) {
      test('seed $seed: every answer of every AI is what its factors say', () {
        // Wars and alliances are set up by hand now and then, so that every
        // branch is reached (a short game is mostly at peace).
        sample(
            seed: seed,
            players: 3,
            turns: 110,
            levels: [levelNames[seed % 6], levelNames[(seed + 2) % 6], levelNames[(seed + 4) % 6]],
            visit: (s0, ids, n) {
              final variants = <GameState>[s0];
              final a = ids[0], b = ids[1], c = ids[2];
              GameState rel(GameState s, String x, String y, DiplomaticStatus st, int since) =>
                  s.copyWith(diplomacy: s.diplomacy.withRelation(x, y, Relation(st, since: since)));
              variants.add(rel(s0, a, b, DiplomaticStatus.war, s0.turn - 3));
              variants.add(rel(s0, a, b, DiplomaticStatus.war, s0.turn - 30));
              variants.add(rel(rel(s0, a, b, DiplomaticStatus.war, s0.turn - 30), a, c, DiplomaticStatus.war, 1));
              variants.add(rel(rel(s0, b, c, DiplomaticStatus.war, 1), a, c, DiplomaticStatus.war, 1));
              variants.add(rel(s0, a, b, DiplomaticStatus.alliance, s0.turn - 5));
              variants.add(rel(rel(s0, a, b, DiplomaticStatus.alliance, 1), b, c, DiplomaticStatus.war, 1));
              variants.add(s0.copyWith(diplomacy: s0.diplomacy.copyWith(traitors: {b})));
              for (final s in variants) {
                for (final me in ids) {
                  final mem = AiMemory()
                    ..knobs = knobSets[(n + ids.indexOf(me)) % knobSets.length]
                    ..lastWarTurn = (n * 7) % 60;
                  final profile = AiDifficulty.byName(levelNames[(seed + ids.indexOf(me) * 2) % 6])!.profile;
                  for (final other in ids.where((o) => o != me)) {
                    for (final kind in const [ProposalKind.peace, ProposalKind.pact, ProposalKind.alliance]) {
                      final now = DiplomacyModule.prognosis(s, me, other, kind, profile: profile, memory: mem);
                      final where = 'round ${s.turn} $me<-$other ${kind.name} (${now.why})';
                      // The numbers say the same as the yes: a veto is a no, else the sum decides.
                      expect(now.yes, !now.vetoed && now.sum > DiplomacyAnswer.threshold, reason: where);
                      compared++;
                      if (now.yes) yes++;
                      if (now.vetoed) vetoed++;
                      kindsSeen.add('${kind.name}:${now.yes}:${now.vetoed}');
                    }
                  }
                }
              }
            });
      });
    }

    tearDownAll(() {
      print('compared $compared answers ($yes yes, $vetoed vetoed); branches $kindsSeen');
      expect(compared, greaterThan(2000));
    });

    test('the factor table adds up to the answer', () {
      final s = GameState.empty();
      final a = DiplomacyAnswer(yes: true, why: 'x', factors: const [DiplomacyFactor('a', 30), DiplomacyFactor('b', -10)]);
      expect(a.sum, 20);
      expect(a.chance, 'likely yes');
      const close = DiplomacyAnswer(yes: false, why: 'x', factors: [DiplomacyFactor('a', -4)]);
      expect(close.chance, 'unsure');
      expect(s.turn, 1);
    });
  });
}
