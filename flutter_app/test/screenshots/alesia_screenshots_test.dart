// Pictures of the screens of a great battle (mission Alesia): the act panel closed and open, a new act, the flight of
// the enemy army and the save of a rebuilt mission. Sizes, text scales and languages are those of the concept
// (docs/concept/campaign_lives 6.4). The pictures are single files; docs/pr-screenshots/alesia/ keeps one sheet per
// state, made from them. `mark` is the enemy general after a tap on the goal to beat him, `warn` the warning of the
// round limit. `goals` is the case the bar covered: the open goals of another mission, held sideways, with a
// unit selected.
//
//   flutter test test/screenshots/alesia_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_save.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui3d/alesia_world.dart';
import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');
const sizes = [Size(390, 844), Size(844, 390), Size(800, 330), Size(360, 640)];
const states = ['closed', 'open', 'act', 'fled', 'load', 'goals', 'mark', 'warn'];

void main() {
  setUpAll(() async {
    if (!enabled) return;
    Campaign.install();
    await loadFonts();
  });

  for (final state in states) {
    for (final size in state == 'goals' ? [sizes[1], sizes[2]] : sizes) {
      for (final scale in [1.3, 2.0]) {
        for (final lang in ['en', 'de']) {
          final name = '${state}_${size.width.toInt()}x${size.height.toInt()}_${lang}_${(scale * 10).toInt()}';
          testWidgets(name, skip: !enabled, (tester) async {
            SharedPreferences.setMockInitialValues({});
            await SettingsService.saveEraCoachSeen(true);
            // (the hint about winning is closed long before the last rounds)
            await SettingsService.saveCoachSeen('victory');
            AutoHarvestSave.areaToSave.clear();
            SaveGameService.exploredToSave = null;
            useSize(tester, size);
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            tester.platformDispatcher.localesTestValue = [Locale(lang)];
            addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
            addTearDown(tester.platformDispatcher.clearLocalesTestValue);
            // The HUD around has things that do not fit twice as large text (not part of these screens).
            final report = FlutterError.onError!;
            FlutterError.onError = (d) {
              if (!d.exceptionAsString().contains('overflowed')) report(d);
            };
            final container = ProviderContainer();
            addTearDown(container.dispose);
            final start = alesiaStart();
            final relief = alesiaRelief(start);
            container.read(gameStateProvider.notifier).loadGameState(switch (state) {
              'fled' => relief,
              'mark' => relief,
              'warn' => start.copyWith(turn: 88),
              'goals' => ScenarioStart.build(Campaign.byId('foundations_06')!.resolve(const GameSetup()), worldSeed: 1).state,
              _ => start,
            });
            if (state == 'load') await tester.runAsync(() => saveOfARemovedMission(start));
            await tester.pumpWidget(shootable(UncontrolledProviderScope(
                container: container,
                child: MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: AppTheme.lightTheme,
                    localizationsDelegates: AppTexts.delegates,
                    supportedLocales: AppTexts.locales,
                    home: state == 'load' ? const StartScreen() : const GameScreen()))));
            await settle(tester, frames: 12);
            // (long enough for the moment after a move of the player)
            Future<void> wait() => settle(tester, frames: 14);
            switch (state) {
              case 'goals':
                container.read(gameControllerProvider).selectUnit(
                    container.read(gameStateProvider).units.firstWhere((u) => u.ownerID == ScenarioStart.humanId).id);
                await wait();
                await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
              case 'open':
                await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
              case 'mark':
                await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
                await wait();
                await tester.tap(find.byKey(const ValueKey('act-goal-relief')));
              case 'act':
                play(container, relief);
              case 'fled':
                play(container, alesiaFled(relief));
                await wait();
                await tester.tap(find.byKey(const ValueKey('actContinue')));
              case 'load':
                await tester.tap(find.byKey(const ValueKey('continue')));
            }
            await wait();
            // (the act screen: after its entrance)
            if (state == 'act') await wait();
            await shoot(tester, name);
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 5));
          });
        }
      }
    }
  }
}
