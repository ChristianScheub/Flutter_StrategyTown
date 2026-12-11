// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/ui3d/hud/save_load_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  GameState game(int turn) => GameState(
        map: TileMap(),
        units: const [],
        buildings: const [],
        resources: ResourcesCollection.initial(),
        cameraPosition: const Position(x: 0, y: 0),
        turn: turn,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
      );

  Future<ProviderContainer> open(WidgetTester tester, {required bool saving}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(game(7));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(onPressed: () => SaveLoad3D.show(context, saving: saving), child: const Text('open')),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    return container;
  }

  test('save times read like a person would say them', () {
    final now = DateTime(2026, 5, 10, 12);
    expect(SaveEntry.ago(now.subtract(const Duration(seconds: 20)), now), 'just now');
    expect(SaveEntry.ago(now.subtract(const Duration(minutes: 5)), now), '5 min ago');
    expect(SaveEntry.ago(now.subtract(const Duration(hours: 3)), now), '3 h ago');
    expect(SaveEntry.ago(now.subtract(const Duration(days: 1, hours: 2)), now), 'yesterday');
    expect(SaveEntry.ago(DateTime(2026, 1, 2), now), '2.1.2026');
  });

  test('every save shows its round and when, in one format', () {
    final now = DateTime(2026, 12, 11, 10);
    expect(SaveEntry('k', 'Save', now.subtract(const Duration(minutes: 7)), 8).details(now), 'Round 8 · 7 min ago');
    expect(SaveEntry('k', 'Save', DateTime(2026, 12, 9, 9, 5), 2).details(now), 'Round 2 · 9 Dec, 09:05');
    expect(SaveEntry('k', 'Save', DateTime(2025, 3, 1, 18, 30), 2).details(now), 'Round 2 · 1 Mar 2025, 18:30');
    // Saves from before the round was kept show only when.
    expect(SaveEntry('k', 'Old', now.subtract(const Duration(hours: 2))).details(now), '2 h ago');
  });

  test('a save keeps the round it was made in', () async {
    SharedPreferences.setMockInitialValues({});
    await SaveGameService.saveGame(game(3));
    final entry = SaveEntry.of((await SaveGameService.getSaveList()).single);
    expect(entry.name, 'Save');
    expect(entry.turn, game(3).turn);
  });

  testWidgets('one tap on a save loads it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => SaveGameService.saveGame(game(3), name: 'Before the war'));
    final container = await open(tester, saving: false);
    expect(find.text('Before the war'), findsOneWidget);
    final row = tester.getSize(find.ancestor(of: find.text('Before the war'), matching: find.byType(InkWell)).first);
    expect(row.height, greaterThanOrEqualTo(56));
    await tester.tap(find.text('Before the war'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(container.read(gameStateProvider).turn, 3);
    expect(find.text('Load game'), findsNothing);
  });

  testWidgets('saving can replace an older save', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => SaveGameService.saveGame(game(3), name: 'Main'));
    await open(tester, saving: true);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Main'));
    await tester.pump();
    expect(find.text('Replace'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('saveButton')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    final saves = await tester.runAsync(SaveGameService.getSaveList);
    expect(saves!.map((s) => s['name']), ['Main'], reason: 'the old one was replaced, not doubled');
    final loaded = await tester.runAsync(() => SaveGameService.loadGame(saves.single['key'] as String));
    expect(loaded!.turn, 7);
  });
}
