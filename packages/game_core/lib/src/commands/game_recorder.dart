import 'dart:convert';

import '../models/game/game_state.dart';
import '../models/game_rng.dart';
import '../services/game/turn_service.dart';
import 'command_codec.dart';
import 'command_executor.dart';
import 'game_command.dart';

/// The version of the game rules. It goes up whenever a rule changes (costs,
/// combat, research effects, diplomacy ...), so a recording can say what rules
/// it was played under; recordings of another version are not replayed, only
/// used as data. (The behaviour of the computer players is not part of it.)
const int rulesVersion = 3;

/// A recording of a game: where it started and every command that was accepted,
/// with a mark at the end of each round. Lines of JSON, one per entry:
///  * `{"e":"start", ...}` the start (rules version, seed, ids drawn, the
///    whole starting state, free notes such as the AI levels),
///  * `{"e":"cmd", "t":round, "c":{...}}` a command, as the command interface
///    sends it,
///  * `{"e":"round", "t":round, "h":checksum}` the end of a round and a checksum
///    of the state at that moment (what a replay checks itself against).
/// Because the computer players give their commands the same way as a human,
/// a recording holds everybody's moves.
class GameRecorder {
  /// The recording that is running now (null: none). Commands and rounds
  /// report themselves to it.
  static GameRecorder? active;

  final List<String> lines = [];

  GameRecorder._();

  /// Starts a recording at [state] (and makes it the active one).
  /// [notes] is free text data stored in the first line (levels, setup ...).
  static GameRecorder start(GameState state, {Map<String, dynamic> notes = const {}}) {
    final r = GameRecorder._();
    r.lines.add(jsonEncode({
      'e': 'start',
      'rulesVersion': rulesVersion,
      'seed': GameRng.worldSeed,
      'idCalls': GameRng.idCalls,
      'notes': notes,
      'state': state.toJson(),
    }));
    active = r;
    return r;
  }

  void stop() {
    if (identical(active, this)) active = null;
  }

  /// [ids] is how many ids had been drawn when the command began.
  void command(GameState before, GameCommand c, int ids) {
    lines.add(jsonEncode({'e': 'cmd', 't': before.turn, 'i': ids, 'c': CommandCodec.toJson(c)}));
  }

  void endRound(GameState state) {
    lines.add(jsonEncode({'e': 'round', 't': state.turn, 'i': GameRng.idCalls, 'h': checksum(state)}));
  }

  String toText() => '${lines.join('\n')}\n';

  /// A number that says the same for two states with the same game in them
  /// (the map's cache of tiles, the camera and who is selected do not count).
  static int checksum(GameState state) {
    final json = state.toJson()
      ..remove('map')
      ..remove('cameraPosition')
      ..remove('currentPlayerId');
    var h = 0x811c9dc5;
    for (final unit in jsonEncode(json).codeUnits) {
      h = ((h ^ unit) * 0x01000193) & 0xffffffff;
    }
    return h;
  }

  /// Plays a recording again from its start: the same commands in the same
  /// order. Returns the final state, and says whether every round checksum
  /// matched (i.e. the game really came out the same).
  static ReplayResult replay(String text) {
    final entries = [
      for (final line in const LineSplitter().convert(text))
        if (line.trim().isNotEmpty) jsonDecode(line) as Map<String, dynamic>,
    ];
    if (entries.isEmpty || entries.first['e'] != 'start') {
      throw const FormatException('A recording starts with a "start" line');
    }
    final start = entries.first;
    final version = start['rulesVersion'] as int? ?? 0;
    if (version != rulesVersion) {
      throw StateError('Recorded under rules version $version, these are version $rulesVersion');
    }
    final previous = active;
    active = null; // a replay must not record itself
    try {
      // Loading a state draws ids itself (every unit is made anew first), so the
      // id stream is set up after it, not before.
      var state = GameState.fromJson(start['state'] as Map<String, dynamic>);
      final seed = start['seed'] as int?;
      if (seed != null) GameRng.restoreIds(seed, start['idCalls'] as int? ?? 0);
      var rounds = 0, checked = 0, mismatches = 0, rejected = 0;
      for (final e in entries.skip(1)) {
        switch (e['e']) {
          case 'cmd':
            // The computer players also draw ids while they think; the replay
            // stands where the game stood.
            GameRng.advanceIdsTo(e['i'] as int? ?? 0);
            final r = executeCommand(state, CommandCodec.fromJson(e['c'] as Map<String, dynamic>));
            if (r.ok) {
              state = r.state;
            } else {
              rejected++;
            }
          case 'round':
            GameRng.advanceIdsTo(e['i'] as int? ?? 0);
            if (e['h'] != null) {
              checked++;
              if (checksum(state) != e['h']) mismatches++;
            }
            state = TurnService.finishRound(state);
            rounds++;
        }
      }
      return ReplayResult(state, rounds, checked, mismatches, rejected);
    } finally {
      active = previous;
    }
  }
}

class ReplayResult {
  final GameState state;
  final int rounds;

  /// Rounds whose checksum was compared, and how many did not match.
  final int checked;
  final int mismatches;

  /// Commands that were accepted when recorded but not on replay.
  final int rejected;

  const ReplayResult(this.state, this.rounds, this.checked, this.mismatches, this.rejected);

  bool get exact => mismatches == 0 && rejected == 0;
}
