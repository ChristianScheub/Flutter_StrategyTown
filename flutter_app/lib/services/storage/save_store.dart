import 'package:shared_preferences/shared_preferences.dart';

import 'save_store_open_io.dart' if (dart.library.js_interop) 'save_store_open_web.dart' as platform;

/// The storage has no room for what was to be written.
class SaveStoreFull implements Exception {
  @override
  String toString() => 'The storage for saved games is full';
}

/// Where saved games and what belongs to them are kept. In a browser this is IndexedDB, which
/// holds far more than the few MB of `localStorage`; elsewhere the app's preferences.
abstract class SaveStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
  Future<Iterable<String>> keys();
  Future<List<String>> readList(String key);
  Future<void> writeList(String key, List<String> value);

  /// A store to use in place of the platform's: the tests keep their saves in the preferences, which can be set up
  /// and looked into (and a plugin that is not there never answers inside a widget test).
  static SaveStore? pinned;

  /// The store of this platform.
  static Future<SaveStore> instance() async => pinned ?? await platform.openSaveStore();
}

/// The app's preferences (`localStorage` in a browser).
class PrefsSaveStore implements SaveStore {
  const PrefsSaveStore();

  @override
  Future<String?> read(String key) async => (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String key, String value) => _write(key, (prefs) => prefs.setString(key, value));

  @override
  Future<void> remove(String key) async => (await SharedPreferences.getInstance()).remove(key);

  @override
  Future<Iterable<String>> keys() async => (await SharedPreferences.getInstance()).getKeys();

  @override
  Future<List<String>> readList(String key) async => (await SharedPreferences.getInstance()).getStringList(key) ?? [];

  @override
  Future<void> writeList(String key, List<String> value) => _write(key, (prefs) => prefs.setStringList(key, value));

  Future<void> _write(String key, Future<bool> Function(SharedPreferences) write) async {
    final prefs = await SharedPreferences.getInstance();
    final before = prefs.get(key);
    try {
      if (!await write(prefs)) throw SaveStoreFull();
    } catch (e) {
      // The preferences remember a value even when it could not be stored: put the old one back.
      try {
        if (before is String) {
          await prefs.setString(key, before);
        } else if (before is List) {
          await prefs.setStringList(key, before.cast<String>());
        } else {
          await prefs.remove(key);
        }
      } catch (_) {}
      if (e is SaveStoreFull || e.toString().contains('Quota')) throw SaveStoreFull();
      rethrow;
    }
  }
}
