// The music button of the start screen, the music row of More and the music window, held upright, sideways and low.
// The sheet is kept in docs/pr-screenshots/music/music.png.
//
//   flutter test test/screenshots/music_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_nav.dart';
import 'package:flutter_city_frontend/widgets/music_window.dart';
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

  for (final size in const [Size(390, 844), Size(844, 390), Size(800, 330)]) {
    final at = '${size.width.toInt()}x${size.height.toInt()}';
    for (final screen in const ['start', 'more', 'window', 'window2']) {
      testWidgets('$screen $at', skip: !enabled, (tester) async {
        // The window once more with the largest text the phone offers.
        final window = screen.startsWith('window');
        if (screen == 'window2') {
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        }
        SharedPreferences.setMockInitialValues({});
        await SettingsService.saveEraCoachSeen(true);
        await SettingsService.saveCoachSeen('victory');
        useSize(tester, size);
        tester.platformDispatcher.localesTestValue = [const Locale('de')];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final report = FlutterError.onError!;
        FlutterError.onError = (d) {
          if (!d.exceptionAsString().contains('overflowed')) report(d);
        };
        final container = ProviderContainer();
        addTearDown(container.dispose);
        if (screen == 'more') {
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
                home: screen == 'more' ? const GameScreen() : const StartScreen()))));
        await settle(tester, frames: 14, realMs: 5);
        if (window) {
          MusicWindow.show(tester.element(find.byType(StartScreen)));
          await settle(tester, frames: 10, realMs: 5);
        }
        if (screen == 'more') {
          final context = tester.element(find.byType(GameScreen));
          MoreWindow.show(context,
              onEras: () {},
              data: MoreMenuData(
                  onAction: (_) {},
                  canLeaveToMenu: true,
                  defenseView: false,
                  onDefenseView: () {},
                  onWorldMap: () {},
                  onJumpToFirstCity: () {},
                  onJumpToSettler: () {},
                  onJumpToEnemyHQ: () {},
                  onReport: () {},
                  reportCount: 0,
                  onNeeds: () {},
                  needs: 0));
          await settle(tester, frames: 10, realMs: 5);
          final settings = find.byKey(const ValueKey('more-settings'));
          // A low window builds the tiles only as they are scrolled to.
          for (var i = 0; i < 20 && settings.evaluate().isEmpty; i++) {
            await tester.drag(find.byType(Scrollable).last, const Offset(0, -80), warnIfMissed: false);
            await settle(tester, frames: 3, realMs: 5);
          }
          await Scrollable.ensureVisible(tester.element(settings), alignment: .5);
          await settle(tester, frames: 20, realMs: 5);
          await tester.tap(settings);
          await settle(tester, frames: 10, realMs: 5);
          expect(find.byKey(const ValueKey('more-music')), findsOneWidget);
        }
        await shoot(tester, '${screen}_$at');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
