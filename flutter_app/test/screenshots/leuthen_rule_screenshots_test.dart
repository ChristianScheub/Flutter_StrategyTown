// Leuthen's flight rule: the act panel in the first and the last act, and the briefing. The sheet is kept in
// docs/pr-screenshots/frederick/leuthen-rule.png.
//
//   flutter test test/screenshots/leuthen_rule_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/mission_briefing_screen.dart';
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

  for (final state in ['act1', 'act3', 'briefing']) {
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
        final game = state != 'briefing';
        final report = FlutterError.onError!;
        // The HUD around has things that do not fit larger text (not part of these screens).
        if (game) {
          FlutterError.onError = (d) {
            if (!d.exceptionAsString().contains('overflowed')) report(d);
          };
        }
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final mission = Campaign.byId('frederick_10')!;
        if (game) {
          final start = ScenarioStart.build(mission.resolve(const GameSetup()), worldSeed: 1).state;
          final progress = start.scenario!.objectives!;
          container.read(gameStateProvider.notifier).loadGameState(state == 'act1'
              ? start
              : start.copyWith(scenario: start.scenario!.withObjectives(progress.copyWith(stage: 'village'))));
        }
        await tester.pumpWidget(shootable(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.lightTheme,
                localizationsDelegates: AppTexts.delegates,
                supportedLocales: AppTexts.locales,
                home: game ? const GameScreen() : MissionBriefingScreen(mission: mission)))));
        await settle(tester, frames: 12, realMs: 5);
        if (game) {
          await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
          await settle(tester, frames: 14, realMs: 5);
        }
        final rule = find.textContaining(game ? 'wenn sein Feldherr' : 'Ohne Feldherrn');
        final other = find.textContaining('ohne Feldherrn');
        final shown = rule.evaluate().isNotEmpty ? rule : other;
        expect(shown, findsOneWidget);
        await Scrollable.ensureVisible(tester.element(shown), alignment: 0.6);
        await settle(tester, frames: 6, realMs: 5);
        await shoot(tester, name);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
