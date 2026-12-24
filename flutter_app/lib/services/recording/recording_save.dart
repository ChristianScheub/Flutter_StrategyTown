import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import '../storage/save_store.dart';
import 'recording_codec.dart';

/// Keeps the recording of a saved game next to it: packed, under its own key
/// that belongs to the save's key. The saved game itself is not changed, so an
/// old save without a recording loads as before, and a recording that does not
/// fit never stops a game from being saved.
class RecordingSave {
  RecordingSave._();

  static const String keyPrefix = 'recording_';

  /// Where the recording of the save [saveKey] is kept.
  static String keyFor(String saveKey) => '$keyPrefix$saveKey';

  /// The whole recording of the game to save with it, in pieces (see [RecordingCodec.encodeChunksInBackground];
  /// set by the game screen).
  static List<Object> Function()? textToSave;

  /// The recording of the game loaded last (an empty list for a save without
  /// any), until the game screen takes it over: its parts as texts, or a long
  /// one whole, as the gzip bytes it is stored as (see [RecordingChunk.packed]).
  /// None: no game has been loaded since.
  static List<Object>? pending;

  /// The recording as it is now ([textToSave]), or null when it cannot be read.
  static List<Object>? snapshot() {
    try {
      return textToSave?.call() ?? const [];
    } catch (e) {
      debugPrint('Error saving the recording: $e');
      return null;
    }
  }

  /// Saves [text] (a [snapshot]) as the recording for [saveKey], whole, however long it is. False if there
  /// was one and it could not be kept.
  static Future<bool> saveFor(SaveStore store, String saveKey, List<Object>? text) async {
    if (text == null) return false;
    try {
      if (text.isEmpty) {
        await store.remove(keyFor(saveKey));
        return true;
      }
      await store.write(keyFor(saveKey), await RecordingCodec.encodeChunksInBackground(text));
      return true;
    } catch (e) {
      debugPrint('Error saving the recording: $e');
      return false;
    }
  }

  /// The least characters of a stored recording that is left packed when it is loaded.
  static int leavePackedFrom = 1 << 18;

  /// Reads the recording of [saveKey] into [pending]. A long one stays packed: unpacking a late game's tens of MB held
  /// up the load, and the next save wants them packed again. (A browser has no other isolate to count it on later.)
  static Future<void> loadFor(SaveStore store, String saveKey) async {
    var parts = <Object>[];
    final packed = await store.read(keyFor(saveKey));
    if (packed != null) {
      try {
        parts = !kIsWeb && packed.length >= leavePackedFrom ? [base64Decode(packed)] : splitParts(RecordingCodec.decode(packed));
      } catch (_) {
        parts = []; // an unreadable recording is dropped; the game still loads
      }
    }
    pending = parts;
  }

  static Future<void> deleteFor(SaveStore store, String saveKey) => store.remove(keyFor(saveKey));

  /// The parts of a recording text: a new part begins at every start line.
  static List<String> splitParts(String text) {
    // As the app writes it (every line ended, none empty) the parts are cut out of the text as they are: taking a
    // late game's tens of MB apart line by line took longer than unpacking them.
    if (text.endsWith('\n') && !text.startsWith('\n') && !text.contains('\n\n')) {
      const start = '\n{"e":"start"';
      final parts = <String>[];
      var from = 0;
      for (var at = text.indexOf(start); at >= 0; at = text.indexOf(start, at + 1)) {
        parts.add(text.substring(from, at + 1));
        from = at + 1;
      }
      parts.add(text.substring(from));
      return parts;
    }
    final parts = <String>[];
    var current = StringBuffer();
    for (final line in text.split('\n')) {
      if (line.isEmpty) continue;
      if (line.startsWith('{"e":"start"') && current.isNotEmpty) {
        parts.add(current.toString());
        current = StringBuffer();
      }
      current.writeln(line);
    }
    if (current.isNotEmpty) parts.add(current.toString());
    return parts;
  }
}
