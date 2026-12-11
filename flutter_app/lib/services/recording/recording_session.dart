import 'package:game_core/game_core.dart';

/// The recording of the game being played, as the player sees it: one running
/// recording of the game since the last start or load, and the texts of the
/// parts before it (a loaded game brings the parts it had when it was saved).
/// Every part starts with its own start line, so each can be played again alone.
class RecordingSession {
  RecordingSession._();

  /// The earlier parts of this game (texts, each ending in a line break).
  static List<String> closed = [];

  /// The recording that runs now (none for a game that is over).
  static GameRecorder? current;

  /// Starts a part at [state]. [previous]: the parts a loaded game brought; a
  /// new game starts without any.
  static void start(GameState state, {List<String>? previous}) {
    current?.stop();
    closed = previous == null ? [] : List<String>.of(previous);
    current = GameRecorder.start(state, notes: {'source': 'app', 'rulesVersion': rulesVersion});
  }

  /// All parts, one after the other.
  static String get text => [...closed, if (current != null) current!.toText()].join();

  /// How many parts there are.
  static int get parts => closed.length + (current == null ? 0 : 1);

  /// How many commands and round marks all parts hold.
  static int get entries {
    var n = 0;
    for (final part in closed) {
      n += '\n'.allMatches(part).length - 1;
    }
    final now = current;
    if (now != null) n += now.lines.length - 1;
    return n < 0 ? 0 : n;
  }
}
