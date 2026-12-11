import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'save_store.dart';

/// Saved games in the browser's IndexedDB: one object store of strings by key.
class IndexedDbSaveStore implements SaveStore {
  static const String _database = 'strategy_town';
  static const String _table = 'saves';

  final web.IDBDatabase _db;
  IndexedDbSaveStore._(this._db);

  static Future<IndexedDbSaveStore> open() {
    final done = Completer<IndexedDbSaveStore>();
    final request = web.window.indexedDB.open(_database, 1);
    request.onupgradeneeded = ((web.Event _) {
      final db = request.result as web.IDBDatabase;
      if (!db.objectStoreNames.contains(_table)) db.createObjectStore(_table);
    }).toJS;
    request.onsuccess = ((web.Event _) {
      if (!done.isCompleted) done.complete(IndexedDbSaveStore._(request.result as web.IDBDatabase));
    }).toJS;
    request.onerror = ((web.Event _) {
      if (!done.isCompleted) done.completeError(StateError('IndexedDB could not be opened'));
    }).toJS;
    return done.future.timeout(const Duration(seconds: 8));
  }

  /// One request in its own transaction; done when the transaction is, so a write that does not
  /// fit is reported.
  Future<JSAny?> _run(String mode, web.IDBRequest Function(web.IDBObjectStore) make) {
    final done = Completer<JSAny?>();
    final transaction = _db.transaction(_table.toJS, mode);
    final request = make(transaction.objectStore(_table));
    transaction.oncomplete = ((web.Event _) => done.complete(request.result)).toJS;
    transaction.onabort = ((web.Event _) {
      final name = transaction.error?.name ?? request.error?.name ?? '';
      done.completeError(name == 'QuotaExceededError' ? SaveStoreFull() : StateError('IndexedDB: $name'));
    }).toJS;
    return done.future;
  }

  @override
  Future<String?> read(String key) async {
    final value = await _run('readonly', (store) => store.get(key.toJS));
    return value == null ? null : (value as JSString).toDart;
  }

  @override
  Future<void> write(String key, String value) => _run('readwrite', (store) => store.put(value.toJS, key.toJS));

  @override
  Future<void> remove(String key) => _run('readwrite', (store) => store.delete(key.toJS));

  @override
  Future<Iterable<String>> keys() async {
    final all = await _run('readonly', (store) => store.getAllKeys()) as JSArray<JSAny?>;
    return [for (final key in all.toDart) (key as JSString).toDart];
  }

  @override
  Future<List<String>> readList(String key) async {
    final value = await read(key);
    return value == null ? [] : (jsonDecode(value) as List).cast<String>();
  }

  @override
  Future<void> writeList(String key, List<String> value) => write(key, jsonEncode(value));
}
