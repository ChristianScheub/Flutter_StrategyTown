import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'file_save_store.dart';
import 'move_saves.dart';
import 'save_store.dart';

/// Noted in the preferences once the saves are in files.
const String savesInFilesKey = 'saves_in_files';

/// The folder the app's files go into.
@visibleForTesting
Future<Directory> Function() supportFolder = getApplicationSupportDirectory;

SaveStore? _opened;
Completer<void>? _opening;

/// Forgets the decision of this run, as a new start of the app does.
@visibleForTesting
void resetSaveStore() {
  _opened = null;
  supportFolder = getApplicationSupportDirectory;
}

/// The store of the installed app, decided once for each run of the app.
///
/// Files, with the saves made before in the app's preferences moved over. As long as that has never gone through, a
/// failure leaves the game with the preferences until the next start: changing the store while the app runs could drop
/// a save made meanwhile. Once the saves are in files the preferences hold none, so they are never shown in their place:
/// without the folder this throws (and tries again when asked again), and a move of leftovers that fails does not matter.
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
    FileSaveStore? files;
    try {
      final support = await supportFolder();
      files = FileSaveStore(await Directory('${support.path}/saves').create(recursive: true));
      await moveSaves(from: old, to: files, onArrived: () async {
        await (await SharedPreferences.getInstance()).setBool(savesInFilesKey, true);
      });
      return _opened = files;
    } catch (e) {
      debugPrint('Moving the saves into files: $e');
      final moved = (await SharedPreferences.getInstance()).getBool(savesInFilesKey) ?? false;
      if (!moved) return _opened = old;
      if (files == null) rethrow;
      return _opened = files;
    }
  } finally {
    _opening = null;
    done.complete();
  }
}
