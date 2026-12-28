// Saves of the removed "Classic" world: the terrain of a save is made from its seed, and the generator of that world
// is gone. Such a save is refused with a message, and it is neither deleted nor written over.
import 'dart:convert';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/storage/save_codec.dart';
import 'package:flutter_city_frontend/services/storage/save_store.dart';
import 'package:flutter_city_frontend/ui3d/hud/save_load_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

const message = 'This save uses the old Classic world, which is no longer part of the game, so it cannot be loaded. '
    'The save has been kept.';

GameState game(int turn) => GameState(
      map: TileMap(seed: 9),
      units: const [],
      buildings: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: turn,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );

/// A save as the game wrote it while the Classic world existed, with its entry in the save list. Returns the text stored.
Future<String> putClassicSave(String key, String name, {String timestamp = '2026-01-01T10:00:00'}) async {
  final json = jsonDecode(jsonEncode(game(3).toJson())) as Map<String, dynamic>;
  (json['map'] as Map<String, dynamic>)['style'] = 'classic';
  final text = SaveCodec.pack(jsonEncode(json));
  final store = await SaveStore.instance();
  await store.write(key, text);
  await store.writeList('game_save_list', [
    ...await store.readList('game_save_list'),
    jsonEncode({'key': key, 'name': name, 'timestamp': timestamp}),
  ]);
  return text;
}

Future<String?> stored(String key) async => (await SaveStore.instance()).read(key);
Future<List<String>> listed() async => [for (final s in await SaveGameService.getSaveList()) s['key'] as String];

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SaveGameService.exploredToSave = null;
    SaveGameService.pendingExplored = null;
    SaveGameService.lastLoadProblem = null;
  });

  test('a Classic save is not loaded, says why and stays as it was', () async {
    final text = await putClassicSave('game_save_1', 'fort');
    expect(await SaveGameService.loadGame('game_save_1'), isNull);
    expect(SaveGameService.lastLoadProblem, LoadProblem.removedWorld);
    expect(SaveGameService.loadMessage('failed'), message);
    expect(await stored('game_save_1'), text);
    expect(await listed(), ['game_save_1']);
  });

  test('the next load forgets the reason', () async {
    await putClassicSave('game_save_1', 'fort');
    await SaveGameService.loadGame('game_save_1');
    await SaveGameService.saveGame(game(4), name: 'new');
    final key = (await listed()).last;
    expect((await SaveGameService.loadGame(key))?.turn, 4);
    expect(SaveGameService.lastLoadProblem, isNull);
    expect(SaveGameService.loadMessage('failed'), 'failed');
  });

  test('later autosaves do not push a Classic autosave out, and still keep only three of their own', () async {
    final text = await putClassicSave('game_save_1', 'Autosave');
    for (var turn = 1; turn <= 5; turn++) {
      expect(await SaveGameService.autoSave(game(turn)), isTrue);
    }
    expect(await stored('game_save_1'), text);
    final keys = await listed();
    expect(keys, contains('game_save_1'));
    expect([for (final k in keys.where((k) => k != 'game_save_1')) (await SaveGameService.loadGame(k))!.turn], [1, 4, 5], reason: 'the first, the one before and the newest');
  });

  test('a new quick save is a save of its own: the Classic one is not written over', () async {
    final text = await putClassicSave('game_save_1', 'Quick Save');
    expect(await SaveGameService.saveGame(game(2), name: 'Quick Save'), isTrue);
    expect(await stored('game_save_1'), text);
    expect((await listed()).length, 2);
    expect((await SaveGameService.latestAutoOrQuickSave())!['key'], isNot('game_save_1'));
  });

  Future<ProviderContainer> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(game(7));
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: MaterialApp(home: home)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> tapAndWait(WidgetTester tester, Finder what) async {
    await tester.tap(what);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  }

  testWidgets('the load window of a game says why and leaves the running game alone', (tester) async {
    await tester.runAsync(() => putClassicSave('game_save_1', 'Before the war'));
    final container = await pump(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(onPressed: () => SaveLoad3D.show(context, saving: false), child: const Text('open')),
          ),
        ));
    await tapAndWait(tester, find.text('open'));
    await tapAndWait(tester, find.text('Before the war'));
    // (A snack bar shows on every scaffold on screen: the game's and the window's.)
    expect(find.text(message), findsWidgets);
    expect(container.read(gameStateProvider).turn, 7);
    expect(await tester.runAsync(listed), ['game_save_1']);
  });

  testWidgets('Continue on the start screen says why', (tester) async {
    await tester.runAsync(() => putClassicSave('game_save_1', 'Autosave'));
    final container = await pump(tester, const StartScreen());
    await tapAndWait(tester, find.byKey(const ValueKey('continue')));
    expect(find.text(message), findsOneWidget);
    expect(container.read(gameStateProvider).turn, 7);
  });
}
