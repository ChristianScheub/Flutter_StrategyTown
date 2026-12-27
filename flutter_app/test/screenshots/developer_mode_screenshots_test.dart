// The developer mode: the start screen and More with and without it, and the hint of the legal notice, held upright,
// sideways and small with the largest text. The sheet is kept in docs/pr-screenshots/dev-mode/.
//
//   flutter test test/screenshots/developer_mode_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/about/about_window.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/developer_mode.dart';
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
    // The text of the hint names no font, which the test engine draws as blocks: give its fallback the real one.
    final roboto = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    for (final family in const ['FlutterTest', 'Ahem']) {
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(roboto.readAsBytesSync())))).load();
    }
  });

  for (final (size, textScale) in const [(Size(390, 844), 1.0), (Size(844, 390), 1.0), (Size(360, 640), 2.0)]) {
    final at = '${size.width.toInt()}x${size.height.toInt()}';
    for (final developer in const [false, true]) {
      for (final screen in const ['start', 'map', 'more', 'saveload', 'imprint']) {
        testWidgets('$screen $at $developer', skip: !enabled, (tester) async {
          SharedPreferences.setMockInitialValues({});
          await SettingsService.saveEraCoachSeen(true);
          await SettingsService.saveCoachSeen('victory');
          DeveloperMode.instance = DeveloperMode(developer);
          addTearDown(() => DeveloperMode.instance = DeveloperMode());
          useSize(tester, size);
          tester.platformDispatcher.textScaleFactorTestValue = textScale;
          tester.platformDispatcher.localesTestValue = [const Locale('de')];
          tester.platformDispatcher.localeTestValue = const Locale('de');
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          final report = FlutterError.onError!;
          FlutterError.onError = (d) {
            if (!d.exceptionAsString().contains('overflowed')) report(d);
          };
          final container = ProviderContainer();
          addTearDown(container.dispose);
          final inGame = screen == 'map' || screen == 'more' || screen == 'saveload';
          if (inGame) {
            container.read(gameStateProvider.notifier).loadGameState(
                ScenarioStart.build(Campaign.byId('napoleon_03')!.resolve(const GameSetup()), worldSeed: 1).state);
          }
          await tester.pumpWidget(shootable(UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.lightTheme,
                  localizationsDelegates: AppTexts.delegates,
                  supportedLocales: AppTexts.locales,
                  home: inGame ? const GameScreen() : const StartScreen()))));
          await settle(tester, frames: 14, realMs: 5);
          Future<void> tap(String key) async {
            final f = find.byKey(ValueKey(key));
            for (var i = 0; i < 20 && f.evaluate().isEmpty; i++) {
              await tester.drag(find.byType(Scrollable).last, const Offset(0, -80), warnIfMissed: false);
              await settle(tester, frames: 3, realMs: 5);
            }
            await Scrollable.ensureVisible(tester.element(f), alignment: .5);
            await settle(tester, frames: 8, realMs: 5);
            await tester.tap(f);
            await settle(tester, frames: 8, realMs: 5);
          }

          if (screen == 'more' || screen == 'saveload') await tap('barMore');
          if (screen == 'saveload') await tap('more-saveload');
          if (screen == 'imprint') {
            AboutWindow.open(tester.element(find.byType(StartScreen)));
            await settle(tester, frames: 8, realMs: 5);
            await tap('about-imprint');
            for (var i = 0; i < 10; i++) {
              await tap('about-language-en');
            }
          }
          await shoot(tester, '${screen}_${developer ? 'on' : 'off'}_$at');
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 5));
          FlutterError.onError = report;
        });
      }
    }
  }
}
