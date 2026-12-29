import '../models/ai/ai_setting.dart';
import '../models/game/game_state.dart';
import '../ports/computer_players.dart';
import '../rules/air/air_orders.dart';
import 'command_executor.dart';
import 'game_command.dart';

/// The round of the computer players: a rule of time, not of thinking. All of them act in the same round with the same
/// action points as a human; the order rotates each round so that nobody always moves first, and a player who is out is
/// skipped.
abstract final class ComputerRound {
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
      current = players.playTurn(beginTurn(current, id), id, setting);
      yield current;
    }
  }

  /// The patrols and reveals of [id] end as its turn begins (a command, so that a replay ends them here too).
  static GameState beginTurn(GameState state, String id) =>
      AirOrders.hasSomethingToEnd(state, id) ? executeCommand(state, BeginTurn(id)).state : state;
}
