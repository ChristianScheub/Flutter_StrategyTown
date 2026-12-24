import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path_provider/path_provider.dart';

import 'file_save_store.dart';
import 'move_saves.dart';
import 'save_store.dart';

SaveStore? _opened;
Completer<void>? _opening;

/// The store of the installed app, opened (and the old saves moved over) once.
///
/// Files, with the saves made before in the app's preferences moved over. If there is no folder for them, or the move
/// does not go through, the game stays with the preferences (and tries again the next time the storage is asked for).
Future<SaveStore> openSaveStore() async {
  // (no future is kept: it would belong to the zone it was made in)
  while (_opening != null) {
    await _opening!.future;
  }
  final opened = _opened;
  if (opened != null) return opened;
  final done = _opening = Completer<void>();
  const old = PrefsSaveStore();
  try {
    final support = await getApplicationSupportDirectory();
    final directory = await Directory('${support.path}/saves').create(recursive: true);
    final store = FileSaveStore(directory);
    await moveSaves(from: old, to: store);
    return _opened = store;
  } catch (e) {
    debugPrint('Saves stay in the preferences: $e');
    return old;
  } finally {
    _opening = null;
    done.complete();
  }
}
