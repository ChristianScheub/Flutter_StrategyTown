import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

import 'start_era.dart';

/// Print prices by default. Run the K-21 samples explicitly with --reference
/// (the whole ordinary chapter granted) or --long (20 starts in era I).
void main(List<String> args) {
  const tree = TechTree.standard;
  for (final id in ['agi_1', ResearchRules.victoryTech]) {
    print('$id ${tree.byId(id)!.cost}');
  }
  final reference = args.contains('--reference');
  if (!reference && !args.contains('--long')) return;
  final seeded = reference ? SeededResearch.fromArgs([
    '--start-era', '6', '--tech', tree.byId('agi_1')!.requires.join(','),
  ]) : null;
  final count = args.contains('--games') ? int.parse(args[args.indexOf('--games') + 1]) : 20;
  TurnOrchestrator.verbose = false;
  var wins = 0;
  for (var seed = 1; seed <= count; seed++) {
    final c = ProviderContainer();
    try {
      GameRng.seed(seed);
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3, distance: StartDistance.medium, worldStyle: WorldStyle.realistic);
      final notifier = c.read(gameStateProvider.notifier);
      final controller = c.read(gameControllerProvider);
      for (final id in c.read(gameStateProvider).playerManager.playerIds) {
        final profile = AiDifficulty.hardRules.profile;
        notifier.setAiPlayerProfile(id, profile);
        if (!profile.handicap.isNone) {
          notifier.updateState(AiHandicap.applyAtStart(c.read(gameStateProvider), id, profile.handicap));
        }
      }
      final initial = c.read(gameStateProvider).turn;
      int? firstPaid, finalPaid;
      for (var i = 0; i < 600; i++) {
        final start = c.read(gameStateProvider);
        if (start.isGameOver) break;
        if (seeded != null) notifier.updateState(seeded.seed(start));
        controller.endTurn();
        final state = c.read(gameStateProvider);
        for (final r in ResearchRules.raceOf(state).values) {
          if (r.stage >= 1 || r.running?.techId == 'agi_1') firstPaid ??= state.turn - initial;
          if (r.stage == 2 || r.running?.techId == ResearchRules.victoryTech) finalPaid ??= state.turn - initial;
        }
        if (reference && finalPaid != null) break;
      }
      final end = c.read(gameStateProvider);
      final won = end.victoryKind == VictoryKind.research;
      if (won) wins++;
      if (reference) {
        print('seed $seed agi_1 paid $firstPaid, rounds from era VI complete to agi_2 paid ${finalPaid ?? "unreached"}');
      } else {
        print('seed $seed first research victory ${won ? end.turn : "none"}');
      }
    } finally {
      c.dispose();
    }
  }
  if (!reference) print('Research victories $wins/$count');
}
