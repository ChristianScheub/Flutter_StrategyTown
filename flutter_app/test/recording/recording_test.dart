import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_city_frontend/services/app_info.dart';
import 'package:flutter_city_frontend/services/recording/auto_saver.dart';
import 'package:flutter_city_frontend/services/recording/recording_codec.dart';
import 'package:flutter_city_frontend/services/recording/recording_save.dart';
import 'package:flutter_city_frontend/services/recording/recording_session.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

void main() {
  late GameState game;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SaveGameService.exploredToSave = null;
    SaveGameService.pendingExplored = null;
    RecordingSave.textToSave = () => RecordingSession.chunks;
    RecordingSave.pending = null;
    RecordingSession.closed = [];
    RecordingSession.current?.stop();
    RecordingSession.current = null;
    game = world(testMap(tiles: [forest(5, 5, 100)]), [unitAt(UnitType.lumberjack, 5, 5, id: 'lj')]);
  });

  tearDown(() => RecordingSession.current?.stop());

  Future<List<Map<String, dynamic>>> saves() => SaveGameService.getSaveList();
  Future<void> pause() => Future<void>.delayed(const Duration(milliseconds: 3));

  group('codec', () {
    test('the text comes back exactly, also with other characters', () {
      const text = '{"e":"start","note":"Straße – 城市 ✓"}\n{"e":"cmd","t":1}\n';
      expect(RecordingCodec.decode(RecordingCodec.encode(text)), text);
    });

    test('a long repetitive recording packs to a small fraction', () {
      final text = List.generate(60000, (i) => '{"e":"cmd","t":${i ~/ 100},"c":{"type":"moveUnit","unitId":"u${i % 50}"}}').join('\n');
      final packed = RecordingCodec.encode(text);
      expect(text.length, greaterThan(3 * 1024 * 1024));
      expect(packed.length, lessThan(text.length ~/ 8));
      expect(RecordingCodec.decode(packed), text);
    });

    test('something that is not a packed recording is refused', () {
      expect(() => RecordingCodec.decode('not packed at all'), throwsA(anything));
    });
  });

  group('parts of a recording', () {
    test('a text is split at every start line', () {
      const a = '{"e":"start","n":1}\n{"e":"cmd","t":1}\n';
      const b = '{"e":"start","n":2}\n{"e":"round","t":2}\n';
      expect(RecordingSave.splitParts(a + b), [a, b]);
      expect(RecordingSave.splitParts(a), [a]);
      expect(RecordingSave.splitParts(''), isEmpty);
    });

    test('a loaded game goes on in a new part after the earlier ones', () {
      RecordingSession.start(game);
      final first = RecordingSession.text;
      expect(RecordingSession.parts, 1);
      RecordingSession.start(game, previous: RecordingSave.splitParts(first));
      expect(RecordingSession.parts, 2);
      expect(RecordingSession.text.startsWith(first), isTrue);
      expect(RecordingSave.splitParts(RecordingSession.text).length, 2);
      RecordingSession.start(game); // a new game starts a new recording
      expect(RecordingSession.parts, 1);
    });
  });

  test('a long recording stays packed when loaded and reads like the unpacked one', () async {
    final from = RecordingSave.leavePackedFrom;
    addTearDown(() => RecordingSave.leavePackedFrom = from);
    RecordingSession.start(game);
    await SaveGameService.saveGame(game, name: 'one');
    final key = (await saves()).single['key'] as String;
    // Two parts and some lines, loaded once unpacked and once left packed.
    RecordingSession.start(game, previous: RecordingSave.splitParts(RecordingSession.text));
    RecordingSession.current!.lines.add('{"e":"cmd","t":1}');
    await SaveGameService.saveGame(game, name: 'two');
    final two = (await saves()).last['key'] as String;
    expect(two, isNot(key));

    Future<(String, int, int, int)> load(int leavePackedFrom) async {
      RecordingSave.leavePackedFrom = leavePackedFrom;
      await SaveGameService.loadGame(two);
      RecordingSession.start(game, previous: RecordingSave.pending);
      final earlier = RecordingSession.closed.map((c) => c.text).join();
      return (earlier, RecordingSession.parts, RecordingSession.entries, RecordingSession.length - RecordingSession.current!.toText().length);
    }

    final unpacked = await load(1 << 30);
    final packed = await load(0);
    expect(RecordingSave.pending!.single, isA<Uint8List>());
    expect(packed, unpacked);
    expect(unpacked.$2, 3);
    final again = await RecordingCodec.encodeChunksInBackground(RecordingSession.chunks);
    expect(RecordingCodec.decode(again), RecordingSession.text);
  });

  test('a damaged long recording does not take what is played after the load with it', () async {
    final from = RecordingSave.leavePackedFrom;
    addTearDown(() => RecordingSave.leavePackedFrom = from);
    RecordingSave.leavePackedFrom = 0;
    final random = Random(3);
    final lines = [for (var i = 0; i < 4000; i++) '{"e":"cmd","t":$i,"v":${random.nextInt(1 << 30)}}\n'].join();
    final text = '{"e":"start"}\n$lines';
    final sound = base64Decode(RecordingCodec.encode(text));
    final half = sound.length ~/ 2;
    final damaged = <String, List<int>>{
      'cut short': sound.sublist(0, half),
      'cut before the trailer': sound.sublist(0, sound.length - 8),
      'a byte changed': [...sound]..[half] ^= 0xff,
      'a stretch emptied': [...sound]..fillRange(half, half + 400, 0),
      'wrong checksum': [...sound]..[sound.length - 8] ^= 0xff,
      'nothing of it': List.filled(64, 7),
    };
    await SaveGameService.saveGame(game, name: 'one');
    final key = (await saves()).single['key'] as String;
    for (final entry in damaged.entries) {
      // At once, before the check is through, and after it.
      for (final checked in [false, true]) {
        final reason = '${entry.key}, ${checked ? 'checked' : 'at once'}';
        await (await SharedPreferences.getInstance()).setString(RecordingSave.keyFor(key), base64Encode(entry.value));
        await SaveGameService.loadGame(key);
        RecordingSession.start(game, previous: RecordingSave.pending);
        RecordingSession.current!.lines.add('{"e":"cmd","t":"after the load"}');
        if (checked) {
          for (var i = 0; i < 200 && RecordingSession.chunks.any((c) => c is UncheckedRecording); i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
          expect(RecordingSession.chunks.whereType<UncheckedRecording>(), isEmpty, reason: reason);
        }
        final stored = await RecordingCodec.encodeChunksInBackground(RecordingSession.chunks);
        final read = RecordingCodec.whole(base64Decode(stored));
        expect(read, isNotNull, reason: reason);
        expect(read, contains('after the load'), reason: reason);
        expect(read, RecordingSession.text, reason: reason);
      }
    }
    // A sound one is kept to the byte.
    await (await SharedPreferences.getInstance()).setString(RecordingSave.keyFor(key), base64Encode(sound));
    await SaveGameService.loadGame(key);
    RecordingSession.start(game, previous: RecordingSave.pending);
    final again = base64Decode(await RecordingCodec.encodeChunksInBackground(RecordingSession.chunks));
    expect(again.sublist(0, sound.length), sound);
  });

  group('packing finished rounds', () {
    late int packFrom;
    setUp(() {
      packFrom = RecordingSession.packFrom;
      RecordingSession.packFrom = 1;
    });
    tearDown(() => RecordingSession.packFrom = packFrom);

    test('the text and the counters are those of the unpacked recording, the stored string holds that text', () async {
      RecordingSession.start(game, previous: ['{"e":"start","note":"Straße 城市"}\n{"e":"cmd","t":1}\n']);
      final earlier = RecordingSession.text;
      final written = <String>[];
      void record(int round) {
        final line = '{"e":"round","t":$round,"name":"Zürich"}';
        written.add(line);
        RecordingSession.current!.lines.add(line);
      }

      record(1);
      record(2);
      await RecordingSession.pack();
      record(3);
      final packing = RecordingSession.pack();
      record(4); // while the packing runs
      await packing;
      record(5);
      final expected = '$earlier${written.join('\n')}\n';
      expect(RecordingSession.current!.lines, hasLength(3), reason: 'the start and the lines since the last packing');
      expect(RecordingSession.chunks.whereType<String>(), hasLength(2), reason: 'the rest is held packed');
      expect(RecordingSession.text, expected);
      expect(RecordingSession.length, expected.length);
      expect(RecordingSession.entries, 1 + written.length);
      expect(RecordingCodec.decode(await RecordingCodec.encodeChunksInBackground(RecordingSession.chunks)), expected);
    });

    test('a saved game gets the whole packed recording', () async {
      RecordingSession.start(game);
      RecordingSession.current!.lines.add('{"e":"cmd","t":1}');
      await RecordingSession.pack();
      final text = RecordingSession.text;
      expect(await SaveGameService.saveGame(game, name: 'packed'), isTrue);
      final key = (await saves()).single['key'] as String;
      expect(RecordingCodec.decode((await SharedPreferences.getInstance()).getString(RecordingSave.keyFor(key))!), text);
    });

    test('without a packed chunk the stored string is that of the whole text', () async {
      const chunks = ['{"e":"start"}\n', '{"e":"cmd","note":"Zürich"}\n'];
      expect(await RecordingCodec.encodeChunksInBackground(chunks), RecordingCodec.encode(chunks.join()));
    });

    test('a recording of several packed pieces is saved, loaded and replayed', () async {
      var state = game;
      var x = 5;
      Future<void> playRound() async {
        x = x == 5 ? 6 : 5;
        state = applyAll(state, [MoveUnit('player', 'lj', Position(x: x, y: 5))]);
        state = TurnService.finishRound(state, recordRound: true);
        await RecordingSession.pack();
      }

      RecordingSession.start(state);
      await playRound();
      await playRound();
      await playRound();
      final first = state;
      expect(RecordingSession.chunks.whereType<Uint8List>(), hasLength(3));
      expect(await SaveGameService.saveGame(state, name: 'first'), isTrue);
      var key = (await saves()).single['key'] as String;

      // Loaded and played on: the earlier part is packed, and more pieces follow it.
      state = (await SaveGameService.loadGame(key))!;
      RecordingSession.start(state, previous: RecordingSave.pending);
      await pumpEventQueue();
      await playRound();
      await playRound();
      await RecordingSession.closed.single.pack();
      expect(RecordingSession.chunks.whereType<Uint8List>(), hasLength(3));
      final text = RecordingSession.text;
      await SaveGameService.deleteSave(key);
      expect(await SaveGameService.saveGame(state, name: 'second'), isTrue);
      key = (await saves()).single['key'] as String;

      // The decoder of the browser reads the pieces as the one of the phone does.
      final stored = (await SharedPreferences.getInstance()).getString(RecordingSave.keyFor(key))!;
      expect(utf8.decode(const GZipDecoderWeb().decodeBytes(base64Decode(stored))), text);
      expect(await SaveGameService.loadGame(key), isNotNull);
      expect(RecordingSave.pending!.join(), text); // (short enough to be unpacked at the load)
      final replays = [for (final part in RecordingSave.pending!.cast<String>()) GameRecorder.replay(part)];
      expect(replays.map((r) => r.exact), [true, true]);
      expect(replays.map((r) => r.rounds), [3, 2]);
      expect(replays.first.state.turn, first.turn);
      expect(GameRecorder.checksum(replays.last.state), GameRecorder.checksum(state));
    });
  });

  test('every part of a recording names the app version and build', () {
    debugBuildNumber = '512';
    addTearDown(() => debugBuildNumber = null);
    RecordingSession.start(game);
    final notes = (jsonDecode(RecordingSession.text.split('\n').first) as Map)['notes'] as Map;
    expect(notes['appVersion'], appVersion);
    expect(notes['build'], '512');
  });

  group('saving with the game', () {
    test('the recording is saved with the game and comes back when it is loaded', () async {
      RecordingSession.start(game);
      final text = RecordingSession.text;
      expect(await SaveGameService.saveGame(game, name: 'one'), isTrue);
      final key = (await saves()).single['key'] as String;
      expect((await SharedPreferences.getInstance()).containsKey(RecordingSave.keyFor(key)), isTrue);

      RecordingSave.pending = null;
      expect(await SaveGameService.loadGame(key), isNotNull);
      expect(RecordingSave.pending, RecordingSave.splitParts(text));
    });

    test('the part from before a load is saved again with the next save', () async {
      RecordingSession.start(game);
      await SaveGameService.saveGame(game, name: 'one');
      final key = (await saves()).single['key'] as String;
      await SaveGameService.loadGame(key);
      RecordingSession.start(game, previous: RecordingSave.pending);
      RecordingSave.pending = null;
      await pause();
      await SaveGameService.saveGame(game, name: 'two');
      final second = (await saves()).firstWhere((s) => s['name'] == 'two')['key'] as String;
      await SaveGameService.loadGame(second);
      expect(RecordingSave.pending!.length, 2, reason: 'both parts of the game are kept');
    });

    test('a save without a recording loads as before (an empty recording)', () async {
      await SaveGameService.saveGame(game, name: 'plain'); // nothing recording yet
      final key = (await saves()).single['key'] as String;
      expect((await SharedPreferences.getInstance()).containsKey(RecordingSave.keyFor(key)), isFalse);
      expect(await SaveGameService.loadGame(key), isNotNull);
      expect(RecordingSave.pending, isEmpty);
    });

    test('an unreadable recording never stops the game from loading', () async {
      await SaveGameService.saveGame(game, name: 'one');
      final key = (await saves()).single['key'] as String;
      (await SharedPreferences.getInstance()).setString(RecordingSave.keyFor(key), 'garbage');
      expect(await SaveGameService.loadGame(key), isNotNull);
      expect(RecordingSave.pending, isEmpty);
    });

    test('a long recording is kept whole, however large', () async {
      final random = Random(7); // random text does not pack: a recording that stays large
      final big = '{"e":"start"}\n${String.fromCharCodes(List.generate(3500000, (_) => 33 + random.nextInt(90)))}\n';
      RecordingSave.textToSave = () => [big];
      expect(await SaveGameService.saveGame(game, name: 'big'), isTrue);
      expect(SaveGameService.lastProblem, isNull);
      final key = (await saves()).single['key'] as String;
      await SaveGameService.loadGame(key);
      expect(RecordingCodec.expand(RecordingSave.pending!.single as Uint8List), big); // a long one stays packed
    });

    test('deleting a save deletes its recording', () async {
      RecordingSession.start(game);
      await SaveGameService.saveGame(game, name: 'one');
      final key = (await saves()).single['key'] as String;
      await SaveGameService.deleteSave(key);
      expect((await SharedPreferences.getInstance()).containsKey(RecordingSave.keyFor(key)), isFalse);
      expect(await saves(), isEmpty);
    });

    test('two saves in the same millisecond keep their own keys', () async {
      await SaveGameService.saveGame(game, name: 'a');
      await SaveGameService.saveGame(game, name: 'b');
      final keys = (await saves()).map((s) => s['key']).toSet();
      expect(keys.length, 2);
    });
  });

  group('autosave', () {
    test('three autosaves are kept, with their recordings; other saves stay', () async {
      RecordingSession.start(game);
      await SaveGameService.saveGame(game, name: 'my save');
      for (var i = 0; i < 5; i++) {
        await pause();
        expect(await SaveGameService.autoSave(game), isTrue);
      }
      final all = await saves();
      expect(all.where((s) => (s['name'] as String).startsWith('Autosave')).length, 3);
      expect(all.where((s) => s['name'] == 'my save').length, 1);
      final prefs = await SharedPreferences.getInstance();
      final recordings = prefs.getKeys().where((k) => k.startsWith(RecordingSave.keyPrefix)).length;
      expect(recordings, 4, reason: 'three autosaves and the one save, nothing left over');
    });

    /// Plays one autosave after the other (at these minutes, of one game unless [games] says) and keeps three.
    List<int> kept(List<int> minutes, {List<String>? games}) {
      final list = <Map<String, dynamic>>[];
      for (final (i, m) in minutes.indexed) {
        list.add({'timestamp': DateTime(2026, 1, 1, 0, m).toIso8601String(), 'game': games?[i] ?? 'a'});
        while (list.length > SaveGameService.autoSavesKept) {
          list.removeAt(SaveGameService.autoSaveToDrop(list));
        }
      }
      return [for (final s in list) DateTime.parse(s['timestamp'] as String).difference(DateTime(2026)).inMinutes];
    }

    test('the newest is kept, and two older ones some 15 minutes apart', () {
      expect(kept([0, 1, 2, 3, 4, 5]), [0, 4, 5]);
      expect(kept([for (var m = 0; m <= 50; m++) m]), [30, 45, 50]);
    });

    test('the last autosave of a game stays when the next game saves', () {
      final games = ['a', 'a', 'a', 'b', 'b'];
      expect(kept([0, 20, 21, 22, 23], games: games), [20, 21, 23]);
    });

    test('the newest autosave or quick save is found for "Load Last Autosave"', () async {
      await SaveGameService.saveGame(game, name: 'Quick Save');
      await pause();
      await SaveGameService.autoSave(game);
      final latest = await SaveGameService.latestAutoOrQuickSave();
      expect((latest!['name'] as String).startsWith('Autosave'), isTrue);
      await pause();
      await SaveGameService.saveGame(game, name: 'Quick Save');
      expect((await SaveGameService.latestAutoOrQuickSave())!['name'], 'Quick Save');
    });

    test('there is none when nothing was saved', () async {
      expect(await SaveGameService.latestAutoOrQuickSave(), isNull);
    });
  });

  group('AutoSaver', () {
    late GameState state;
    late List<int> savedRounds;

    var over = false;

    AutoSaver make({bool works = true}) {
      state = game;
      over = false;
      savedRounds = [];
      return AutoSaver(
        read: () => state,
        save: (s) async {
          savedRounds.add(s.turn);
          return works;
        },
        isOver: (_) => over,
      );
    }

    test('saves a running game, and not again while nothing happened', () async {
      final saver = make();
      expect(await saver.tick(), isTrue);
      expect(await saver.tick(), isFalse);
      expect(savedRounds.length, 1);
      expect(await saver.tick(force: true), isTrue);
    });

    test('saves every round, and again inside a round once the game has changed', () async {
      final saver = make();
      await saver.tick();
      state = state.copyWith(turn: state.turn + 1);
      expect(await saver.tick(), isTrue);
      // A move in the same round, then the app goes to the background.
      state = state.copyWith();
      expect(await saver.tick(), isTrue);
      expect(savedRounds.length, 3);
    });

    test('a game that is over or not started is not saved', () async {
      final saver = make();
      over = true;
      expect(await saver.tick(), isFalse);
      expect(savedRounds, isEmpty);
      over = false;
      state = GameState.empty();
      expect(await saver.tick(), isFalse, reason: 'no players: the game has not started');
      expect(savedRounds, isEmpty);
    });

    test('a failed save is tried again at the next tick', () async {
      final saver = make(works: false);
      expect(await saver.tick(), isFalse);
      expect(await saver.tick(), isFalse);
      expect(savedRounds.length, 2, reason: 'nothing was saved, so it tries again');
    });

    test('a tick while a save is written waits for it and saves the game of then; several make one save', () async {
      state = game;
      var running = 0, most = 0;
      final saved = <GameState>[];
      final gates = <Completer<bool>>[];
      final saver = AutoSaver(
        read: () => state,
        save: (s) async {
          saved.add(s);
          most = max(most, ++running);
          final gate = Completer<bool>();
          gates.add(gate);
          final ok = await gate.future;
          running--;
          return ok;
        },
        isOver: (_) => false,
      );
      final first = saver.tick();
      // Two rounds end while the first one is written.
      final later = state = state.copyWith(turn: state.turn + 1);
      final second = saver.tick(), third = saver.tick();
      expect(saved.length, 1);
      gates[0].complete(true);
      expect(await first, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(saved.length, 2);
      expect(saved.last, same(later));
      gates[1].complete(true);
      expect(await second, isTrue);
      expect(await third, isFalse);
      expect(saved.length, 2);
      expect(most, 1, reason: 'never two at once');
    });

    test('who waits for a save when the screen is gone saves nothing', () async {
      state = game;
      var saves = 0;
      final gate = Completer<bool>();
      final saver = AutoSaver(
          read: () => state, save: (s) => ++saves > 0 ? gate.future : gate.future, isOver: (_) => false);
      final first = saver.tick();
      final waiting = saver.tick(force: true);
      saver.close();
      gate.complete(true);
      expect(await first, isTrue);
      expect(await waiting, isFalse);
      expect(saves, 1);
    });

    test('a save that throws does not block the next one', () async {
      state = game;
      var fails = true;
      final saver = AutoSaver(
        read: () => state,
        save: (s) async => fails ? throw StateError('no') : true,
        isOver: (_) => false,
      );
      await expectLater(saver.tick(), throwsStateError);
      fails = false;
      expect(await saver.tick(), isTrue);
    });

    test('a new or loaded game starts the count again', () async {
      final saver = make();
      await saver.tick();
      saver.reset();
      expect(await saver.tick(), isTrue);
    });
  });

  test('the recording parts from a save are plain JSON lines', () {
    RecordingSession.start(game);
    for (final line in RecordingSession.text.trim().split('\n')) {
      expect(() => jsonDecode(line), returnsNormally);
    }
  });
}
