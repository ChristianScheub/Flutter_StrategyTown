// "Report a problem" and the recording page, with the sizes of the phones and with large text.
//
//   flutter test test/screenshots/report_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/services/app_info.dart';
import 'package:flutter_city_frontend/services/recording/recording_session.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/more_pages.dart';
import 'package:flutter_city_frontend/ui3d/hud/report_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_tools.dart';

const enabled = bool.fromEnvironment('SCREENSHOTS');

void main() {
  setUpAll(() async {
    if (enabled) await loadFonts();
  });

  for (final language in ['de', 'en']) {
    for (final (size, scale) in const [
      (Size(390, 844), 1.0),
      (Size(844, 390), 1.0),
      (Size(800, 330), 1.0),
      (Size(390, 844), 2.0),
      (Size(800, 330), 2.0),
    ]) {
      for (final page in ['report', 'recording']) {
        final name = '$page-$language-${size.width.toInt()}x${size.height.toInt()}-${scale.toInt()}';
        testWidgets(name, skip: !enabled, (tester) async {
          SharedPreferences.setMockInitialValues({});
          debugBuildNumber = '512';
          useSize(tester, size);
          tester.platformDispatcher.localesTestValue = [Locale(language)];
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearLocalesTestValue);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          RecordingSession.start(GameState(
              map: TileMap(seed: 1),
              units: const [],
              buildings: const [],
              resources: ResourcesCollection.initial(),
              cameraPosition: const Position(x: 0, y: 0),
              turn: 12,
              playerManager: PlayerManager.withDefaultPlayersAndAI(),
              currentPlayerId: 'player'));
          addTearDown(RecordingSession.stop);
          await tester.pumpWidget(shootable(ProviderScope(
              child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: AppTheme.lightTheme,
                  localizationsDelegates: AppTexts.delegates,
                  supportedLocales: AppTexts.locales,
                  home: const Scaffold(backgroundColor: Color(0xFF2E4A34))))));
          await settle(tester, frames: 4, realMs: 5);
          final context = tester.element(find.byType(Scaffold));
          HudWindow.show(
              context,
              HudWindow(
                  title: context.t(page == 'report' ? 'report:title' : 'hudNav:recording'),
                  icon: page == 'report' ? Icons.bug_report_outlined : Icons.fiber_manual_record,
                  maxWidth: 520,
                  onBack: () {},
                  child: page == 'report' ? const ReportProblemPage(round: 12) : RecordingPage(onDone: () {})));
          await settle(tester, frames: 8, realMs: 5);
          await shoot(tester, name, ratio: 2);
        });
      }
    }
  }
}
