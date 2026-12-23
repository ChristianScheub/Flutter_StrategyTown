import 'package:game_core/game_core.dart';

/// Decides when the game is saved by itself, and saves it. The game screen calls
/// [tick] on a timer (every 15 minutes) and when the app goes to the background;
/// nothing is saved for a game that is over, for a game that has not started, or
/// when the round is still the one saved last.
class AutoSaver {
  AutoSaver({
    required this.read,
    required this.save,
    this.minGap = const Duration(minutes: 2),
    DateTime Function()? clock,
    bool Function(GameState state)? isOver,
  })  : _clock = clock ?? DateTime.now,
        _isOver = isOver ?? ((state) => state.isGameOver);

  /// The game as it is now.
  final GameState Function() read;

  /// Writes the game (with its recording); true if it worked.
  final Future<bool> Function(GameState state) save;

  /// A tick closer than this to the last save (a short trip to the background
  /// and back) saves nothing.
  final Duration minGap;

  final DateTime Function() _clock;
  final bool Function(GameState state) _isOver;

  int? _savedRound;
  DateTime? _savedAt;

  /// The save that is being written, if any.
  Future<bool>? _running;

  /// The round of the last autosave (none yet: null).
  int? get savedRound => _savedRound;

  /// Saves if there is something new. [force]: also inside [minGap]. Returns
  /// whether a save was made. While a save is being written another tick does
  /// nothing (the app going to the background says so twice); a forced one
  /// waits for it and then saves.
  Future<bool> tick({bool force = false}) async {
    while (_running != null) {
      if (!force) return false;
      try {
        await _running;
      } catch (_) {} // its own caller gets the error
    }
    final state = read();
    if (_isOver(state) || state.playerManager.playerIds.isEmpty) return false;
    if (_savedRound == state.turn && !force) return false;
    final at = _savedAt;
    if (!force && at != null && _clock().difference(at) < minGap) return false;
    final running = _running = save(state);
    final bool ok;
    try {
      ok = await running;
    } finally {
      _running = null;
    }
    if (ok) {
      _savedRound = state.turn;
      _savedAt = _clock();
    }
    return ok;
  }

  /// Forgets the last save (a new or a loaded game).
  void reset() {
    _savedRound = null;
    _savedAt = null;
  }
}
