// The end of Napoleon's chapter as the game shows it: Waterloo is played to its end on the game screen. The sheet is
// kept in docs/pr-screenshots/napoleon/chapter-end.png.
//
//   flutter test test/screenshots/chapter_end_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_end_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui3d/alesia_world.dart' show play;
import '../ui3d/waterloo_world.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  setUpAll(() async {
    if (!enabled) return;
    Campaign.install();
    await loadFonts();
  });

  for (final (size, scale) in const [(Size(390, 844), 1.3), (Size(844, 390), 1.3), (Size(390, 844), 2.0), (Size(844, 390), 2.0)]) {
    final name = 'end_${size.width.toInt()}x${size.height.toInt()}_${(scale * 10).toInt()}';
    testWidgets(name, skip: !enabled, (tester) async {
      SharedPreferences.setMockInitialValues({});
      await SettingsService.saveEraCoachSeen(true);
      await SettingsService.saveCoachSeen('victory');
      useSize(tester, size);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      tester.platformDispatcher.localesTestValue = [const Locale('de')];
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      // The HUD around has things that do not fit larger text (not part of this screen).
      final report = FlutterError.onError!;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('overflowed')) report(d);
      };
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final start = ScenarioStart.build(Campaign.byId('napoleon_10')!.resolve(const GameSetup()), worldSeed: 1).state;
      container.read(gameStateProvider.notifier).loadGameState(start);
      await tester.pumpWidget(shootable(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              localizationsDelegates: AppTexts.delegates,
              supportedLocales: AppTexts.locales,
              home: const GameScreen()))));
      await settle(tester, frames: 12, realMs: 5);
      play(container, waterlooSaved());
      await settle(tester, frames: 20, realMs: 5);
      // A tap skips the word that flies in.
      await tester.tapAt(Offset(size.width / 2, size.height / 2));
      await settle(tester, frames: 40, realMs: 5);
      expect(find.byType(GameEndScreen), findsOneWidget);
      await shoot(tester, name);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
