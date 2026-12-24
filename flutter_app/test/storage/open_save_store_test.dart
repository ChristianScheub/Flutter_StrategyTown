import 'dart:io';

import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/storage/file_save_store.dart';
import 'package:flutter_city_frontend/services/storage/move_saves.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_city_frontend/services/storage/save_store_open_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _list = '{"key":"game_save_1","name":"Quick Save"}';

/// A folder of files that has no room after [room] writes.
class _Full extends FileSaveStore {
  _Full(super.directory, this.room);
  int room;

  @override
  Future<void> write(String key, String value) {
    if (room-- <= 0) throw SaveStoreFull();
    return super.write(key, value);
  }
}

void main() {
  late Directory directory;
  setUp(() {
    directory = Directory.systemTemp.createTempSync('open');
    SharedPreferences.setMockInitialValues({
      'game_save_1': '{"turn":3}',
      'recording_game_save_1': 'recording',
      'game_save_list': <String>[_list],
    });
    resetSaveStore();
  });
  tearDown(() {
    resetSaveStore();
    directory.deleteSync(recursive: true);
  });

  Future<SaveStore> open({bool noFolder = false}) {
    supportFolder = () async => noFolder ? throw const FileSystemException('no folder') : directory;
    return openSaveStore();
  }

  test('a first failure keeps the preferences for this run; the next start moves', () async {
    expect(await open(noFolder: true), isA<PrefsSaveStore>());
    // The folder is back, but the store of a run does not change.
    expect(await open(), isA<PrefsSaveStore>());
    resetSaveStore();
    final store = await open();
    expect(store, isA<FileSaveStore>());
    expect(await store.readList('game_save_list'), [_list]);
    expect((await SharedPreferences.getInstance()).getKeys(), {savesInFilesKey});
  });

  test('after a move the emptied preferences are never shown in place of the files', () async {
    await open();
    resetSaveStore();
    await expectLater(open(noFolder: true), throwsA(isA<FileSystemException>()));
    // Asked again once the folder is there.
    final store = await open();
    expect(await store.readList('game_save_list'), [_list]);
  });

  test('an autosave that finds no folder says it failed and throws nothing', () async {
    await open();
    resetSaveStore();
    supportFolder = () async => throw const FileSystemException('no folder');
    final pinned = SaveStore.pinned;
    SaveStore.pinned = null;
    addTearDown(() => SaveStore.pinned = pinned);
    expect(await SaveGameService.autoSave(GameState.initial()), isFalse);
  });

  test('leftovers that cannot be moved do not hide the files', () async {
    await open();
    resetSaveStore();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('game_save_list', ['not an entry']);
    final store = await open();
    expect(store, isA<FileSaveStore>());
    expect(await store.readList('game_save_list'), [_list]);
  });

  test('a move that runs out of room takes its copies away again', () async {
    final kept = FileSaveStore(directory);
    await kept.write('game_save_9', 'there before');
    for (var room = 0; room < 3; room++) {
      await expectLater(moveSaves(from: const PrefsSaveStore(), to: _Full(directory, room)), throwsA(isA<SaveStoreFull>()));
      expect(await kept.keys(), ['game_save_9'], reason: 'room for $room');
      expect(await const PrefsSaveStore().readList('game_save_list'), [_list]);
    }
  });

  test('a damaged packed save moves as it is and holds nothing up', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('game_save_2', 'gz1:damaged');
    final store = await open();
    expect(store, isA<FileSaveStore>());
    expect(await store.read('game_save_2'), 'gz1:damaged');
    expect(prefs.getString('game_save_2'), isNull);
  });
}
