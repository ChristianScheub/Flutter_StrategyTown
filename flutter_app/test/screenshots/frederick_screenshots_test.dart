// Pictures of Frederick's chapter: its road of missions, the briefing of Leuthen and its act panel. The sheet is
// kept in docs/pr-screenshots/frederick/.
//
//   flutter test test/screenshots/frederick_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/mission_briefing_screen.dart';
import 'package:flutter_city_frontend/screens/start/mission_road_screen.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  setUpAll(() async {
    if (!enabled) return;
    Campaign.install();
    await loadFonts();
  });

  for (final state in ['road', 'briefing8', 'briefing8-end', 'briefing3-end', 'briefing', 'panel', 'library']) {
    for (final (size, scale) in const [(Size(390, 844), 1.3), (Size(844, 390), 1.3), (Size(390, 844), 2.0), (Size(844, 390), 2.0)]) {
      final name = '${state}_${size.width.toInt()}x${size.height.toInt()}_${(scale * 10).toInt()}';
      testWidgets(name, skip: !enabled, (tester) async {
        SharedPreferences.setMockInitialValues({});
        await SettingsService.saveEraCoachSeen(true);
        await SettingsService.saveCoachSeen('victory');
        useSize(tester, size);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        tester.platformDispatcher.localesTestValue = [const Locale('de')];
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final game = state == 'panel' || state == 'library';
        final report = FlutterError.onError!;
        if (game) {
          // The HUD around has things that do not fit larger text (not part of these screens).
          FlutterError.onError = (d) {
            if (!d.exceptionAsString().contains('overflowed')) report(d);
          };
        }
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final start = ScenarioStart.build(Campaign.byId('frederick_10')!.resolve(const GameSetup()), worldSeed: 1).state;
        if (game) container.read(gameStateProvider.notifier).loadGameState(start);
        await tester.pumpWidget(shootable(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.lightTheme,
                localizationsDelegates: AppTexts.delegates,
                supportedLocales: AppTexts.locales,
                home: game
                    ? const GameScreen()
                    : state == 'road'
                        ? MissionRoadScreen(
                            chapter: Campaign.chapters.firstWhere((c) => c.id == 'frederick'),
                            stars: {for (var i = 1; i < 10; i++) 'frederick_0$i': 2})
                        : MissionBriefingScreen(mission: Campaign.byId(state.startsWith('briefing8') ? 'frederick_05' : state.startsWith('briefing3') ? 'frederick_03' : 'frederick_10')!)))));
        await settle(tester, frames: 12, realMs: 5);
        Future<void> tap(String key) async {
          final target = find.byKey(ValueKey(key));
          await tester.ensureVisible(target);
          await settle(tester, frames: 3, realMs: 5);
          await tester.tap(target);
          await settle(tester, frames: 14, realMs: 5);
        }

        switch (state) {
          case 'briefing':
            final rule = find.textContaining('flieht der Feind erst');
            if (rule.evaluate().isNotEmpty) await Scrollable.ensureVisible(tester.element(rule), alignment: 0.5);
            await settle(tester, frames: 6, realMs: 5);
          case 'briefing8-end' || 'briefing3-end':
            await tester.drag(find.byKey(const ValueKey('mission-map')), const Offset(0, -2000));
            await settle(tester, frames: 8, realMs: 5);
          case 'library':
            final city = ScenarioStart.build(Campaign.byId('frederick_02')!.resolve(const GameSetup()), worldSeed: 1).state;
            container.read(gameStateProvider.notifier).loadGameState(city);
            await settle(tester, frames: 8, realMs: 5);
            container.read(gameControllerProvider).selectBuilding(
                city.buildings.firstWhere((b) => b.type == BuildingType.library && b.ownerID == ScenarioStart.humanId).id);
            await settle(tester, frames: 14, realMs: 5);
            final details = find.text('Info');
            if (details.evaluate().isNotEmpty) {
              await tester.ensureVisible(details.first);
              await tester.tap(details.first);
              await settle(tester, frames: 14, realMs: 5);
            }
            final more = find.text('Details');
            if (more.evaluate().isNotEmpty) {
              await tester.ensureVisible(more.first);
              await settle(tester, frames: 3, realMs: 5);
              await tester.tap(more.first);
              await settle(tester, frames: 14, realMs: 5);
            }
            final text = find.textContaining('Fällt die letzte');
            if (text.evaluate().isNotEmpty) await Scrollable.ensureVisible(tester.element(text), alignment: 0.5);
            await settle(tester, frames: 6, realMs: 5);
          case 'panel':
            await tap('mission-goals-open');
            // The rule when the army flees stands below the goals.
            final rule = find.textContaining('flieht er erst');
            if (rule.evaluate().isNotEmpty) await Scrollable.ensureVisible(tester.element(rule), alignment: 0.5);
            await settle(tester, frames: 6, realMs: 5);
        }
        await shoot(tester, name);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
