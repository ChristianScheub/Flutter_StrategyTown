// Pictures of mission Waterloo: the end of a battle that cannot be won (the army is saved and nothing celebrates) and
// the act panel with the rider to Grouchy, closed, open and ticked off.
// Sizes, text scales and languages as agreed for that screen.
//
//   flutter test test/screenshots/waterloo_screenshots_test.dart \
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
import 'package:game_scenarios/src/campaign/napoleon/n10.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui3d/waterloo_world.dart';
import 'shot_tools.dart';

/// The game in act 2, the rider still to send or [through].
GameState centre({bool through = false}) {
  final state = ScenarioStart.build(napoleonWaterloo.resolve(const GameSetup()), worldSeed: 1).state;
  final progress = state.scenario!.objectives!;
  return state.copyWith(
      scenario: state.scenario!.withObjectives(progress.copyWith(stage: 'centre', fired: {if (through) 'grouchy'})));
}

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

  // The game shows the act panel only for a mission of the campaign list: until Waterloo is in it, add it there for
  // the run.
  for (final state in ['closed', 'open', 'through']) {
    for (final size in const [Size(390, 844), Size(844, 390)]) {
      for (final scale in [1.3, 2.0]) {
        final name = 'panel-${state}_${size.width.toInt()}x${size.height.toInt()}_de_${(scale * 10).toInt()}';
        testWidgets(name, skip: !enabled || Campaign.byId(napoleonWaterloo.id) == null, (tester) async {
          SharedPreferences.setMockInitialValues({});
          await SettingsService.saveEraCoachSeen(true);
          await SettingsService.saveCoachSeen('victory');
          useSize(tester, size);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          tester.platformDispatcher.localesTestValue = [const Locale('de')];
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          addTearDown(tester.platformDispatcher.clearLocalesTestValue);
          // The HUD around has things that do not fit twice as large text (not part of these screens).
          final report = FlutterError.onError!;
          FlutterError.onError = (d) {
            if (!d.exceptionAsString().contains('overflowed')) report(d);
          };
          final container = ProviderContainer();
          addTearDown(container.dispose);
          container.read(gameStateProvider.notifier).loadGameState(centre(through: state == 'through'));
          await tester.pumpWidget(shootable(UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.lightTheme,
                  localizationsDelegates: AppTexts.delegates,
                  supportedLocales: AppTexts.locales,
                  home: const GameScreen()))));
          await settle(tester, frames: 12);
          if (state != 'closed') {
            await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
            await settle(tester, frames: 14);
            // (on a small screen the hint is further down in the panel)
            final row = find.byKey(const ValueKey('act-hint-grouchy'));
            await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
            await settle(tester, frames: 8);
          }
          await shoot(tester, name);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 5));
        });
      }
    }
  }
}
