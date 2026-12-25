// The screens of a great battle (mission Alesia): the act panel, a new act, the flight of the enemy army and the save
// of a rebuilt mission.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/campaign_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_save.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/act_panel.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_nav.dart';
import 'package:flutter_city_frontend/ui3d/hud/mission_panel.dart';
import 'package:flutter_city_frontend/ui3d/hud/save_load_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'alesia_world.dart';

const sizes = [Size(390, 844), Size(844, 390), Size(800, 330), Size(360, 640)];

void main() {
  setUpAll(Campaign.install);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  /// The HUD around the panels has a few things that do not fit twice as large text (the badge at END TURN); what is
  /// looked at here is measured below.
  void allowOverflows() {
    final report = FlutterError.onError!;
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('overflowed')) report(details);
    };
  }

  /// [MissionPanel] alone, on a phone (where it starts closed).
  Future<void> alone(WidgetTester tester, GameState state, [void Function(Position)? onLookAt]) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Align(alignment: Alignment.topLeft, child: MissionPanel(state: state, onLookAt: onLookAt)))));
  }

  Future<ProviderContainer> open(WidgetTester tester, {Size size = const Size(390, 844), double scale = 1, GameState? state, Widget? home}) async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.saveEraCoachSeen(true);
    AutoHarvestSave.areaToSave.clear();
    SaveGameService.exploredToSave = null;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(state ?? alesiaStart());
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: AppTheme.lightTheme,
            localizationsDelegates: AppTexts.delegates,
            supportedLocales: AppTexts.locales,
            home: home ?? const GameScreen())));
    await settle(tester);
    return container;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  String line(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('act-line'))).textSpan!.toPlainText();

  group('act panel', () {
    for (final size in sizes) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets('${size.width.toInt()}x${size.height.toInt()} at $scale', (tester) async {
          if (scale > 1.3) allowOverflows();
          await open(tester, size: size, scale: scale);
          final bar = tester.getRect(find.byType(HudBar)).top;
          final closed = find.byKey(const ValueKey('mission-goals-open'));
          expect(line(tester), 'Act 1 · Close the inner ring · Enemy 62/62');
          expect(tester.getSize(closed).height, greaterThanOrEqualTo(48));
          expect(tester.getRect(closed).bottom, lessThanOrEqualTo(bar));
          await tester.tap(closed);
          await settle(tester);
          final panel = tester.getRect(find.byKey(const ValueKey('mission-goals')));
          expect(panel.height, lessThanOrEqualTo(size.height * (size.width > size.height ? 0.45 : 0.25) + 0.5));
          expect(panel.bottom, lessThanOrEqualTo(bar));
          expect(tester.getSize(find.byKey(const ValueKey('mission-goals-close'))).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(find.byKey(const ValueKey('act-goal-ring'))).height, greaterThanOrEqualTo(48));
          // What does not fit says so.
          expect(find.byKey(const ValueKey('scrollHint')), findsOneWidget);
          await close(tester);
        });
      }
    }

    testWidgets('says the act, the enemy and when it flees; a goal shows its place', (tester) async {
      final looked = <Position>[];
      await alone(tester, alesiaStart(), looked.add);
      await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
      await tester.pumpAndSettle();
      expect(find.text('Act 1: Deploy'), findsOneWidget);
      expect(find.text('Enemy army: 62 of 62 units'), findsOneWidget);
      expect(find.text('The enemy flees below 22 units or if its general falls'), findsOneWidget);
      expect(find.text('Round 1 of 90'), findsOneWidget);
      expect(find.text('Lose no wall'), findsOneWidget);
      expect(find.bySemanticsLabel('Close the inner ring, not done. Show on the map'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('act-goal-ring')));
      await tester.tap(find.byKey(const ValueKey('act-goal-ring')));
      expect(looked, [const Position(x: 29, y: 11), const Position(x: 29, y: 18)]);
      expect(tester.getSize(find.byType(ActPanel)).width, 300);
    });

    testWidgets('the goal to beat the army shows its general', (tester) async {
      final looked = <Position>[];
      await alone(tester, alesiaRelief(alesiaStart()), looked.add);
      await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('act-goal-relief')));
      expect(looked, [const Position(x: 1, y: 14)]);
    });

    testWidgets('under fog of war no count and no number', (tester) async {
      await alone(tester, alesiaStart(fog: true));
      expect(line(tester), 'Act 1 · Close the inner ring');
      await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
      await tester.pumpAndSettle();
      expect(find.text('The enemy flees if its general falls'), findsOneWidget);
      expect(find.textContaining('Enemy army'), findsNothing);
      expect(find.textContaining('22'), findsNothing);
    });
  });

  group('a new act', () {
    testWidgets('is shown once, when the player is to move, and stays until Continue', (tester) async {
      final container = await open(tester);
      final start = container.read(gameStateProvider);
      final enemy = start.activePlayerIds.firstWhere((id) => id != start.currentPlayerId);
      play(container, alesiaRelief(start).copyWith(currentPlayerId: enemy));
      await settle(tester);
      expect(find.byKey(const ValueKey('actStamp')), findsNothing, reason: 'not in the middle of the enemy turn');
      play(container, alesiaRelief(start).copyWith(turn: start.turn + 1));
      await settle(tester);
      expect(find.text('Act 2 · Battle'), findsOneWidget);
      expect(find.text('The ring is closed. The relief army attacks.'), findsOneWidget);
      expect(find.text('New goal: Beat the relief army'), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
      expect(find.byKey(const ValueKey('actStamp')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('actContinue')));
      await settle(tester);
      expect(find.byKey(const ValueKey('actStamp')), findsNothing);
      play(container, alesiaRelief(start).copyWith(turn: start.turn + 2));
      await settle(tester);
      expect(find.byKey(const ValueKey('actStamp')), findsNothing);
      await close(tester);
    });

    testWidgets('is not shown for a loaded game', (tester) async {
      final container = await open(tester);
      final relief = alesiaRelief(alesiaStart());
      container.read(gameStateProvider.notifier).loadGameState(relief);
      await settle(tester);
      play(container, relief.copyWith(turn: relief.turn + 1));
      await settle(tester);
      expect(find.byKey(const ValueKey('actStamp')), findsNothing);
      expect(find.byKey(const ValueKey('fleeMessage')), findsNothing);
      await close(tester);
    });
  });

  group('the flight of the enemy army', () {
    for (final (general, cause) in [
      (true, 'The enemy general has fallen. The rest flees.'),
      (false, 'Too few are left. The rest flees.'),
    ]) {
      for (final size in sizes) {
        testWidgets('says why on ${size.width.toInt()}x${size.height.toInt()}: $cause', (tester) async {
          allowOverflows();
          final container = await open(tester, size: size, scale: 2);
          final start = alesiaRelief(alesiaStart());
          play(container, start);
          await settle(tester);
          await tester.tap(find.byKey(const ValueKey('actContinue')));
          await settle(tester);
          play(container, alesiaFled(start, general: general));
          await settle(tester);
          expect(find.text('Act 3 · Decision'), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('actContinue')));
          await settle(tester);
          expect(find.text('The enemy army flees!'), findsOneWidget);
          expect(find.text(cause), findsOneWidget);
          final card = tester.getRect(find.byKey(const ValueKey('fleeMessage')));
          expect(card.top, greaterThanOrEqualTo(64));
          expect(card.bottom, lessThanOrEqualTo(tester.getRect(find.byType(HudBar)).top));
          await tester.pump(const Duration(minutes: 1));
          await tester.tap(find.byKey(const ValueKey('fleeMessage')));
          await settle(tester);
          expect(find.byKey(const ValueKey('fleeMessage')), findsNothing);
          await close(tester);
        });
      }
    }
  });

  group('the save of a rebuilt mission', () {
    testWidgets('is told apart before the map is read', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final key = (await tester.runAsync(() => saveOfARemovedMission(alesiaStart())))!;
      expect(await tester.runAsync(() => SaveGameService.loadGame(key)), isNull);
      expect(SaveGameService.lastLoadProblem, LoadProblem.removedMission);
    });

    testWidgets('leads from the start screen back to the list of missions', (tester) async {
      await open(tester, home: const SizedBox());
      await tester.runAsync(() => saveOfARemovedMission(alesiaStart()));
      await tester.pumpWidget(UncontrolledProviderScope(
          container: ProviderContainer(),
          child: MaterialApp(
              localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: const StartScreen())));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('continue')));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(find.text('This mission was rebuilt, so this save no longer loads. Start it again.'), findsOneWidget);
      await tester.tap(find.text('Back to the list'));
      await settle(tester);
      expect(find.byType(CampaignScreen), findsOneWidget);
      await close(tester);
    });

    testWidgets('leads there from the load window of a running game, which is saved first', (tester) async {
      final container = await open(tester);
      await tester.runAsync(() => saveOfARemovedMission(alesiaStart()));
      final context = tester.element(find.byType(HudBar));
      SaveLoad3D.show(context, saving: false);
      Future<void> wait() async {
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump(const Duration(milliseconds: 250));
        }
      }

      await wait();
      await tester.tap(find.text('Quick Save').first);
      await wait();
      await tester.tap(find.text('Back to the list'));
      await wait();
      expect(find.byType(CampaignScreen), findsOneWidget);
      expect(container.read(gameStateProvider).scenario!.id, 'caesar_05');
      await close(tester);
    });
  });
}
