// The city names on a big map, close, halfway and far out. The sheet is kept in docs/pr-screenshots/map/city_names.png.
//
//   flutter test test/screenshots/city_names_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart' show gameMapControllerProvider;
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
    if (enabled) await loadFonts();
  });

  for (final (size, scale) in const [(Size(390, 844), 1.0), (Size(844, 390), 1.0), (Size(360, 640), 1.3)]) {
    for (final (name, zoom) in const [('near', 1.0), ('middle', 0.45), ('far', 0.15)]) {
      final shot = 'europe_${name}_${size.width.toInt()}x${size.height.toInt()}';
      testWidgets(shot, skip: !enabled, (tester) async {
        SharedPreferences.setMockInitialValues({});
        await SettingsService.saveEraCoachSeen(true);
        await SettingsService.saveCoachSeen('victory');
        useSize(tester, size);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        tester.platformDispatcher.localesTestValue = [const Locale('de')];
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final report = FlutterError.onError!;
        FlutterError.onError = (d) {
          if (!d.exceptionAsString().contains('overflowed')) report(d);
        };
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final start = ScenarioStart.build(europeMedieval.resolve(const GameSetup()), worldSeed: 1).state;
        final home = CityArea.capitalOf(start, start.currentPlayerId)?.position ??
            start.buildings.whereType<CityCenter>().firstWhere((c) => c.ownerID == start.currentPlayerId).position;
        container.read(gameStateProvider.notifier).loadGameState(start.copyWith(cameraPosition: home, fogOfWar: false));
        await tester.pumpWidget(shootable(UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.lightTheme,
                localizationsDelegates: AppTexts.delegates,
                supportedLocales: AppTexts.locales,
                home: const GameScreen()))));
        await settle(tester, frames: 30, realMs: 40);
        final controller = container.read(gameMapControllerProvider)!;
        controller.setZoom?.call(zoom);
        controller.jumpToPosition?.call(home);
        await settle(tester, frames: 30, realMs: 40);
        await shoot(tester, shot);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
