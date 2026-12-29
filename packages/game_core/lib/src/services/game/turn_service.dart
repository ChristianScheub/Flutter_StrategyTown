import 'package:game_core/src/agents/agents.dart';
import 'package:game_core/src/commands/end_of_round.dart';
import 'package:game_core/src/commands/game_recorder.dart';
import 'package:game_core/src/models/game/game_state.dart';
import 'package:game_core/src/services/game/base_game_service.dart';
import 'package:game_core/src/services/game/selection.dart';

/// Ends a round: AI players act, towers fire, then the round advances
/// (resources are collected once for everyone and all units get their action
/// points back).
class TurnService extends BaseGameService {
  TurnService(super.notifier);

  final TurnOrchestrator _orchestrator = TurnOrchestrator();

  /// Phase each AI player chose in its latest turn (for debugging).
  Map<String, String> get aiPhases => _orchestrator.phases;
  Map<String, String> get aiDoctrines => _orchestrator.doctrines;
  Map<String, RuleBasedAgent> get ruleAgents => _orchestrator.ruleAgents;
  Map<String, RuleBasedAgent> get allRuleLogic => _orchestrator.allRuleLogic;

  AiProfile get aiProfile => _orchestrator.profile;

  void setAiProfile(AiProfile profile) => _orchestrator.setProfile(profile);
  AiProfile aiProfileOf(String playerId) => _orchestrator.profileOf(playerId);
  void setAiPlayerProfile(String playerId, AiProfile profile) =>
      _orchestrator.setPlayerProfile(playerId, profile);

  /// Forget agent memory (new game or loaded game).
  void reset() => _orchestrator.reset();

  /// The computer logic [profile] plays the side of [playerId] for this round's
  /// turn (a human who handed over their side). Changes the state like any turn.
  void playSide(String playerId, AiProfile profile) {
    if (state.isGameOver) return;
    updateState(_orchestrator.playPlayer(state, playerId, profile: profile));
  }

  /// The human plays [playerId] again.
  void releaseSide(String playerId) => _orchestrator.releasePlayer(playerId);

  void nextTurn() {
    if (state.isGameOver) return;
    final next = finishRound(_orchestrator.runAiPlayers(state), recordRound: true);
    updateState(next);
    setSelection(Selection.none);
  }

  /// How long the screen gets before the first step of a round in steps: one
  /// frame, so that the answer to the tap is drawn before the work begins.
  static Duration firstBreath = const Duration(milliseconds: 16);

  /// How long each later pause of a round in steps is. Zero hands the event loop
  /// what waits (input, a frame that is due) and goes on at once, so the pauses
  /// cost no time of their own (a browser may round a zero timer up to 4 ms).
  static Duration breath = Duration.zero;

  /// How much work a round in steps does before it pauses again (checked after
  /// each computer player, so a pause comes after the player that fills the
  /// slice): input waits no longer than about this, or one player's turn.
  static Duration slice = const Duration(milliseconds: 50);

  /// The same round as [nextTurn], but each computer player moves in a step of
  /// its own, with pauses for the screen: one before the first step, so that the
  /// screen answers the tap at once, then one whenever the work since the last
  /// pause adds up to [slice] or more, so that it keeps drawing instead of
  /// standing still for the whole round. The result is the same state as
  /// [nextTurn] gives.
  Future<void> nextTurnAsync() async {
    final start = state;
    if (start.isGameOver) return;
    await Future<void>.delayed(firstBreath);
    final worked = Stopwatch()..start();
    var current = start;
    for (final step in _orchestrator.runAiPlayersSteps(start)) {
      current = step;
      if (worked.elapsed >= slice) {
        await Future<void>.delayed(breath);
        worked.reset();
      }
    }
    updateState(finishRound(current, recordRound: true));
    setSelection(Selection.none);
  }

  /// [EndOfRound.finish], with the line that tells the recorder of a finished round.
  static GameState finishRound(GameState state, {bool recordRound = false}) {
    if (recordRound) GameRecorder.active?.endRound(state);
    return EndOfRound.finish(state);
  }

  /// [EndOfRound.withRoundStats].
  static GameState withRoundStats(GameState state, int round) => EndOfRound.withRoundStats(state, round);
}
