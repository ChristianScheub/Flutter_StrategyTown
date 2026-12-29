import '../models/game/game_state.dart';
import '../models/map/position.dart';

/// A game that has been set up and is ready to be played: the state, which records the level and play style of every
/// computer player that has its own (`GameState.aiLevels`, `aiStyles`), and where the camera should look. The one
/// thing that enters the notifier (`adoptGame`): a started game, a loaded game, a replay.
final class StartedGame {
  const StartedGame({required this.state, this.focus});

  final GameState state;

  /// Where the screen should look first (null: the state's own camera).
  final Position? focus;
}
