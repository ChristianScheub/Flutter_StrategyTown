import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/storage/save_codec.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// [body] with the pauses of the save counted (the zero timers it asks for).
Future<int> pausesOf(Future<void> Function() body) async {
  var pauses = 0;
  await runZoned(body, zoneSpecification: ZoneSpecification(createTimer: (self, parent, zone, duration, run) {
    if (duration == Duration.zero) pauses++;
    return parent.createTimer(zone, duration, run);
  }));
  return pauses;
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late GameState game;
  final normalSlice = SaveGameService.slice;

  setUpAll(() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStarterProvider).startNow(europe2020, const GameSetup(levels: ['easy']), faction: 'DEU');
    game = c.read(gameStateProvider);
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SaveGameService.exploredToSave = null;
    SaveGameService.slice = Duration.zero; // a pause between all pieces
  });
  tearDown(() {
    SaveGameService.slice = normalSlice;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  Future<String> stored(String key) async => SaveCodec.unpack((await (await SaveStore.instance()).read(key))!);
  void leaveApp() {
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      binding.handleAppLifecycleStateChanged(state);
    }
  }

  test('with the app in use the game is written with pauses', () async {
    expect(await pausesOf(() => SaveGameService.autoSave(game)), greaterThan(10));
  });

  test('a save made as the app is left has no pauses and is whole', () async {
    leaveApp();
    expect(await pausesOf(() async => expect(await SaveGameService.autoSave(game), isTrue)), 0);
    final save = (await SaveGameService.getSaveList()).single;
    expect(await stored(save['key'] as String), jsonEncode(game.toJson()));
  });

  test('a save that is being written when the app is left is finished without another pause', () async {
    var pauses = 0;
    late int atLeaving;
    await runZoned(() async => expect(await SaveGameService.autoSave(game), isTrue),
        zoneSpecification: ZoneSpecification(createTimer: (self, parent, zone, duration, run) {
      if (duration == Duration.zero && ++pauses == 3) {
        leaveApp();
        atLeaving = pauses;
      }
      return parent.createTimer(zone, duration, run);
    }));
    expect(pauses, atLeaving);
    final save = (await SaveGameService.getSaveList()).single;
    expect(await stored(save['key'] as String), jsonEncode(game.toJson()));
  });

  test('an older save that is written for longer stays the older one', () async {
    final later = game.copyWith(turn: game.turn + 1);
    final older = SaveGameService.autoSave(game); // many pauses
    SaveGameService.slice = const Duration(hours: 1); // the later one is written first
    expect(await SaveGameService.autoSave(later), isTrue);
    expect(await older, isTrue);

    final saves = await SaveGameService.getSaveList();
    expect(saves.map((s) => s['round']), [game.turn, later.turn], reason: 'the later save is done first; both are kept, in the order they were asked for');
    expect(saves.map((s) => s['key']).toSet(), hasLength(2));
    final newest = (await SaveGameService.latestAutoOrQuickSave())!;
    expect(newest['round'], later.turn);
    expect(await stored(newest['key'] as String), jsonEncode(later.toJson()));
  });
}
