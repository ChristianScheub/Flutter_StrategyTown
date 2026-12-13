import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';

/// Plays AI-only rounds (no files, so it also compiles with dart2js and runs
/// under node, where `node --cpu-prof` shows where the computer players spend
/// their time). The last rounds are timed.
///
///   dart compile js -O1 --no-minify tool/ai_prof.dart -o /tmp/ai_prof.js
///   node --cpu-prof /tmp/ai_prof.js
void main() {
  TurnOrchestrator.verbose = false;
  GameRng.seed(7);
  final c = ProviderContainer();
  c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 4, distance: StartDistance.medium);
  final notifier = c.read(gameStateProvider.notifier);
  final ctl = c.read(gameControllerProvider);
  final ids = c.read(gameStateProvider).playerManager.playerIds.toList();
  const levels = ['medium', 'medium', 'hard', 'medium'];
  for (var i = 0; i < ids.length; i++) {
    final level = AiDifficulty.byName(levels[i]) ?? AiDifficulty.easy;
    notifier.setAiPlayerProfile(ids[i], level.profile);
  }
  RuleBasedAgent.measure = true;
  final w = Stopwatch()..start();
  for (var t = 0; t < 110; t++) {
    if (c.read(gameStateProvider).isGameOver) break;
    ctl.endTurn();
    if (t >= 100) print('round ${t + 1}: ${w.elapsedMilliseconds} ms total so far');
  }
  final s = c.read(gameStateProvider);
  final names = RuleBasedAgent.timings.keys.toList()..sort((a, b) => RuleBasedAgent.timings[b]!.compareTo(RuleBasedAgent.timings[a]!));
  for (final n in names) {
    print('  ${n.padRight(12)} ${(RuleBasedAgent.timings[n]! / 1000).round()} ms');
  }
  print('units ${s.units.length} buildings ${s.buildings.length} checksum ${GameRecorder.checksum(s)} total ${w.elapsedMilliseconds} ms');
}
