import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_moment.dart';
import 'package:flutter_city_frontend/ui3d/hud/weather_report.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'era_world.dart';

void main() {
  testWidgets('the first-promotion tip waits until the round report and the notice are closed', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    // A round with news of the weather, so that there is a report to open.
    var start = eraWorld().copyWith(eventFrequency: EventFrequency.wild);
    while (!WeatherSection.hasNews(start.copyWith(turn: start.turn + 1), 'h')) {
      start = start.copyWith(turn: start.turn + 1);
    }
    final notifier = container.read(gameStateProvider.notifier)..loadGameState(start);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: const GameScreen())));
    Future<void> settle() async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await settle();
    final unit = start.units.firstWhere((u) => u.ownerID == 'h');
    final next = start.turn + 1;
    notifier.updateState(start.copyWith(
        turn: next,
        events: start.events.copyWith(promotions: [
          Promotion(
              round: start.turn,
              unitId: unit.id,
              unitType: unit.type,
              owner: 'h',
              rank: UnitRank.veteran,
              x: unit.position.x,
              y: unit.position.y),
        ])));
    await settle();
    final tip = find.text('First promotion');
    final chip = find.byKey(const ValueKey('roundReportChip'));
    await tester.tap(chip);
    await settle();
    expect(find.byKey(const ValueKey('roundReport')), findsOneWidget);
    expect(tip, findsNothing);
    // Report closed: the held notice comes, still no tip over its buttons.
    await tester.tap(find.byTooltip('Close').first);
    await settle();
    expect(find.byType(NoticeBanner), findsOneWidget);
    expect(tip, findsNothing);
    // Both gone: now it is shown, so it was not lost.
    await tester.tap(find.descendant(of: find.byType(NoticeBanner), matching: find.byTooltip('Close')));
    await settle();
    expect(tip, findsOneWidget);
  });
}
