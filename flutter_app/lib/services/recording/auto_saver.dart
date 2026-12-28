import 'package:game_core/game_core.dart';

/// Decides when the game is saved by itself, and saves it. The game screen calls
/// [tick] after every round, when the app goes to the background, before the
/// game is left and on a timer (for a round that takes long). Nothing is saved
/// for a game that is over or has not started, or when it is still the game
/// saved last.
class AutoSaver {
  AutoSaver({
    required this.read,
    required this.save,
    this.beside,
    bool Function(GameState state)? isOver,
  }) : _isOver = isOver ?? ((state) => state.isGameOver);

  /// The game as it is now.
  final GameState Function() read;

  /// Writes the game (with its recording); true if it worked.
  final Future<bool> Function(GameState state) save;

  /// What is saved with the game but is not part of its state (orders, blueprints), as a text to compare.
  final String Function()? beside;

  final bool Function(GameState state) _isOver;

  /// The game as it was saved last (a [GameState] does not change: another object is another moment).
  GameState? _saved;
  String? _savedBeside;

  /// The save that is being written, if any.
  Future<bool>? _running;

  bool _closed = false;

  /// Saves if there is something new ([force]: also if not). Returns whether a save was made. While a save is being
  /// written the next one waits for it and then takes the game of that moment, so an older game is never written over a
  /// newer one, and several who wait make one save.
  Future<bool> tick({bool force = false}) async {
    while (_running != null) {
      try {
        await _running;
      } catch (_) {} // its own caller gets the error
    }
    if (_closed) return false;
    final state = read();
    if (_isOver(state) || state.playerManager.playerIds.isEmpty) return false;
    final extra = beside?.call();
    if (identical(state, _saved) && extra == _savedBeside && !force) return false;
    final running = _running = save(state);
    final bool ok;
    try {
      ok = await running;
    } finally {
      _running = null;
    }
    if (ok) {
      _saved = state;
      _savedBeside = extra;
    }
    return ok;
  }

  /// Forgets the last save (a new or a loaded game).
  void reset() => _saved = null;

  /// The game screen is gone: who still waits saves nothing.
  void close() => _closed = true;
}
