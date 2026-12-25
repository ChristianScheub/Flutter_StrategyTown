// Pictures of the screens of the campaign: the list of chapters, a chapter card, the road of missions and the briefing,
// each at its top and scrolled to its end. Sizes, text scales and languages are those of the concept
// (docs/concept/campaign_lives 6.4). The pictures are single files; docs/pr-screenshots/campaign-screens/ keeps one
// sheet per state, made from them.
//
//   flutter test test/screenshots/campaign_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/start/campaign_screen.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');
const sizes = [Size(390, 844), Size(844, 390), Size(800, 330), Size(360, 640)];
const states = ['list', 'card', 'road', 'briefing', 'briefing-end', 'briefing-fog'];

void main() {
  setUpAll(() async {
    if (!enabled) return;
    Campaign.install();
    await loadFonts();
  });

  for (final state in states) {
    for (final size in sizes) {
      for (final scale in [1.3, 2.0]) {
        for (final lang in ['en', 'de']) {
          final name = '${state}_${size.width.toInt()}x${size.height.toInt()}_${lang}_${(scale * 10).toInt()}';
          testWidgets(name, skip: !enabled, (tester) async {
            SharedPreferences.setMockInitialValues({
              'setting_campaign_chapter': 'caesar',
              'setting_campaign_stars': '{"foundations_01":2,"foundations_02":3,"caesar_11":3,"caesar_12":2,"caesar_13":1}',
            });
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
                home: const CampaignScreen())));
            await settle(tester, frames: 6, realMs: 5);
            Future<void> tap(String key) async {
              final target = find.byKey(ValueKey(key));
              await tester.ensureVisible(target);
              await settle(tester, frames: 3, realMs: 5);
              await tester.tap(target);
              await settle(tester, frames: 8, realMs: 5);
            }

            if (state == 'list') await tap('chapter-counter');
            if (state == 'road' || state.startsWith('briefing')) await tap('open-caesar');
            if (state.startsWith('briefing')) {
              await tap(state == 'briefing-fog' ? 'mission-caesar_12' : 'mission-caesar_05');
              await tap('briefing');
              if (state != 'briefing') {
                // The end of the page (under fog: as far as the map).
                await tester.ensureVisible(find.byKey(const ValueKey('mission-map')));
                if (state == 'briefing-end') {
                  await tester.drag(find.byKey(const ValueKey('mission-map')), const Offset(0, -2000));
                }
                // Sideways how to win scrolls on its own.
                final goals = find.byKey(const ValueKey('briefing-goals'));
                if (state == 'briefing-end' && goals.evaluate().isNotEmpty) await tester.drag(goals, const Offset(0, -2000));
                await settle(tester, frames: 8, realMs: 5);
              }
            }
            await shoot(tester, name);
          });
        }
      }
    }
  }
}
