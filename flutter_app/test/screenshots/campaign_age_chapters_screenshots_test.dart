// Pictures of one mission of each chapter after the middle ages of antiquity, in its own era: the HUD, research and
// what the town can train, after a research is finished. The sheet is kept in docs/pr-screenshots/campaign-age/.
//
//   flutter test test/screenshots/campaign_age_chapters_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/src/campaign/frederick/f02.dart';
import 'package:game_scenarios/src/campaign/genghis/g06.dart';
import 'package:game_scenarios/src/campaign/napoleon/n09.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

/// The start of [m] with one more technology of its own era finished.
GameState after(Scenario m) {
  ObjectiveLibrary.register(m.id, m.objectives!);
  final start = m.start as PlacedStart;
  Maps.register(start.mapId, SketchWorld(start.rows));
  final state = ScenarioStart.build(m.resolve(const GameSetup()), worldSeed: 1).state;
  final me = ScenarioStart.humanId;
  final next = ResearchRules.available(state, me).first;
  final research = state.researchOf(me);
  return state.copyWith(research: {
    ...state.research,
    me: research.copyWith(completed: {...research.completed, next.id}),
  });
}

void main() {
  setUpAll(() async {
    if (!enabled) return;
    await loadFonts();
  });

  for (final m in [genghisXia, frederickChotusitz, napoleonLeipzig]) {
    for (final size in const [Size(390, 844), Size(844, 390)]) {
      for (final view in ['hud', 'research', 'town']) {
        final name = '${m.id}_${view}_${size.width.toInt()}x${size.height.toInt()}';
        testWidgets(name, skip: !enabled, (tester) async {
          SharedPreferences.setMockInitialValues({});
          await SettingsService.saveEraCoachSeen(true);
          await SettingsService.saveCoachSeen('victory');
          useSize(tester, size);
          tester.platformDispatcher.textScaleFactorTestValue = 1.3;
          tester.platformDispatcher.localesTestValue = [const Locale('de')];
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          addTearDown(tester.platformDispatcher.clearLocalesTestValue);
          final report = FlutterError.onError!;
          FlutterError.onError = (d) {
            if (!d.exceptionAsString().contains('overflowed')) report(d);
          };
          final container = ProviderContainer();
          addTearDown(container.dispose);
          final state = after(m);
          container.read(gameStateProvider.notifier).loadGameState(state);
          await tester.pumpWidget(shootable(UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.lightTheme,
                  localizationsDelegates: AppTexts.delegates,
                  supportedLocales: AppTexts.locales,
                  home: const GameScreen()))));
          await settle(tester, frames: 12, realMs: 5);
          if (view == 'research') {
            await tester.tap(find.text('Forschung'));
            await settle(tester, frames: 14, realMs: 5);
          }
          if (view == 'town') {
            final city = state.buildings.firstWhere((b) => b.ownerID == ScenarioStart.humanId && b is CityCenter);
            container.read(gameControllerProvider).selectBuilding(city.id);
            await settle(tester, frames: 14, realMs: 5);
          }
          await shoot(tester, name);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 5));
        });
      }
    }
  }
}
