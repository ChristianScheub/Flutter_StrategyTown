// Pictures of the end of a battle that cannot be won (mission Waterloo): the army is saved and nothing celebrates.
// Sizes, text scales and languages as agreed for that screen.
//
//   flutter test test/screenshots/waterloo_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_end_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui3d/waterloo_world.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  setUpAll(() async {
    if (!enabled) return;
    registerWaterloo();
    await loadFonts();
  });

  for (final size in const [Size(390, 844), Size(360, 640), Size(844, 390)]) {
    for (final scale in [1.3, 2.0]) {
      for (final (lang, instant) in [('en', true), ('de', true), ('en', false), ('de', false)]) {
        final name = '${instant ? 'saved' : 'word'}_${size.width.toInt()}x${size.height.toInt()}_${lang}_${(scale * 10).toInt()}';
        testWidgets(name, skip: !enabled, (tester) async {
          useSize(tester, size);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          tester.platformDispatcher.localesTestValue = [Locale(lang)];
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          addTearDown(tester.platformDispatcher.clearLocalesTestValue);
          await tester.pumpWidget(shootable(MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              localizationsDelegates: AppTexts.delegates,
              supportedLocales: AppTexts.locales,
              home: Builder(
                  builder: (context) => Scaffold(
                      backgroundColor: const Color(0xFF2F4A2A),
                      body: GameEndScreen(
                          data: GameEndData.of(waterlooSaved()),
                          instant: instant,
                          primaryLabel: 'OK',
                          onFlight: (_) {},
                          onPrimary: (_) {},
                          onStats: (_) {},
                          onMenu: (_) {})))))) ;
          await settle(tester, frames: instant ? 12 : 3);
          await shoot(tester, name);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 5));
        });
      }
    }
  }
}
