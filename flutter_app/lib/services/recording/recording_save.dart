import 'package:shared_preferences/shared_preferences.dart';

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

  /// A packed recording larger than this is not kept (storage is limited).
  static const int maxPacked = 3 * 1024 * 1024;

  /// The whole recording of the game to save with it (set by the game screen).
  static String Function()? textToSave;

  /// The parts of the recording of the game loaded last (an empty list for a
  /// save without any), until the game screen takes them over. None: no game
  /// has been loaded since.
  static List<String>? pending;

  /// Saves the recording for [saveKey]; false if there was nothing to keep or it
  /// did not fit.
  static Future<bool> saveFor(SharedPreferences prefs, String saveKey) async {
    try {
      final text = textToSave?.call() ?? '';
      if (text.isEmpty) {
        await prefs.remove(keyFor(saveKey));
        return false;
      }
      final packed = RecordingCodec.encode(text);
      if (packed.length > maxPacked) {
        await prefs.remove(keyFor(saveKey));
        return false;
      }
      return await prefs.setString(keyFor(saveKey), packed);
    } catch (e) {
      print('Error saving the recording: $e');
      return false;
    }
  }

  /// Reads the recording of [saveKey] into [pending], split into its parts.
  static void loadFor(SharedPreferences prefs, String saveKey) {
    var parts = <String>[];
    final packed = prefs.getString(keyFor(saveKey));
    if (packed != null) {
      try {
        parts = splitParts(RecordingCodec.decode(packed));
      } catch (_) {
        parts = []; // an unreadable recording is dropped; the game still loads
      }
    }
    pending = parts;
  }

  static Future<void> deleteFor(SharedPreferences prefs, String saveKey) => prefs.remove(keyFor(saveKey));

  /// The parts of a recording text: a new part begins at every start line.
  static List<String> splitParts(String text) {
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
