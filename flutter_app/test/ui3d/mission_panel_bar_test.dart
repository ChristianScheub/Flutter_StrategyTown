// Held sideways, the open goals of every mission end above the bar at the bottom and scroll (the bar covered them).
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_save.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/theme/app_theme.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_nav.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(Campaign.install);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  for (final size in const [Size(844, 390), Size(800, 330)]) {
    for (final scale in [1.0, 2.0]) {
      for (final mission in Campaign.missions) {
        testWidgets('${mission.id} on ${size.width.toInt()}x${size.height.toInt()} at $scale', (tester) async {
          SharedPreferences.setMockInitialValues({});
          await SettingsService.saveEraCoachSeen(true);
          await SettingsService.saveCoachSeen('air');
          AutoHarvestSave.areaToSave.clear();
          SaveGameService.exploredToSave = null;
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          // Other parts of the HUD do not all fit twice as large text; the goals are measured below.
          final report = FlutterError.onError!;
          if (scale > 1) {
            FlutterError.onError = (d) {
              if (!d.exceptionAsString().contains('overflowed')) report(d);
            };
          }
          final container = ProviderContainer();
          addTearDown(container.dispose);
          container
              .read(gameStateProvider.notifier)
              .loadGameState(ScenarioStart.build(mission.resolve(const GameSetup()), worldSeed: 1).state);
          await tester.pumpWidget(UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                  theme: AppTheme.lightTheme,
                  localizationsDelegates: AppTexts.delegates,
                  supportedLocales: AppTexts.locales,
                  home: const GameScreen())));
          await settle(tester);
          // With something selected the panel at the bottom is there too.
          final mine = container.read(gameStateProvider).units.where((u) => u.ownerID == ScenarioStart.humanId).firstOrNull;
          if (mine != null) container.read(gameControllerProvider).selectUnit(mine.id);
          await settle(tester);
          await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
          await settle(tester);
          final panel = tester.getRect(find.byKey(const ValueKey('mission-goals')));
          expect(panel.bottom, lessThanOrEqualTo(tester.getRect(find.byType(HudBar)).top));
          expect(panel.height, lessThanOrEqualTo(size.height * 0.45 + 0.5));
          // What does not fit can be scrolled to.
          final scroll = find.descendant(of: find.byKey(const ValueKey('mission-goals')), matching: find.byType(Scrollable));
          final position = tester.state<ScrollableState>(scroll).position;
          if (position.maxScrollExtent > 2) {
            expect(find.byKey(const ValueKey('scrollHint')), findsWidgets);
            await tester.drag(scroll, Offset(0, -position.maxScrollExtent - 100));
            await settle(tester);
            expect(position.extentAfter, lessThan(1));
          }
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 5));
        });
      }
    }
  }
}
