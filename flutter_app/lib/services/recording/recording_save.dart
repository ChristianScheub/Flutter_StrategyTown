import 'package:flutter/foundation.dart' show compute, debugPrint;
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

  /// The parts of the recording of the game loaded last (an empty list for a
  /// save without any), until the game screen takes them over. None: no game
  /// has been loaded since.
  static List<String>? pending;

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

  /// Reads the recording of [saveKey] into [pending], split into its parts.
  static Future<void> loadFor(SaveStore store, String saveKey) async => pending = await readParts(await store.read(keyFor(saveKey)));

  /// The least characters of a packed recording that are unpacked off the main isolate.
  static const int _unpackAside = 1 << 16;

  /// The parts of the recording [packed] (none for a save without any). A long one is unpacked on another isolate,
  /// which runs while the caller reads the game itself (in a browser, where there is none, at once).
  static Future<List<String>> readParts(String? packed) async {
    if (packed == null) return [];
    try {
      return packed.length < _unpackAside ? _parts(packed) : await compute(_parts, packed);
    } catch (_) {
      return []; // an unreadable recording is dropped; the game still loads
    }
  }

  static List<String> _parts(String packed) => splitParts(RecordingCodec.decode(packed));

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
