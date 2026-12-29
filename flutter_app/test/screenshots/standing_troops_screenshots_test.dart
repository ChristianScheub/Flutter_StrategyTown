// The maps of round 1 of the missions whose late troops now stand there from the start, as the briefing shows them.
// The sheet is kept in docs/pr-screenshots/napoleon/standing.png.
//
//   flutter test test/screenshots/standing_troops_screenshots_test.dart \
//     --dart-define=SCREENSHOTS=true --dart-define=SCREENSHOT_DIR=/some/dir
@Tags(['screenshots'])
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/start/mission_map.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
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

  testWidgets('standing troops', skip: !enabled, (tester) async {
    useSize(tester, const Size(900, 1040));
    await tester.pumpWidget(shootable(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppTexts.delegates,
        supportedLocales: AppTexts.locales,
        home: Material(
            color: Colors.black,
            child: GridView.count(crossAxisCount: 2, childAspectRatio: 1.8, children: [
              for (final id in const ['frederick_06', 'frederick_10', 'napoleon_02', 'napoleon_03', 'napoleon_05', 'napoleon_07', 'napoleon_08'])
                Column(children: [
                  Text(id, style: const TextStyle(color: Colors.white, fontSize: 16)),
                  Expanded(child: MissionMap(mission: Campaign.byId(id)!)),
                ]),
            ])))));
    await settle(tester, frames: 8, realMs: 5);
    await shoot(tester, 'standing');
  });
}
