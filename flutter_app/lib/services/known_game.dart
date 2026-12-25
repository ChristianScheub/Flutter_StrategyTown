import 'package:game_core/game_core.dart';

/// The game as the player whose turn it is knows it ([Perception.of]), followed
/// from command to command as the computer players do ([PerceptionTracker]):
/// with fog of war a fresh look after every command of an order took far longer
/// than the command itself late in a game. The same game asked again gets the
/// same answer.
class KnownGame {
  PerceptionTracker? _tracker;

  GameState of(GameState state) {
    final player = state.currentPlayerId;
    var tracker = _tracker;
    if (tracker == null || tracker.player != player) tracker = _tracker = PerceptionTracker(player);
    return tracker.of(state);
  }
}
