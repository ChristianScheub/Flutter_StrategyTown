import 'dart:convert';

import 'package:flutter_city_frontend/services/recording/recording_codec.dart';
import 'package:flutter_city_frontend/services/recording/recording_save.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/storage/move_saves.dart';
import 'package:flutter_city_frontend/services/storage/save_codec.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

/// A store in memory that can be told to run full or to damage what it is given.
class MemoryStore implements SaveStore {
  final Map<String, String> values = {};
  int? room;
  bool damages = false;

  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    final used = values.entries.where((e) => e.key != key).fold(0, (n, e) => n + e.value.length);
    if (room != null && used + value.length > room!) throw SaveStoreFull();
    values[key] = damages ? '${value}x' : value;
  }

  @override
  Future<void> remove(String key) async => values.remove(key);
  @override
  Future<Iterable<String>> keys() async => values.keys.toList();
  @override
  Future<List<String>> readList(String key) async => values[key] == null ? [] : (jsonDecode(values[key]!) as List).cast<String>();
  @override
  Future<void> writeList(String key, List<String> value) => write(key, jsonEncode(value));
}

String entry(String key, String name) => jsonEncode({'key': key, 'name': name, 'timestamp': '2026-01-01T10:00:00'});

void main() {
  late GameState game;
  const old = PrefsSaveStore();
  final plain = jsonEncode({'map': 'x' * 5000});
  final recording = RecordingCodec.encode('{"e":"start"}\n{"e":"cmd"}\n');

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'game_save_1': plain,
      'recording_game_save_1': recording,
      'auto_harvest_game_save_1': '{}',
      'game_save_list': [entry('game_save_1', 'fort')],
      'setting_3d_map': true,
    });
    SaveGameService.exploredToSave = null;
    RecordingSave.textToSave = null;
    game = world(testMap(tiles: [forest(5, 5, 100)]), [unitAt(UnitType.lumberjack, 5, 5, id: 'lj')]);
  });

  group('packing', () {
    test('a packed save is smaller and gives the same text back; plain text still reads', () {
      final packed = SaveCodec.pack(plain);
      expect(packed.length, lessThan(plain.length ~/ 5));
      expect(SaveCodec.unpack(packed), plain);
      expect(SaveCodec.unpack(plain), plain);
    });

    test('a game is saved packed and loads again; an old unpacked save loads too', () async {
      await SaveGameService.saveGame(game, name: 'new one');
      final key = (await SaveGameService.getSaveList()).last['key'] as String;
      final prefs = await SharedPreferences.getInstance();
      expect(SaveCodec.isPacked(prefs.getString(key)!), isTrue);
      expect((await SaveGameService.loadGame(key))!.units.map((u) => u.id), contains('lj'));
      await prefs.setString(key, jsonEncode(game.toJson()));
      expect((await SaveGameService.loadGame(key))!.units.map((u) => u.id), contains('lj'));
    });
  });

  group('packing off the main isolate', () {
    final long = List.generate(3000, (i) => '{"e":"cmd","n":$i,"text":"Zürich – 東京 🏰"}').join('\n');

    test('gives the same string as packing on it', () async {
      expect(await SaveCodec.packInBackground(long), SaveCodec.pack(long));
      expect(await RecordingCodec.encodeInBackground(long), RecordingCodec.encode(long));
    });

    test('a save stores the game and the recording as they were when it was asked for', () async {
      var recorded = long;
      RecordingSave.textToSave = () => [recorded];
      final expected = SaveCodec.pack(jsonEncode(game.toJson()));
      final saving = SaveGameService.saveGame(game, name: 'x');
      recorded = 'later';
      expect(await saving, isTrue);
      final key = (await SaveGameService.getSaveList()).last['key'] as String;
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(key), expected);
      expect(prefs.getString(RecordingSave.keyFor(key)), RecordingCodec.encode(long));
    });
  });

  group('moving the saves to a larger store', () {
    test('everything arrives unchanged, the games packed, and only then leaves the old store', () async {
      final to = MemoryStore();
      await moveSaves(from: old, to: to);
      expect(SaveCodec.unpack(to.values['game_save_1']!), plain);
      expect(SaveCodec.isPacked(to.values['game_save_1']!), isTrue);
      expect(to.values['recording_game_save_1'], recording);
      expect(to.values['auto_harvest_game_save_1'], '{}');
      expect(await to.readList(saveListKey), [entry('game_save_1', 'fort')]);
      expect((await SharedPreferences.getInstance()).getKeys(), {'setting_3d_map'});
    });

    test('moving again keeps what is already there and adds what is new', () async {
      final to = MemoryStore();
      await moveSaves(from: old, to: to);
      await old.write('game_save_2', plain);
      await old.writeList(saveListKey, [entry('game_save_2', 'from an old tab')]);
      await moveSaves(from: old, to: to);
      expect([for (final e in await to.readList(saveListKey)) (jsonDecode(e) as Map)['key']], ['game_save_1', 'game_save_2']);
      expect(to.values['recording_game_save_1'], recording);
    });

    for (final broken in {'the new store is full': MemoryStore()..room = 20, 'the new store damages data': MemoryStore()..damages = true}.entries) {
      test('nothing is removed if ${broken.key}', () async {
        final before = (await SharedPreferences.getInstance()).getKeys();
        await expectLater(moveSaves(from: old, to: broken.value), throwsA(anything));
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getKeys(), before);
        expect(prefs.getString('game_save_1'), plain);
        expect(prefs.getString('recording_game_save_1'), recording);
      });
    }
  });

  test('the message after a save says why it did not work', () {
    SaveGameService.lastProblem = SaveProblem.full;
    expect(SaveGameService.saveMessage(false, 'Game saved'), contains('Storage is full'));
    SaveGameService.lastProblem = SaveProblem.noRecording;
    expect(SaveGameService.saveMessage(true, 'Game saved'), 'Game saved, but there was no room for its recording');
    SaveGameService.lastProblem = null;
    expect(SaveGameService.saveMessage(true, 'Game saved'), 'Game saved');
  });

  test('a loaded game has one string for one owner, as a game never saved has', () async {
    final played = world(testMap(tiles: [forest(5, 5, 100)]),
        [unitAt(UnitType.lumberjack, 5, 5, id: 'a'), unitAt(UnitType.lumberjack, 6, 5, id: 'b')]);
    expect(await SaveGameService.saveGame(played, name: 'mine'), isTrue);
    final key = (await SaveGameService.getSaveList()).firstWhere((e) => e['name'] == 'mine')['key'] as String;

    final loaded = (await SaveGameService.loadGame(key))!;

    expect(loaded.units.map((u) => u.ownerID), played.units.map((u) => u.ownerID));
    expect(identical(loaded.units[0].ownerID, loaded.units[1].ownerID), isTrue);

    // The same game as decoded without the sharing.
    final text = jsonEncode(played.toJson());
    final shared = SaveGameService.decodeSharingStrings(text) as Map<String, dynamic>;
    expect(shared, jsonDecode(text));
    final plainly = GameState.fromJson(jsonDecode(text) as Map<String, dynamic>);
    expect(GameRecorder.checksum(GameState.fromJson(shared)), GameRecorder.checksum(plainly));
    expect(GameRecorder.checksum(loaded), GameRecorder.checksum(plainly));
  });
}
