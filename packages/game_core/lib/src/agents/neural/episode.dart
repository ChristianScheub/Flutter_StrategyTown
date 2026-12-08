import 'package:riverpod/riverpod.dart';

import '../../models/buildings/building.dart';
import '../../models/game/game_setup.dart';
import '../../models/game/game_state.dart';
import '../../models/game_rng.dart';
import '../../models/units/unit.dart';
import '../../services/controlService/game_controller.dart';
import '../../services/controlService/init_game_for_gui_service.dart';
import '../../services/game/game_state_notifier.dart';
import '../rule_based/ai_difficulty.dart';
import '../rule_based/ai_view.dart';
import '../turn_orchestrator.dart';
import 'mlp.dart';
import 'neural_agent.dart';

/// The result of one game of a network against a rule AI.
class EpisodeResult {
  /// 1 won, -1 lost, 0 undecided when the round limit came.
  final int outcome;
  final int turns;

  /// From -1 (lost) to +1.2 (won fast): the outcome, and if undecided how well it stood.
  final double fitness;

  const EpisodeResult(this.outcome, this.turns, this.fitness);
}

/// How well [me] stands against [them]: cities and army, from -1 to 1.
double standing(GameState s, String me, String them) {
  int cities(String id) =>
      s.buildings.where((b) => b.ownerID == id && b.type == BuildingType.cityCenter).length;
  double army(String id) => s.units
      .where((u) => u.ownerID == id && u.isCombatUnit && u.type != UnitType.commander)
      .fold(0.0, (a, u) => a + AiView.strengthOf(u));
  final c1 = cities(me), c2 = cities(them);
  final a1 = army(me), a2 = army(them);
  return 0.6 * (c1 - c2) / (c1 + c2 + 1) + 0.4 * (a1 - a2) / (a1 + a2 + 1);
}

/// Plays one game of [network] against a rule AI of level [opponent] and
/// scores it. The network sits inside the player's [NeuralAgent], exactly as
/// it does when it plays for real. Runs in whatever isolate calls it (a
/// trainer calls it in many at once).
EpisodeResult playEpisode({
  required Mlp network,
  required AiDifficulty opponent,
  required int seed,
  int slot = 0,
  int maxTurns = 200,
  StartDistance distance = StartDistance.near,
}) {
  TurnOrchestrator.verbose = false;
  GameRng.seed(seed);
  final c = ProviderContainer();
  try {
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 2, distance: distance);
    final me = slot == 0 ? 'ai_player_1' : 'ai_player_2';
    final them = slot == 0 ? 'ai_player_2' : 'ai_player_1';
    final notifier = c.read(gameStateProvider.notifier);
    notifier.setAiPlayerProfile(them, opponent.profile);
    notifier.setAiPlayerProfile(me, AiDifficulty.hard.profile);
    neuralOverride = network;
    final ctl = c.read(gameControllerProvider);
    for (var i = 0; i < maxTurns && !c.read(gameStateProvider).isGameOver; i++) {
      ctl.endTurn();
    }
    final s = c.read(gameStateProvider);
    var outcome = 0;
    if (s.isGameOver) outcome = s.winnerIds.contains(me) ? 1 : -1;
    final speed = outcome == 1 ? 0.2 * (1 - s.turn / maxTurns) : 0.0;
    final fitness = outcome == 0 ? 0.8 * standing(s, me, them) : outcome + speed;
    return EpisodeResult(outcome, s.turn, fitness);
  } finally {
    neuralOverride = null;
    c.dispose();
  }
}
