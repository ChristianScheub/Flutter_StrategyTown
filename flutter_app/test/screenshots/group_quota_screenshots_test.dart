// The count of the boats in the goals, folded and open, and the card once no further supply ship may be lost.
//
//   flutter test test/screenshots/group_quota_screenshots_test.dart --dart-define=SCREENSHOTS=true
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

  GameState start(String id) => ScenarioStart.build(Campaign.byId(id)!.resolve(const GameSetup()), worldSeed: 1).state;

  // Without [n] units of the group [tag].
  GameState sunk(GameState s, String tag, int n) {
    final ids = s.scenario!.objectives!.tags[tag]!.take(n).toSet();
    return s.copyWith(units: [for (final u in s.units) if (!ids.contains(u.id)) u]);
  }

  for (final (size, scale) in const [(Size(390, 844), 1.0), (Size(360, 640), 1.3), (Size(844, 390), 1.0), (Size(800, 330), 1.0)]) {
    final name = '${size.width.toInt()}x${size.height.toInt()}_${(scale * 10).toInt()}';
    Future<ProviderContainer> game(WidgetTester tester, GameState state) async {
      SharedPreferences.setMockInitialValues({});
      await SettingsService.saveEraCoachSeen(true);
      await SettingsService.saveCoachSeen('victory');
      useSize(tester, size);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      tester.platformDispatcher.localesTestValue = [const Locale('de')];
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      // The HUD around has things that do not fit larger text (not part of these screens).
      final report = FlutterError.onError!;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('overflowed')) report(d);
      };
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(gameStateProvider.notifier).loadGameState(state);
      await tester.pumpWidget(shootable(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              localizationsDelegates: AppTexts.delegates,
              supportedLocales: AppTexts.locales,
              home: const GameScreen()))));
      await settle(tester, frames: 14, realMs: 5);
      // (the tip about aircraft is not what is shown here)
      final understood = find.text('Verstanden');
      if (understood.evaluate().isNotEmpty) await tester.tap(understood.first);
      await settle(tester, frames: 6, realMs: 5);
      return container;
    }

    Future<void> end(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    }

    testWidgets('panel $name', skip: !enabled, (tester) async {
      final s = sunk(start('varga_10'), 'people', 2);
      await game(tester, s.copyWith(scenario: s.scenario!.withObjectives(s.scenario!.objectives!.copyWith(stage: 'corridor'))));
      await shoot(tester, 'townspeople-boats/folded_$name');
      await tester.tap(find.byKey(const ValueKey('mission-goals-open')));
      await settle(tester, frames: 14, realMs: 5);
      await shoot(tester, 'townspeople-boats/open_$name');
      await end(tester);
    });

    testWidgets('card $name', skip: !enabled, (tester) async {
      await game(tester, sunk(start('varga_07'), 'supply', 1));
      await shoot(tester, 'townspeople-boats/card_$name');
      await end(tester);
    });
  }
}
