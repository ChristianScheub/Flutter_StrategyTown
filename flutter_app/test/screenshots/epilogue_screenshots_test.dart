// Pictures of the end of a campaign chapter (the closing words): sizes and text scales of the concept, en and de.
//   flutter test test/screenshots/epilogue_screenshots_test.dart --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_end_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  setUpAll(() async {
    if (enabled) await loadFonts();
  });

  const texts = {
    'en': ('VICTORY!', 'Mission accomplished', 'The enemy army fled in round 31.',
        'Rome is his. A year later, on the Ides of March, men he had pardoned stand around him with daggers.'),
    'de': ('SIEG!', 'Mission erfüllt', 'Das feindliche Heer floh in Runde 31.',
        'Rom gehört ihm. Ein Jahr später, an den Iden des März, stehen Begnadigte mit Dolchen um ihn.'),
  };

  for (final size in const [Size(390, 844), Size(360, 640), Size(844, 390), Size(800, 330)]) {
    for (final scale in [1.3, 2.0]) {
      for (final lang in ['en', 'de']) {
        final name = 'epilogue_${size.width.toInt()}x${size.height.toInt()}_${lang}_${(scale * 10).toInt()}';
        testWidgets(name, skip: !enabled, (tester) async {
          final (word, sub, why, words) = texts[lang]!;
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
                  builder: (context) => Theme(
                  data: HudStyle.theme(Theme.of(context)),
                  child: ColoredBox(
                  color: const Color(0xFF101826),
                  child: GameEndScreen(
                      data: GameEndData(
                          victory: true, word: word, wordSub: sub, why: why, numbers: [(lang == 'en' ? 'Rounds' : 'Runden', 31), (lang == 'en' ? 'Lost' : 'Verloren', 7)], history: const [],
                          ids: const [], colors: const {}, names: const {}, me: 'player', stars: 2, epilogue: words),
                      primaryLabel: lang == 'en' ? 'Next chapter' : 'Nächstes Kapitel',
                      instant: true,
                      onFlight: (_) {},
                      onPrimary: (_) {},
                      onStats: (_) {},
                      onMenu: (_) {})))))));
          await settle(tester, frames: 12, realMs: 5);
          await shoot(tester, name);
        });
      }
    }
  }
}
