import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, debugPrint, kIsWeb;
import 'package:game_core/game_core.dart';

import '../storage/sliced_json.dart';
import 'recording_codec.dart';

/// A stretch of recording text that does not change any more, held as it is or, once [pack] is through, as gzip
/// bytes (about a twelfth of the size).
class RecordingChunk {
  RecordingChunk(String text)
      : _text = text,
        _counts = (length: text.length, lines: _lineCount(text), parts: 1);

  /// A whole stored recording, one or more parts, left as its gzip bytes. What it holds is counted when [count] is
  /// through, or when first asked.
  RecordingChunk.packed(Uint8List bytes) : _packed = bytes;

  String? _text;
  Uint8List? _packed;
  ({int length, int lines, int parts})? _counts;

  static int _lineCount(String text) => '\n'.allMatches(text).length;

  static ({int length, int lines, int parts}) _countPacked(Uint8List bytes) {
    final text = RecordingCodec.expand(bytes);
    // Every part starts with its start line.
    final later = '\n{"e":"start"'.allMatches(text).length;
    return (length: text.length, lines: _lineCount(text), parts: text.isEmpty ? 0 : later + 1);
  }

  /// Counts a packed recording off the main isolate. False if it cannot be read.
  Future<bool> count() async {
    if (_counts != null) return true;
    try {
      _counts ??= await compute(_countPacked, _packed!);
      return true;
    } catch (e) {
      debugPrint('A recording cannot be read: $e');
      return false;
    }
  }

  ({int length, int lines, int parts}) get _counted => _counts ??= _countPacked(_packed!);

  /// The characters, the lines and the parts of [text].
  int get length => _counted.length;
  int get lines => _counted.lines;
  int get parts => _counted.parts;

  String get text => _text ?? RecordingCodec.expand(_packed!);

  /// What is held: the `String` or the gzip bytes.
  Object get data => _packed ?? _text!;

  /// Packs the text off the main isolate. It stays as it is in a browser (which has no other isolate), when it is
  /// short, and when packing fails.
  Future<void> pack() async {
    final text = _text;
    if (kIsWeb || text == null || length < RecordingSession.packFrom) return;
    try {
      _packed = await compute(RecordingCodec.compress, text);
      _text = null;
    } catch (e) {
      debugPrint('Error packing the recording: $e');
    }
  }
}

/// The recording of the game being played, as the player sees it: one running
/// recording of the game since the last start or load, and the texts of the
/// parts before it (a loaded game brings the parts it had when it was saved).
/// Every part starts with its own start line, so each can be played again alone.
class RecordingSession {
  RecordingSession._();

  /// The earlier parts of this game (texts, each ending in a line break).
  static List<RecordingChunk> closed = [];

  /// The lines of [current] after its start line that [pack] has taken out of it.
  static final List<RecordingChunk> _done = [];

  /// The least characters worth packing.
  static int packFrom = 1 << 18;

  /// The recording that runs now (none for a game that is over).
  static GameRecorder? current;

  /// Starts a part at [state]. [previous]: what a loaded game brought (see [RecordingSave.pending]); a new game starts
  /// without any.
  static void start(GameState state, {List<Object>? previous}) {
    current?.stop();
    final earlier = closed = [
      for (final part in previous ?? const <Object>[])
        part is Uint8List ? RecordingChunk.packed(part) : RecordingChunk(part as String),
    ];
    for (final part in earlier) {
      part.pack();
      // An unreadable one is dropped, so that the game is still saved with its recording.
      part.count().then((readable) {
        if (!readable) earlier.remove(part);
      });
    }
    _done.clear();
    final recorder = GameRecorder.start(state, notes: {'source': 'app', 'rulesVersion': rulesVersion}, deferState: true);
    current = recorder;
    unawaited(_writeStart(recorder, state));
  }

  /// Writes the start line of [recorder] in slices: in one go the whole state of a late game held up the first picture
  /// of the game. (Who asks for the lines before it is through gets them at once, see [GameRecorder.completeStart].)
  static Future<void> _writeStart(GameRecorder recorder, GameState state) async {
    try {
      recorder.completeStart(await encodeGameInSlices(state));
    } catch (e) {
      debugPrint('Error writing the start of the recording: $e');
    }
  }

  /// Takes the lines recorded so far out of the running recorder and packs them, when they are many: a long game
  /// records hundreds of thousands of lines. To be called between rounds; the text stays the same.
  static Future<void> pack() async {
    final lines = current?.linesSoFar;
    if (kIsWeb || lines == null || lines.length < 2) return;
    var length = 0;
    for (var i = 1; i < lines.length; i++) {
      length += lines[i].length + 1;
    }
    if (length < packFrom) return;
    final chunk = RecordingChunk('${lines.sublist(1).join('\n')}\n');
    lines.removeRange(1, lines.length);
    _done.add(chunk);
    await chunk.pack();
  }

  /// All parts, one after the other, as pieces: each a `String` or gzip bytes (see [RecordingCodec.compress]).
  /// Taking them costs little however long the recording is.
  static List<Object> get chunks {
    final lines = current?.lines;
    return [
      for (final part in closed) part.data,
      if (lines != null) ...[
        '${lines.first}\n',
        for (final chunk in _done) chunk.data,
        if (lines.length > 1) '${lines.sublist(1).join('\n')}\n',
      ],
    ];
  }

  /// The text of all parts. It is unpacked and put together when asked.
  static String get text => [
        for (final chunk in chunks) chunk is Uint8List ? RecordingCodec.expand(chunk) : chunk as String,
      ].join();

  /// The characters of [text].
  static int get length {
    var n = 0;
    for (final part in closed) {
      n += part.length;
    }
    final lines = current?.lines;
    if (lines != null) {
      for (final chunk in _done) {
        n += chunk.length;
      }
      for (final line in lines) {
        n += line.length + 1;
      }
    }
    return n;
  }

  /// How many parts there are.
  static int get parts => closed.fold(current == null ? 0 : 1, (n, part) => n + part.parts);

  /// How many commands and round marks all parts hold.
  static int get entries {
    var n = 0;
    for (final part in closed) {
      n += part.lines - part.parts;
    }
    final now = current;
    if (now != null) {
      n += now.linesSoFar.length - 1;
      for (final chunk in _done) {
        n += chunk.lines;
      }
    }
    return n < 0 ? 0 : n;
  }
}
