import 'dart:io';

import 'package:flutter_city_frontend/services/storage/file_save_store.dart';
import 'package:flutter_city_frontend/services/storage/move_saves.dart';
import 'package:flutter_city_frontend/services/storage/save_codec.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory directory;
  setUp(() => directory = Directory.systemTemp.createTempSync('saves'));
  tearDown(() => directory.deleteSync(recursive: true));

  test('keeps what is written, as strings and lists, and forgets what is removed', () async {
    final store = FileSaveStore(directory);
    expect(await store.read('game_save_1'), isNull);
    expect(await store.readList('game_save_list'), isEmpty);
    await store.write('game_save_1', 'first');
    await store.write('game_save_1', 'second');
    await store.writeList('game_save_list', ['{"key":"game_save_1"}']);
    expect(await store.read('game_save_1'), 'second');
    expect(await store.readList('game_save_list'), ['{"key":"game_save_1"}']);
    expect(await store.keys(), unorderedEquals(['game_save_1', 'game_save_list']));
    // What a stopped write left behind is no save.
    File('${directory.path}/game_save_2.new').writeAsStringSync('half');
    expect(await store.keys(), isNot(contains('game_save_2.new')));
    await store.remove('game_save_1');
    await store.remove('game_save_1');
    expect(await store.read('game_save_1'), isNull);
  });

  test('takes over the saves of the preferences, and leaves the settings there', () async {
    SharedPreferences.setMockInitialValues({
      'game_save_1': '{"turn":3}',
      'recording_game_save_1': 'recording',
      'game_save_list': <String>['{"key":"game_save_1","name":"Quick Save"}'],
      'setting_map_style': 'classic',
    });
    final store = FileSaveStore(directory);
    await moveSaves(from: const PrefsSaveStore(), to: store);

    expect(SaveCodec.unpack((await store.read('game_save_1'))!), '{"turn":3}');
    expect(await store.read('recording_game_save_1'), 'recording');
    expect(await store.readList('game_save_list'), ['{"key":"game_save_1","name":"Quick Save"}']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'setting_map_style'});
  });
}
