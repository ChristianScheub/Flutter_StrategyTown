import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/developer_mode.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/recording/recording_save.dart';
import 'package:flutter_city_frontend/services/recording/recording_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final developer in [true, false]) {
  testWidgets('a game can be left for the main menu and continued again, ${developer ? 'recorded' : 'without a recording'}', (tester) async {
    SharedPreferences.setMockInitialValues({});
    DeveloperMode.instance = DeveloperMode(developer);
    addTearDown(() => DeveloperMode.instance = DeveloperMode());
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    // The test font is much wider than the real one, so the game's own panels may report an
    // overflow here; this test is about leaving and returning.
    final report = FlutterError.onError!;
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('overflowed')) report(details);
    };
    addTearDown(() => FlutterError.onError = report);

    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: StartScreen())));
    await settle();
    await tester.tap(find.byKey(const ValueKey('new-game')));
    await settle();
    await tester.tap(find.byKey(const ValueKey('start-game')));
    await settle();
    expect(find.byType(GameScreen), findsOneWidget);
    expect(RecordingSession.parts, developer ? 1 : 0, reason: 'a game from the start screen is recorded from the beginning');

    for (var round = 0; round < 2; round++) {
      await tester.tap(find.byKey(const ValueKey('barMore')));
      await settle();
      await tester.tap(find.byKey(const ValueKey('more-saveload')));
      await settle();
      await tester.tap(find.byKey(const ValueKey('more-main_menu')));
      await settle();
      await tester.tap(find.widgetWithText(FilledButton, 'Main menu'));
      await settle();
      expect(find.byType(GameScreen), findsNothing);
      expect(tester.takeException(), isNull);
      final prefs = await tester.runAsync(SharedPreferences.getInstance);
      expect(prefs!.getKeys().where((k) => k.startsWith(RecordingSave.keyPrefix)), developer ? isNotEmpty : isEmpty,
          reason: 'the save keeps the recording');
      await tester.tap(find.byKey(const ValueKey('continue')));
      await settle();
      expect(find.byType(GameScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(RecordingSession.parts, developer ? round + 2 : 0, reason: 'the loaded game brings its earlier parts and starts one more');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    FlutterError.onError = report;
  });
  }
}
