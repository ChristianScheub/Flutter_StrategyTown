// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/about/about_window.dart';
import 'package:flutter_city_frontend/screens/start/campaign_screen.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/setup_choice.dart';
import 'package:flutter_city_frontend/services/store/access.dart';
import 'package:flutter_city_frontend/services/store/full_version.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_shop.dart';

/// The ways into what only the full version has: each is shut in a store build that has not bought, and nothing of it
/// shows anywhere else.
Future<void> _show(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(ProviderScope(child: MaterialApp(home: screen)));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(ValueKey(key)));
  await tester.pump();
  await tester.tap(find.byKey(ValueKey(key)));
  await _settle(tester);
}

void main() {
  final window = find.byKey(const ValueKey('full-version-buy'));
  setUpAll(Campaign.install);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(unlockFullVersion);

  testWidgets('every other build shows no trace of a purchase', (tester) async {
    await _show(tester, const StartScreen());
    expect(find.byKey(const ValueKey('full-version')), findsNothing);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    await _show(tester, const GameSetupScreen(initial: GameSetup()));
    expect(find.byKey(const ValueKey('full-version-more')), findsNothing);
    expect(find.textContaining('Full version'), findsNothing);
  });

  testWidgets('the privacy policy speaks of the purchase only in a build that sells', (tester) async {
    for (final sells in [false, true]) {
      if (sells) await lockFullVersion();
      await _show(tester, const AboutWindow());
      await _tap(tester, 'about-privacy');
      expect(find.textContaining('full version', findRichText: true), sells ? findsWidgets : findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a locked button opens the window, "Not now" leads back, buying opens it', (tester) async {
    final shop = await lockFullVersion();
    await _show(tester, const StartScreen());
    expect(find.byKey(const ValueKey('full-version')), findsOneWidget);
    await _tap(tester, 'scenario-game');
    expect(window, findsOneWidget);
    expect(find.text('Buy for 2,99 €'), findsOneWidget);
    await _tap(tester, 'full-version-later');
    expect(window, findsNothing);
    expect(find.byKey(const ValueKey('scenario-game')), findsOneWidget);

    shop.later = PurchaseStatus.purchased;
    await _tap(tester, 'full-version');
    await _tap(tester, 'full-version-buy');
    expect(window, findsNothing);
    expect(find.byKey(const ValueKey('full-version')), findsNothing);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
  });

  testWidgets('without the store there is nothing to buy, and it can be asked again', (tester) async {
    final shop = await lockFullVersion(given: FakeShop()..reachable = false);
    await _show(tester, const StartScreen());
    await _tap(tester, 'full-version');
    expect(tester.widget<FilledButton>(window).onPressed, isNull);
    expect(find.text('The store cannot be reached right now.'), findsOneWidget);
    shop.reachable = true;
    await _tap(tester, 'full-version-retry');
    expect(tester.widget<FilledButton>(window).onPressed, isNotNull);
  });

  testWidgets('a locked chapter offers the full version from the list and from its card', (tester) async {
    await lockFullVersion();
    await _show(tester, const CampaignScreen(showChapter: 'caesar'));
    await _tap(tester, 'open-caesar');
    expect(window, findsOneWidget);
    await _tap(tester, 'full-version-later');
    await _tap(tester, 'chapter-counter');
    await _tap(tester, 'list-hannibal');
    expect(window, findsOneWidget);
    await _tap(tester, 'full-version-later');
    await _tap(tester, 'list-alexander');
    expect(window, findsNothing);
    expect(find.byKey(const ValueKey('open-alexander')), findsOneWidget);
  });

  testWidgets('the free game without the full version is the small world against one rival', (tester) async {
    await lockFullVersion();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SetupChoice? chosen;
    await _show(
        tester,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('ask'),
                onPressed: () async => chosen = await GameSetupScreen.ask(context, Scenario.free),
                child: const Text('ask'))));
    await _tap(tester, 'ask');
    expect(tester.widget<Text>(find.byKey(const ValueKey('rival-count'))).data, '1');
    expect(find.byKey(const ValueKey('distance-near')), findsNothing);
    for (final lock in ['more', 'preset-first', 'preset-mixed', 'world-mine', 'full-version-more']) {
      await _tap(tester, lock);
      expect(window, findsOneWidget, reason: lock);
      await _tap(tester, 'full-version-later');
    }
    await _tap(tester, 'start-game');
    expect(chosen!.setup.opponents, 1);
    expect(chosen!.drawn!.name, Access.smallWorldName);
    expect(chosen!.endless, isFalse);
    expect(FullVersion.access.freeGame(chosen!.setup, chosen!.drawn), isTrue);
  });

  testWidgets('every way to a saved game is shut: Continue and the list offer the full version', (tester) async {
    final state = ScenarioStart.build(Campaign.byId('caesar_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    expect(await tester.runAsync(() => SaveGameService.autoSave(state)), isTrue);
    await lockFullVersion();
    await _show(tester, const StartScreen());
    await _tap(tester, 'continue');
    expect(find.byKey(const ValueKey('full-version-save')), findsOneWidget);
    await _tap(tester, 'full-version-later');
    expect(find.byKey(const ValueKey('continue')), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await _tap(tester, 'load-game');
    await _tap(tester, 'load-this');
    expect(find.byKey(const ValueKey('full-version-save')), findsOneWidget);
  });

  test('autosaves that wait for the full version are not thrown away', () async {
    final locked = ScenarioStart.build(Campaign.byId('caesar_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    expect(await SaveGameService.autoSave(locked), isTrue);
    final open = ScenarioStart.build(Campaign.byId('foundations_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    await lockFullVersion();
    for (var i = 0; i < SaveGameService.autoSavesKept + 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(await SaveGameService.autoSave(open), isTrue);
    }
    expect(await SaveGameService.getSaveList(), hasLength(SaveGameService.autoSavesKept + 1));
  });

  test('a save of something locked does not load, stays stored and hands nothing over', () async {
    final state = ScenarioStart.build(Campaign.byId('caesar_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    expect(await SaveGameService.saveGame(state, name: 'Kept'), isTrue);
    final key = (await SaveGameService.getSaveList()).single['key'] as String;
    await lockFullVersion();
    SaveGameService.pendingExplored = null;
    expect(await SaveGameService.loadGame(key), isNull);
    expect(SaveGameService.lastLoadProblem, LoadProblem.needsFullVersion);
    expect(SaveGameService.pendingExplored, isNull);
    expect(await SaveGameService.getSaveList(), hasLength(1));
    unlockFullVersion();
    expect(await SaveGameService.loadGame(key), isNotNull);
  });
}
