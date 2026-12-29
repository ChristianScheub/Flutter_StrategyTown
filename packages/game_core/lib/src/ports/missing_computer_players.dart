import '../models/ai/ai_setting.dart';
import 'computer_players.dart';
import 'player_session.dart';

/// Stands in while nobody has filled the port: it forgets and hands back like any other, and refuses to play.
final class MissingComputerPlayers implements ComputerPlayers {
  const MissingComputerPlayers();

  @override
  void playTurn(PlayerSession session, AiSetting setting) =>
      throw StateError('No computer players installed: call ComputerPlayers.install at start-up.');

  @override
  void handBack(String playerId) {}

  @override
  void reset() {}
}
