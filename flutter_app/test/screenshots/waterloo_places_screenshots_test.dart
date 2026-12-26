// The name signs and goal outlines of Waterloo, in its three parts. The sheet is kept in
// docs/pr-screenshots/napoleon/waterloo_places.png.
//
//   flutter test test/screenshots/waterloo_places_screenshots_test.dart \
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

  for (final (stage, view) in const [
    ('farms', Position(x: 28, y: 7)),
    ('centre', Position(x: 33, y: 17)),
    ('home', Position(x: 4, y: 16)),
    ('centre_town', Position(x: 14, y: 25)),
  ]) {
    for (final (size, scale) in [
      (const Size(390, 844), 1.0),
      (const Size(844, 390), 1.0),
      if (stage == 'farms') (const Size(360, 640), 1.3),
    ]) {
      final name = '${stage}_${size.width.toInt()}x${size.height.toInt()}';
      testWidgets(name, skip: !enabled, (tester) async {
        SharedPreferences.setMockInitialValues({});
        await SettingsService.saveEraCoachSeen(true);
        await SettingsService.saveCoachSeen('victory');
        useSize(tester, size);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        tester.platformDispatcher.localesTestValue = [const Locale('de')];
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final report = FlutterError.onError!;
        FlutterError.onError = (d) {
          if (!d.exceptionAsString().contains('overflowed')) report(d);
        };
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final start = ScenarioStart.build(Campaign.byId('napoleon_10')!.resolve(const GameSetup()), worldSeed: 1).state;
        final progress = start.scenario!.objectives!;
        container.read(gameStateProvider.notifier).loadGameState(start.copyWith(
            cameraPosition: view,
            scenario: start.scenario!.withObjectives(progress.copyWith(stage: stage.split('_').first))));
        await tester.pumpWidget(shootable(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.lightTheme,
                localizationsDelegates: AppTexts.delegates,
                supportedLocales: AppTexts.locales,
                home: const GameScreen()))));
        await settle(tester, frames: 40, realMs: 40);
        await shoot(tester, name);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
