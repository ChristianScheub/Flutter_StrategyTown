import 'dart:convert';
import 'dart:io';

import 'save_store.dart';

/// Saved games as files, one per key, in a folder of the app. The app's preferences, where they were kept before, are
/// read whole when the app starts and written whole on every change; a late game's saves with their recordings are tens
/// of MB.
class FileSaveStore implements SaveStore {
  FileSaveStore(this.directory);

  final Directory directory;

  /// A half-written file of a write that did not end.
  static const String _temporary = '.new';

  File _file(String key) => File('${directory.path}/${Uri.encodeComponent(key)}');

  @override
  Future<String?> read(String key) async {
    final file = _file(key);
    return await file.exists() ? file.readAsString() : null;
  }

  /// Writes beside the file and then takes its place, so that an app stopped in between keeps what was there.
  @override
  Future<void> write(String key, String value) async {
    final file = _file(key);
    final next = File('${file.path}$_temporary');
    try {
      await next.writeAsString(value, flush: true);
      await next.rename(file.path);
    } on FileSystemException catch (e) {
      try {
        if (await next.exists()) await next.delete();
      } catch (_) {}
      if (e.osError?.errorCode == 28) throw SaveStoreFull(); // ENOSPC
      rethrow;
    }
  }

  @override
  Future<void> remove(String key) async {
    final file = _file(key);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<Iterable<String>> keys() async => [
        await for (final entry in directory.list())
          if (entry is File && !entry.path.endsWith(_temporary))
            Uri.decodeComponent(entry.path.substring(entry.path.lastIndexOf(Platform.pathSeparator) + 1)),
      ];

  @override
  Future<List<String>> readList(String key) async {
    final text = await read(key);
    return text == null ? [] : (jsonDecode(text) as List).cast<String>();
  }

  @override
  Future<void> writeList(String key, List<String> value) => write(key, jsonEncode(value));
}
