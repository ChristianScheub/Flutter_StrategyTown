// The briefing with the longest background text of Frederick's and of Napoleon's chapter. The sheet is kept in
// docs/pr-screenshots/napoleon/background.png.
//
//   flutter test test/screenshots/background_texts_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/start/mission_briefing_screen.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_scenarios/game_scenarios.dart';

import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  setUpAll(() async {
    if (!enabled) return;
    Campaign.install();
    await loadFonts();
  });

  for (final (id, begins) in const [('frederick_07', 'Vor Prag'), ('napoleon_09', 'Die Katastrophe')]) {
    for (final (size, scale) in const [
      (Size(390, 844), 1.3), (Size(844, 390), 1.3), (Size(800, 330), 1.3),
      (Size(390, 844), 2.0), (Size(844, 390), 2.0), (Size(800, 330), 2.0),
    ]) {
      final name = '${id}_${size.width.toInt()}x${size.height.toInt()}_${(scale * 10).toInt()}';
      testWidgets(name, skip: !enabled, (tester) async {
        useSize(tester, size);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        tester.platformDispatcher.localesTestValue = [const Locale('de')];
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        await tester.pumpWidget(shootable(ProviderScope(
            child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.lightTheme,
                localizationsDelegates: AppTexts.delegates,
                supportedLocales: AppTexts.locales,
                home: MissionBriefingScreen(mission: Campaign.byId(id)!)))));
        await settle(tester, frames: 12, realMs: 5);
        final story = find.textContaining(begins);
        expect(story, findsOneWidget);
        await Scrollable.ensureVisible(tester.element(story), alignment: 0);
        await settle(tester, frames: 6, realMs: 5);
        await shoot(tester, name);
      });
    }
  }
}
