// Back (Android's gesture or button, the browser's back) in a running game: it closes what is open, one thing at a time,
// and with nothing open it asks before it leaves, with the same window as More › Main menu.
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  /// A new game, opened from the start screen.
  Future<ProviderContainer> start(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The test font is much wider than the real one: an overflow is not what this is about.
    final report = FlutterError.onError!;
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('overflowed')) report(details);
    };
    addTearDown(() => FlutterError.onError = report);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const MaterialApp(home: StartScreen())));
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('new-game')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('start-game')));
    await settle(tester);
    expect(find.byType(GameScreen), findsOneWidget);
    return container;
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  final question = find.text('Back to the main menu?');

  testWidgets('back asks before it leaves; back once more stays', (tester) async {
    final c = await start(tester);
    // (a new game has the settler selected)
    c.read(gameControllerProvider).clearSelection();
    await settle(tester);
    await back(tester);
    expect(question, findsOneWidget);
    expect(find.byType(GameScreen), findsOneWidget);
    await back(tester);
    expect(question, findsNothing);
    expect(find.byType(GameScreen), findsOneWidget);

    await back(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Main menu'));
    await settle(tester);
    expect(find.byType(GameScreen), findsNothing);
    expect(find.byKey(const ValueKey('continue')), findsOneWidget, reason: 'it was saved first');
  });

  testWidgets('loading the last autosave asks first, keeps the running game and loads the one asked for', (tester) async {
    final c = await start(tester);
    c.read(gameControllerProvider).clearSelection();
    await tester.runAsync(() => SaveGameService.saveGame(c.read(gameStateProvider), name: 'Quick Save'));
    Future<void> round() async {
      c.read(gameControllerProvider).endTurn();
      await settle(tester);
    }

    await round();
    final running = c.read(gameStateProvider).turn;
    Future<void> load() async {
      await tester.tap(find.byKey(const ValueKey('barMore')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('quick-autosave')));
      await settle(tester);
    }

    await load();
    expect(find.text('Load the last autosave?'), findsOneWidget);
    await back(tester);
    expect(find.text('Load the last autosave?'), findsNothing);
    expect(c.read(gameStateProvider).turn, running, reason: 'stayed');

    await load();
    await tester.tap(find.widgetWithText(FilledButton, 'Load'));
    await settle(tester);
    expect(c.read(gameStateProvider).turn, running - 1, reason: 'the save asked for, not the one just made');
    final saves = await tester.runAsync(SaveGameService.getSaveList);
    final kept = saves!.where((s) => s['name'] == SaveGameService.autoSaveName).toList();
    expect(kept, hasLength(1), reason: 'the game that was running is kept');
    final state = await tester.runAsync(() => SaveGameService.loadGame(kept.single['key'] as String));
    expect(state!.turn, running);
  });

  testWidgets('back closes a window, then what is being chosen, then the selection, and only then asks', (tester) async {
    final c = await start(tester);
    final state = c.read(gameStateProvider);
    final unit = state.units.firstWhere((u) => u.ownerID == state.currentPlayerId);
    c.read(gameControllerProvider).selectUnit(unit.id);
    c.read(travelPickProvider.notifier).state = unit.id;
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await settle(tester);

    await back(tester);
    expect(find.byKey(const ValueKey('more-saveload')), findsNothing, reason: 'the window closed');
    expect(c.read(travelPickProvider), unit.id);

    await back(tester);
    expect(c.read(travelPickProvider), isNull, reason: 'the choosing of a destination ended');
    expect(c.read(selectionProvider).unitId, unit.id);

    await back(tester);
    expect(c.read(selectionProvider).unitId, isNull, reason: 'the selection is gone');
    expect(question, findsNothing);
    expect(find.byType(GameScreen), findsOneWidget);

    await back(tester);
    expect(question, findsOneWidget);
    await back(tester);
  });
}
