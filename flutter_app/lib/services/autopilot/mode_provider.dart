import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:game_core/game_core.dart';

import 'hub_provider.dart';
import 'mode_runner.dart';

/// The pause between rounds that run on their own ("Run N rounds"): one frame, so that the screen shows the moves.
const Duration pauseBetweenRounds = Duration(milliseconds: 16);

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
    // The rounds that run on their own: a short pause each, for the screen to draw.
    pace: pauseBetweenRounds,
  );
});
