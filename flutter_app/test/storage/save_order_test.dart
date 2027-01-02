// Which save is the newest is told by the order they were made in, never by the clock: it can be set back, by the player,
// by the end of summer time or by a journey to the west.
import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/start/load_game_screen.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/storage/move_saves.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_city_frontend/ui3d/hud/save_load_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GameState game;
  final noon = DateTime(2026, 10, 25, 12);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SaveGameService.exploredToSave = null;
    game = world(testMap(tiles: [forest(5, 5, 100)]), [unitAt(UnitType.lumberjack, 5, 5, id: 'lj')]);
  });
  tearDown(() => SaveGameService.now = DateTime.now);

  /// An autosave of round [round] with the clock [minutes] after noon.
  Future<void> autoSave(int round, int minutes) async {
    SaveGameService.now = () => noon.add(Duration(minutes: minutes));
    expect(await SaveGameService.autoSave(game.copyWith(turn: round)), isTrue);
  }

  Future<List<Object?>> rounds() async => [for (final s in await SaveGameService.getSaveList()) s['round']];
  Future<Object?> offered() async => (await SaveGameService.latestAutoOrQuickSave(running: true))?['round'];

  test('after the clock was set back every new autosave is kept and offered by "Continue"', () async {
    await autoSave(1, 0);
    await autoSave(2, 20);
    await autoSave(3, 40);
    for (var round = 4; round <= 8; round++) {
      await autoSave(round, -30 + round); // an hour and more behind
      expect(await offered(), round);
      expect((await rounds()).last, round);
      expect(await rounds(), hasLength(SaveGameService.autoSavesKept));
    }
    // (4: the first one after the change; how long after 3 it was made is not known)
    expect(await rounds(), [3, 4, 8]);
  });

  test('saves of before, with the time of the place, are in the order of the list', () async {
    String entry(int n, String time) =>
        jsonEncode({'key': 'game_save_$n', 'name': 'Autosave', 'timestamp': time, 'round': n, 'current': true});
    SharedPreferences.setMockInitialValues({
      // (made in Berlin, then in New York)
      'game_save_list': [entry(7, '2026-06-01T18:00:00.000'), entry(8, '2026-06-01T14:30:00.000')],
    });
    expect(await offered(), 8);
    SaveGameService.now = () => DateTime(2026, 6, 1, 14, 50);
    await SaveGameService.autoSave(game.copyWith(turn: 9));
    expect(await rounds(), [7, 8, 9]);
    expect(await offered(), 9);
  });

  test('a save keeps the world time and shows the time of the place', () async {
    SaveGameService.now = () => noon;
    await SaveGameService.saveGame(game, name: 'fort');
    final save = (await SaveGameService.getSaveList()).single;
    expect(save['timestamp'], noon.toUtc().toIso8601String());
    expect(save['timestamp'], endsWith('Z'));
    final shown = SaveEntry.of(save).time;
    expect(shown.isUtc, isFalse);
    expect(shown, noon);
    expect(SaveGameService.savedAt({'timestamp': '2026-10-25T12:00:00.000'}), noon, reason: 'a save of before');
    expect(SaveGameService.savedAt({}), isNull);
    expect(SaveGameService.savedAt({'timestamp': 'x'}), isNull);
  });

  testWidgets('both lists of saves show the one made last at the top', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await autoSave(1, 0);
      await autoSave(2, -60);
    });
    final keys = [for (final s in (await tester.runAsync(SaveGameService.getSaveList))!) s['key'] as String];
    Future<void> open(Widget page) async {
      await tester.pumpWidget(ProviderScope(key: UniqueKey(), child: MaterialApp(home: Scaffold(body: page))));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
    }

    double at(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
    await open(const LoadGameScreen());
    expect(at('save-${keys[1]}'), lessThan(at('save-${keys[0]}')), reason: 'the start screen');
    await open(const SaveLoad3D(saving: false));
    expect(at('save:${keys[1]}'), lessThan(at('save:${keys[0]}')), reason: 'in a game');
  });

  test('two lists become one: each keeps its order, the time only tells how they lie between each other', () {
    List<String> list(List<int> keys, String from) => [for (final k in keys) jsonEncode({'key': 'game_save_$k', 'from': from})];
    List<String> merged(List<int> there, List<int> old) => [
          for (final e in mergeSaveLists(list(there, 'there'), list(old, 'old')))
            '${(jsonDecode(e) as Map)['key']} ${(jsonDecode(e) as Map)['from']}'.replaceFirst('game_save_', ''),
        ];
    expect(merged([10, 20], [5, 15, 25]), ['5 old', '10 there', '15 old', '20 there', '25 old']);
    expect(merged([10, 20], [10, 5]), ['10 there', '5 old', '20 there'], reason: 'made after 10; a save in both is the one that is there');
    expect(merged([10, 20, 30], [10, 20, 30, 5]), ['10 there', '20 there', '30 there', '5 old'], reason: 'made last, the clock was set back');
    expect(merged([20, 30], [10, 30, 40, 40]), ['10 old', '20 there', '30 there', '40 old']);
    expect(merged([20, 30], [40, 20]), ['40 old', '20 there', '30 there'], reason: 'made before 20, the clock was set back');
    expect(merged([10, 20], [20, 10]), ['10 there', '20 there'], reason: 'the lists disagree: as it is there');
    expect(merged([30, 12, 13], [20]), ['20 old', '30 there', '12 there', '13 there'], reason: 'made in this order, the clock was set back');
    expect(merged([], [3, 1]), ['3 old', '1 old']);
    expect(merged([3, 1], []), ['3 there', '1 there']);
  });

  test('leftovers of an earlier move do not count as the newest saves', () async {
    const old = PrefsSaveStore();
    await old.writeList(saveListKey, [jsonEncode({'key': 'game_save_5', 'name': 'Autosave'})]);
    await old.write('game_save_5', 'x');
    final to = _MemoryStore()
      ..values['game_save_9'] = 'y'
      ..values[saveListKey] = jsonEncode([jsonEncode({'key': 'game_save_9', 'name': 'Autosave'})]);
    await moveSaves(from: old, to: to);
    expect([for (final e in await to.readList(saveListKey)) (jsonDecode(e) as Map)['key']], ['game_save_5', 'game_save_9']);
  });
}

class _MemoryStore implements SaveStore {
  final Map<String, String> values = {};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> remove(String key) async => values.remove(key);
  @override
  Future<Iterable<String>> keys() async => values.keys.toList();
  @override
  Future<List<String>> readList(String key) async => values[key] == null ? [] : (jsonDecode(values[key]!) as List).cast<String>();
  @override
  Future<void> writeList(String key, List<String> value) => write(key, jsonEncode(value));
}
