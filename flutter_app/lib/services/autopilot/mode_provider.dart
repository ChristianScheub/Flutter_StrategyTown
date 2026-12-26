import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import 'hub_provider.dart';
import 'mode_runner.dart';

/// How long a picture of the map stands while rounds run on their own: rounds that follow each other more closely than
/// this share one (zero: one for every round).
final mapRedrawInRunsProvider = Provider<Duration>((ref) => const Duration(seconds: 1));

/// The full mode of the human player (see [ModeRunner]).
final modeRunnerProvider = ChangeNotifierProvider<ModeRunner>((ref) {
  final hub = ref.read(autopilotHubProvider);
  return ModeRunner(
    read: () => ref.read(gameStateProvider),
    settings: () => hub.settings,
    setSettings: hub.update,
    playSide: (me, full) => ref.read(gameControllerProvider).playSide(me, full.level, doctrine: full.doctrine),
    releaseSide: (me) => ref.read(gameControllerProvider).releaseSide(me),
    endTurn: () => ref.read(gameControllerProvider).endTurnAsync(),
    // The rounds that run on their own end at once: the end of a round begins with a pause of one frame
    // ([TurnService.firstBreath]) that shows the moves. A pause of its own here drew the whole screen a second time.
    pace: Duration.zero,
  );
});
