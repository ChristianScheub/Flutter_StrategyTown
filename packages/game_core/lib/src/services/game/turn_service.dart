import 'package:game_core/src/ports/computer_round.dart';
import 'package:game_core/src/commands/end_of_round.dart';
import 'package:game_core/src/commands/game_recorder.dart';
import 'package:game_core/src/models/ai/ai_difficulty.dart';
import 'package:game_core/src/models/ai/ai_setting.dart';
import 'package:game_core/src/models/game/game_state.dart';
import 'package:game_core/src/ports/computer_players.dart';
import 'package:game_core/src/ports/missing_computer_players.dart';
import 'package:game_core/src/services/game/base_game_service.dart';
import 'package:game_core/src/services/game/default_players.dart';
import 'package:game_core/src/services/game/selection.dart';

/// Ends a round: AI players act, towers fire, then the round advances
/// (resources are collected once for everyone and all units get their action
/// points back).
class TurnService extends BaseGameService {
  TurnService(super.notifier);

  ComputerPlayers? _players;

  /// The computer players of this game, made when one first has to move or is told something. The stand-in for a
  /// missing installation is not kept, so that a later one still counts.
  ComputerPlayers get computerPlayers {
    final kept = _players;
    if (kept != null) return kept;
    final made = createComputerPlayers();
    if (made is! MissingComputerPlayers) _players = made;
    return made;
  }

  /// What the tools ask of them; null when there are none yet or somebody else fills the port. Asking makes none.
  TurnOrchestrator? get _central {
    final players = _players;
    return players is TurnOrchestrator ? players : null;
  }

  TurnOrchestrator? _made() {
    computerPlayers;
    return _central;
  }

  /// The level and style of computer players whose seat has none; not saved.
  AiSetting defaultSetting = const AiSetting(AiDifficulty.easy);

  /// Phase each AI player chose in its latest turn (for debugging).
  Map<String, String> get aiPhases => _central?.phases ?? const {};
  Map<String, String> get aiDoctrines => _central?.doctrines ?? const {};
  Map<String, RuleBasedAgent> get ruleAgents => _central?.ruleAgents ?? const {};
  Map<String, RuleBasedAgent> get allRuleLogic => _central?.allRuleLogic ?? const {};

  AiProfile get aiProfile => _central?.profile ?? defaultSetting.profile;

  void setAiProfile(AiProfile profile) {
    defaultSetting = profile.setting;
    _made()?.setProfile(profile);
  }

  /// The default setting from now on. A computer player is made anew only if its level or style differ then.
  void setAiSetting(AiSetting setting) {
    defaultSetting = setting;
    _central?.setDefaultProfile(setting.profile);
  }

  /// [playerId] plays what the state records for it again, whatever dials a tool had given it.
  void forgetDials(String playerId) => _central?.forgetDials(playerId);

  /// The dials [playerId] plays with; without computer players of our own, those of the level the state records.
  AiProfile aiProfileOf(String playerId) =>
      _central?.profileOf(state, playerId) ??
      (AiSetting.resolve(state.aiLevels[playerId], style: state.aiStyles[playerId]) ?? defaultSetting).profile;

  void setAiPlayerProfile(String playerId, AiProfile profile) => _made()?.setPlayerProfile(playerId, profile);

  /// Forget agent memory (new game or loaded game).
  void reset() => _players?.reset();

  /// A computer player of [setting] plays the side of [playerId] for this round's
  /// turn (a human who handed over their side). Changes the state like any turn.
  void playSide(String playerId, AiSetting setting) {
    if (state.isGameOver) return;
    // A person's turn began with the round: handing the side over must not end the patrols they just ordered.
    final begun = state.playerManager.getPlayer(playerId)?.isAI ?? false ? ComputerRound.beginTurn(state, playerId) : state;
    updateState(ComputerRound.turn(begun, computerPlayers, playerId, setting));
  }

  /// The human plays [playerId] again.
  void releaseSide(String playerId) => computerPlayers.handBack(playerId);

  Iterable<GameState> _computerRound(GameState start) => ComputerRound.steps(start, computerPlayers, defaultSetting);

  void nextTurn() {
    if (state.isGameOver) return;
    final next = finishRound(_computerRound(state).last, recordRound: true);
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
    for (final step in _computerRound(start)) {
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
