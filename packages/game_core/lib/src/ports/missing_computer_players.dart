import '../models/ai/ai_setting.dart';
import '../models/game/game_state.dart';
import 'computer_players.dart';

/// Stands in while nobody has filled the port: it forgets and hands back like any other, and refuses to play.
final class MissingComputerPlayers implements ComputerPlayers {
  const MissingComputerPlayers();

  @override
  GameState playTurn(GameState state, String playerId, AiSetting setting) =>
      throw StateError('No computer players installed: call ComputerPlayers.install at start-up.');

  @override
  void handBack(String playerId) {}

  @override
  void reset() {}
}
