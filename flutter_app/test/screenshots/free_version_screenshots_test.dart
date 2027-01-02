@Tags(['screenshots'])
library;

// The set-up screen of the free version, from top to bottom, upright and on its side, also with large text.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../store/fake_shop.dart';
import 'shot_tools.dart';

void main() {
  setUpAll(loadFonts);

  /// Writes the screen as `name-1.png`, `name-2.png`, … : one picture for each window height scrolled.
  Future<void> show(WidgetTester tester, String name, Size size, double scale, String language, {GameSetup setup = const GameSetup(), bool hasLast = false}) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      useSize(tester, size);
      final insets = size.width > size.height ? const EdgeInsets.fromLTRB(30, 0, 30, 20) : const EdgeInsets.only(top: 30, bottom: 20);
      await tester.pumpWidget(shootable(ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme.copyWith(textTheme: AppTheme.lightTheme.textTheme.apply(fontFamily: 'Roboto', fontFamilyFallback: const ['DejaVuSans'])),
          localizationsDelegates: AppTexts.delegates,
          supportedLocales: AppTexts.locales,
          locale: Locale(language),
          debugShowCheckedModeBanner: false,
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(padding: insets, viewPadding: insets, textScaler: TextScaler.linear(scale)), child: child!),
          home: GameSetupScreen(initial: setup, hasLast: hasLast),
        ),
      )));
      await settle(tester, frames: 4, realMs: 20);
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      var part = 0;
      for (var offset = 0.0;; offset += scroll.viewportDimension - 24) {
        scroll.jumpTo(offset.clamp(0, scroll.maxScrollExtent));
        await settle(tester, frames: 2, realMs: 10);
        await shoot(tester, '$name-${++part}', ratio: 2);
        if (offset >= scroll.maxScrollExtent) break;
      }
      await tester.pumpWidget(const SizedBox());
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  testWidgets('free version', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await lockFullVersion();
    for (final language in ['de', 'en']) {
      for (final (size, scale) in const [
        (Size(390, 844), 1.0),
        (Size(844, 390), 1.0),
        (Size(844, 390), 2.0),
        (Size(800, 330), 1.0),
        (Size(800, 330), 2.0),
        (Size(360, 640), 2.0),
      ]) {
        await show(tester, 'free-$language-${size.width.toInt()}x${size.height.toInt()}-$scale', size, scale, language);
      }
    }
    await show(tester, 'adaptive-de', const Size(390, 844), 1, 'de', setup: const GameSetup(levels: ['hard']));
    for (final scale in [1.0, 1.15, 1.3]) {
      await show(tester, 'free-de-360x640-$scale', const Size(360, 640), scale, 'de');
    }
    await show(tester, 'free-adaptive-360x640-1.0', const Size(360, 640), 1, 'de', setup: const GameSetup(levels: ['hard']));
    for (final language in ['de', 'en']) {
      await show(tester, 'free-$language-1024x768-1.0', const Size(1024, 768), 1, language);
    }
    unlockFullVersion();
    // The rival rows of the full version, with the longest names of a playstyle.
    const rivals = GameSetup(levels: ['hard', 'medium', 'hardRules', 'mediumEnhanced'], styles: [null, 'rusher', 'turtle', 'skyAndSea']);
    for (final scale in [1.0, 1.15, 1.3, 2.0]) {
      await show(tester, 'full-de-360x640-$scale', const Size(360, 640), scale, 'de', setup: rivals, hasLast: true);
    }
  }, timeout: const Timeout(Duration(minutes: 8)));
}
