import '../models/game/game_state.dart';
import '../models/game/objective_state.dart';
import '../models/game/player.dart';
import 'action_result.dart';
import 'capital_rules.dart';

/// Giving up (docs/concept/capital): the one way a person leaves a game that still runs.
///
///  * The last person in the game gives up: the game is over, a defeat. Nothing else changes, so the app can take it back.
///  * Other people play on: whoever holds the captured capital of the one who leaves gets the realm at once (see
///    [CapitalRules]); without such a countdown the computer plays the country from now on.
///  * A mission is failed.
///
/// A computer player never gives up.
class SurrenderRules {
  SurrenderRules._();

  /// The first round in which there is something to give up.
  static const int firstRound = 2;

  static bool canGiveUp(GameState state, String playerId) {
    final mission = state.scenario?.objectives;
    if (mission != null && mission.side != playerId) return false;
    return state.turn >= firstRound &&
        (mission != null || state.playerManager.playerCount > 1) &&
        state.isHumanPlayer(playerId) &&
        !state.isGameOver &&
        !state.isEliminated(playerId);
  }

  /// The other people still in the game, in the order of the players, the one after [playerId] first.
  static List<String> others(GameState state, String playerId) {
    final ids = state.playerManager.playerIds;
    final at = ids.indexOf(playerId);
    return [
      for (var i = 1; i < ids.length; i++)
        if (state.isHumanPlayer(ids[(at + i) % ids.length]) && !state.isEliminated(ids[(at + i) % ids.length]))
          ids[(at + i) % ids.length],
    ];
  }

  /// Who gets the realm of [playerId] at once when it gives up while others play on; null: the computer takes over.
  static String? heir(GameState state, String playerId) =>
      others(state, playerId).isEmpty ? null : CapitalRules.heirOf(state, playerId);

  static ActionResult giveUp(GameState state, String playerId) {
    if (!canGiveUp(state, playerId)) return ActionResult.fail(state, ActionError.cannotAct);
    final scenario = state.scenario;
    final mission = scenario?.objectives;
    if (mission != null) {
      return ActionResult.ok(state.copyWith(
          scenario: scenario!.withObjectives(mission.copyWith(verdict: Verdict(won: false, round: state.turn)))));
    }
    final rest = others(state, playerId);
    if (rest.isEmpty) return ActionResult.ok(_out(state, playerId));
    final passed = CapitalRules.giveIn(state, playerId);
    var next = passed != null ? _out(passed, playerId) : _toComputer(state, playerId);
    if (next.currentPlayerId == playerId) next = next.copyWith(currentPlayerId: rest.first);
    return ActionResult.ok(next);
  }

  static GameState _out(GameState state, String playerId) =>
      state.copyWith(playerManager: state.playerManager.deactivatePlayer(playerId));

  static GameState _toComputer(GameState state, String playerId) {
    final player = state.playerManager.getPlayerOrThrow(playerId);
    // As strong as the other computer players of this game.
    final level = [
      for (final p in state.playerManager.aiPlayers)
        if (state.aiLevels[p.id] != null) state.aiLevels[p.id]!,
    ].firstOrNull;
    return state.copyWith(
      playerManager: state.playerManager.updatePlayer(player.copyWith(type: PlayerType.ai)),
      aiLevels: level == null ? null : {...state.aiLevels, playerId: level},
    );
  }
}
