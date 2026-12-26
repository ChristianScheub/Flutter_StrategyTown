// Name signs across the chapters: one mission each, the fullest map, one with fog. The sheet is kept in
// docs/pr-screenshots/map/place_signs.png.
//
//   flutter test test/screenshots/place_signs_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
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

  for (final (mission, view, zoom) in const [
    ('foundations_04', Position(x: 12, y: 7), 0.45),
    ('alexander_05', Position(x: 19, y: 8), 0.45), // fog
    ('hannibal_10', Position(x: 26, y: 13), 0.3),
    ('caesar_06', Position(x: 26, y: 12), 0.45), // a city with the place's name
    ('genghis_10', Position(x: 20, y: 17), 0.3),
    ('frederick_10', Position(x: 30, y: 20), 0.3),
    ('napoleon_09', Position(x: 19, y: 13), 0.45),
    ('foch_10', Position(x: 16, y: 15), 0.3), // the most signs
    ('ike_10', Position(x: 16, y: 15), 0.3),
    ('varga_10', Position(x: 14, y: 14), 0.3),
  ]) {
    for (final (size, scale) in [
      (const Size(390, 844), 1.0),
      (const Size(844, 390), 1.0),
      if (mission == 'foch_10' || mission == 'caesar_06') (const Size(360, 640), 1.3),
    ]) {
      final name = '${mission}_${size.width.toInt()}x${size.height.toInt()}';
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
        final start = ScenarioStart.build(Campaign.byId(mission)!.resolve(const GameSetup()), worldSeed: 1).state;
        container.read(gameStateProvider.notifier).loadGameState(start.copyWith(cameraPosition: view));
        await tester.pumpWidget(shootable(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.lightTheme,
                localizationsDelegates: AppTexts.delegates,
                supportedLocales: AppTexts.locales,
                home: const GameScreen()))));
        await settle(tester, frames: 30, realMs: 40);
        final controller = container.read(gameMapControllerProvider)!;
        controller.setZoom?.call(zoom);
        controller.jumpToPosition?.call(view);
        await settle(tester, frames: 30, realMs: 40);
        await shoot(tester, name);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
