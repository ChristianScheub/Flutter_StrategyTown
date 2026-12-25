import 'package:game_core/game_core.dart';

/// The game as the player whose turn it is knows it ([Perception.of]), followed
/// from command to command as the computer players do ([PerceptionTracker]):
/// with fog of war a fresh look after every command of an order took far longer
/// than the command itself late in a game. The same game asked again gets the
/// same answer.
///
/// The tracker only sees where things stand at each look, and several commands
/// may lie between two looks: a new one is started when a memory of the
/// player's side changed (a building seen on the way and no longer in sight) or
/// a player gave up (who is still in).
class KnownGame {
  PerceptionTracker? _tracker;

  /// The memories of the side and who was still playing at the last look.
  List<FogMemory?> _memories = const [];
  List<bool> _active = const [];

  GameState of(GameState state) {
    final player = state.currentPlayerId;
    final memories = [for (final id in Vision.sideOf(state, player)) state.fogMemory[id]];
    final active = [for (final p in state.playerManager.players.values) p.isActive];
    var tracker = _tracker;
    if (tracker == null || tracker.player != player || !_same(memories, _memories) || !_same(active, _active)) {
      tracker = _tracker = PerceptionTracker(player);
    }
    _memories = memories;
    _active = active;
    return tracker.of(state);
  }

  static bool _same(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }
}
