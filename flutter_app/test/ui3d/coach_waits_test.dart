import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_moment.dart';
import 'package:flutter_city_frontend/ui3d/hud/weather_report.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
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

  testWidgets('report, notice, arrival card and tip come one after the other', (tester) async {
    Campaign.install();
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final original = ObjectiveLibrary.of('genghis_01');
    ObjectiveLibrary.register(
        'genghis_01',
        Objectives(
            stages: original.stages,
            defeat: original.defeat,
            roundLimit: original.roundLimit,
            triggers: const [
              Trigger('foes', RoundReached(1), [Spawn('hunt', [(UnitType.rider, 1, 7)], tag: 'foes')], warning: 2),
            ]));
    addTearDown(() => ObjectiveLibrary.register('genghis_01', original));
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final mission = ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1)
        .state
        .copyWith(eventFrequency: EventFrequency.wild);
    final side = mission.scenario!.objectives!.side;
    var start = mission;
    while (!WeatherSection.hasNews(start.copyWith(turn: start.turn + 1), side)) {
      start = start.copyWith(turn: start.turn + 1);
    }
    final notifier = container.read(gameStateProvider.notifier)..loadGameState(start);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: const GameScreen())));
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await settle();
    final unit = start.units.firstWhere((u) => u.ownerID == side);
    final next = start.turn + 1;
    // The next round brings a promotion and the word that enemies are on their way.
    final progress = start.scenario!.objectives!;
    notifier.updateState(start.copyWith(
        turn: next,
        scenario: start.scenario!.withObjectives(progress.copyWith(due: {'foes': next + 2})),
        events: start.events.copyWith(promotions: [
          Promotion(
              round: start.turn,
              unitId: unit.id,
              unitType: unit.type,
              owner: side,
              rank: UnitRank.veteran,
              x: unit.position.x,
              y: unit.position.y),
        ])));
    await settle();
    final tip = find.text('First promotion');
    final arrival = find.text('Reinforcements on the way');
    Future<void> close() async {
      await tester.tap(find.descendant(of: find.byType(NoticeBanner), matching: find.byTooltip('Close')));
      await settle();
    }

    await tester.tap(find.byKey(const ValueKey('roundReportChip')));
    await settle();
    expect(find.byKey(const ValueKey('roundReport')), findsOneWidget);
    expect(arrival, findsNothing);
    expect(tip, findsNothing);
    await tester.tap(find.byTooltip('Close').first);
    await settle();
    // The notice first, then the card, then the tip: never two of them at once.
    expect(find.byType(NoticeBanner), findsOneWidget);
    expect(arrival, findsNothing);
    expect(tip, findsNothing);
    await close();
    expect(arrival, findsOneWidget);
    expect(tip, findsNothing);
    await close();
    expect(tip, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });
}

