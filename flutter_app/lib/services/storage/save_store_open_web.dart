import 'package:flutter/foundation.dart' show debugPrint;
import 'indexed_db_save_store.dart';
import 'move_saves.dart';
import 'save_store.dart';

Future<SaveStore>? _opened;

/// The store of the web app, opened (and the old saves moved over) once.
Future<SaveStore> openSaveStore() => _opened ??= _open();

/// IndexedDB, with the saves made before in `localStorage` moved over. If the browser offers no
/// IndexedDB, or the move does not go through, the game stays with `localStorage`.
Future<SaveStore> _open() async {
  const old = PrefsSaveStore();
  try {
    final store = await IndexedDbSaveStore.open();
    await moveSaves(from: old, to: store);
    return store;
  } catch (e) {
    debugPrint('IndexedDB is not used: $e');
    return old;
  }
}
