import '../commands/command_executor.dart';
import '../commands/game_command.dart';
import '../models/ai/ai_setting.dart';
import '../models/engine_log.dart';
import '../models/game/game_state.dart';
import '../models/game/objective_state.dart';
import '../rules/air/air_orders.dart';
import 'computer_players.dart';
import 'missing_computer_players.dart';
import 'player_session.dart';

/// The round of the computer players: a rule of time, not of thinking. All of them act in the same round with the same
/// action points as a human; the order rotates each round so that nobody always moves first, and a player who is out is
/// skipped.
abstract final class ComputerRound {
  /// How many times a computer player threw while playing its turn (for the tools and tests).
  static int agentErrors = 0;

  /// One state after each computer player of [state] has moved (the state given when there is none), so that a caller
  /// can leave the screen time to draw between two of them. A player plays on the level and play style [state] records
  /// for it, else on [fallback].
  static Iterable<GameState> steps(GameState state, ComputerPlayers players, AiSetting fallback) sync* {
    final ids = state.playerManager.allPlayers
        .where((p) => p.isAI && !state.isEliminated(p.id))
        .map((p) => p.id)
        .toList();
    if (ids.isEmpty) {
      yield state;
      return;
    }
    final start = state.turn % ids.length;
    var current = state;
    for (var i = 0; i < ids.length; i++) {
      final id = ids[(start + i) % ids.length];
      final setting = AiSetting.resolve(state.aiLevels[id], style: state.aiStyles[id]) ?? fallback;
      current = turn(beginTurn(current, id), players, id, setting);
      yield current;
    }
  }

  /// One turn of [id]: opens its session, asks [players] to play it and returns the game after it. A player that throws
  /// never blocks the round for everyone else: what it has done so far stays. Only a missing installation throws.
  static GameState turn(GameState state, ComputerPlayers players, String id, AiSetting setting) {
    final session = PlayerSession(state, id, ignoresFog: state.scenario?.seats[id] == SeatRole.directed);
    try {
      // Until the executor of the orders is built (stage 5d), a directed side is not played, and says so.
      if (state.scenario?.seats[id] == SeatRole.directed) {
        throw UnimplementedError('$id is directed by its mission, and nothing plays such a side yet');
      }
      players.playTurn(session, setting);
    } catch (e, st) {
      if (players is MissingComputerPlayers) rethrow;
      agentErrors++;
      engineLog('AI player $id failed: $e\n$st');
    }
    return session.real;
  }

  /// The patrols and reveals of [id] end as its turn begins (a command, so that a replay ends them here too).
  static GameState beginTurn(GameState state, String id) =>
      AirOrders.hasSomethingToEnd(state, id) ? executeCommand(state, BeginTurn(id)).state : state;
}
