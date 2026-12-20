import '../agents/rule_based/ai_profile.dart';
import '../models/game/game_state.dart';
import '../models/map/position.dart';

/// A game that has been set up and is ready to be played: the state, the AI profile of every computer player
/// that has one of its own (the play styles live only here and in `GameState.aiStyles`, not in the orchestrator's
/// memory), and where the camera should look. The one thing that enters the notifier (`adoptGame`): a started game, a
/// loaded game, a replay.
final class StartedGame {
  const StartedGame({required this.state, this.profiles = const {}, this.focus});

  final GameState state;

  /// Player id to profile; a computer player that is not in it plays the default profile of the game.
  final Map<String, AiProfile> profiles;

  /// Where the screen should look first (null: the state's own camera).
  final Position? focus;
}
