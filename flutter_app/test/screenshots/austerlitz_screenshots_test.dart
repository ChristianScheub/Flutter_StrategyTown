// The act panel of Austerlitz, opened, in its second and third act. The sheet is kept in
// docs/pr-screenshots/napoleon/austerlitz.png.
//
//   flutter test test/screenshots/austerlitz_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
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

  for (final act in ['heights', 'army']) {
    for (final (size, scale) in const [(Size(390, 844), 1.3), (Size(844, 390), 1.3), (Size(390, 844), 2.0), (Size(844, 390), 2.0)]) {
      final name = '${act}_${size.width.toInt()}x${size.height.toInt()}_${(scale * 10).toInt()}';
      testWidgets(name, skip: !enabled, (tester) async {
        SharedPreferences.setMockInitialValues({});
        await SettingsService.saveEraCoachSeen(true);
        await SettingsService.saveCoachSeen('victory');
        useSize(tester, size);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        tester.platformDispatcher.localesTestValue = [const Locale('de')];
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        // The HUD around has things that do not fit larger text (not part of these screens).
        final report = FlutterError.onError!;
        FlutterError.onError = (d) {
          if (!d.exceptionAsString().contains('overflowed')) report(d);
        };
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final start = ScenarioStart.build(Campaign.byId('napoleon_05')!.resolve(const GameSetup()), worldSeed: 1).state;
        final progress = start.scenario!.objectives!;
        container.read(gameStateProvider.notifier).loadGameState(start.copyWith(
            scenario: start.scenario!.withObjectives(progress.copyWith(stage: act, fired: {'down'}))));
        await tester.pumpWidget(shootable(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.lightTheme,
                localizationsDelegates: AppTexts.delegates,
                supportedLocales: AppTexts.locales,
                home: const GameScreen()))));
        await settle(tester, frames: 12, realMs: 5);
        await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
        await settle(tester, frames: 14, realMs: 5);
        await shoot(tester, name);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
