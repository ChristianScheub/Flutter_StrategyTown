import 'default_players.dart';
import 'game_state_notifier.dart';

/// For tools and tests: what the central computer players of the running game think, which the engine does not ask.
extension CentralPlayersOfGame on GameStateNotifier {
  /// Fails when somebody else fills the port.
  TurnOrchestrator get centralPlayers => computerPlayers as TurnOrchestrator;
}
