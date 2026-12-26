// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/mission_briefing_screen.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/ui3d/hud/mission_stars.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(Campaign.install);

  testWidgets('a won mission shows its stars, keeps them and offers the next one', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final state = ScenarioStart.build(Campaign.byId('foundations_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    c.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: GameScreen())));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('mission-goals')), findsOneWidget);

    final progress = state.scenario!.objectives!.copyWith(verdict: const Verdict(won: true, round: 4, stars: 3));
    c.read(gameStateProvider.notifier).loadGameState(state.copyWith(scenario: state.scenario!.withObjectives(progress)));
    // The word, the flight and the sheet of the end.
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.byKey(const Key('gameOverTitle')), findsOneWidget);
    expect(find.byType(MissionStars), findsOneWidget);
    expect(find.text('Next mission'), findsOneWidget);
    expect(await SettingsService.loadCampaignStars(), {'foundations_01': 3});
  });

  testWidgets('the end of a chapter leads to the card of the next one, not straight into a mission', (tester) async {
    SharedPreferences.setMockInitialValues({'setting_campaign_chapter': 'foundations'});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final last = Campaign.chapters.first.missions.last;
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final state = ScenarioStart.build(last.resolve(const GameSetup()), worldSeed: 1).state;
    c.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
            localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: GameScreen())));
    Future<void> wait([int times = 6]) async {
      for (var i = 0; i < times; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await wait(2);
    final progress = state.scenario!.objectives!.copyWith(verdict: const Verdict(won: true, round: 4, stars: 3));
    c.read(gameStateProvider.notifier).loadGameState(state.copyWith(scenario: state.scenario!.withObjectives(progress)));
    await wait(16);
    await tester.tap(find.byKey(const ValueKey('gameEndPrimary')));
    await wait();
    expect(find.byKey(ValueKey('open-${Campaign.chapters[1].id}')), findsOneWidget);
    expect(find.byKey(const ValueKey('mission-start')), findsNothing);
    expect(c.read(gameStateProvider).scenario!.id, last.id);
    // Never played, so it is not marked as the last played one.
    expect(await SettingsService.loadCampaignChapter(), 'foundations');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });

  test('a rebuilt mission takes over the stars of the one it replaces, and keeps the better', () async {
    SharedPreferences.setMockInitialValues({'setting_campaign_stars': '{"caesar_20":3,"caesar_05":1}'});
    expect((await SettingsService.loadCampaignStars())['caesar_05'], 3);
    SharedPreferences.setMockInitialValues({'setting_campaign_stars': '{"caesar_20":1,"caesar_05":2}'});
    expect((await SettingsService.loadCampaignStars())['caesar_05'], 2);
    SharedPreferences.setMockInitialValues({});
    expect(await SettingsService.loadCampaignStars(), isEmpty);
  });

  testWidgets('the briefing says when and where, on top and above the order; without the texts it is as before', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> show(String id) async {
      await tester.pumpWidget(MaterialApp(
          key: ValueKey(id),
          localizationsDelegates: AppTexts.delegates,
          supportedLocales: AppTexts.locales,
          home: MissionBriefingScreen(mission: Campaign.byId(id)!)));
      await tester.pumpAndSettle();
    }

    await show('hannibal_05');
    final when = find.text('Autumn 218 BC · The Alps');
    expect(when, findsNWidgets(2));
    expect(tester.getRect(when.first).bottom, lessThan(844 / 2));
    expect(find.textContaining('You have slipped past Scipio'), findsOneWidget);

    await show('foundations_01');
    expect(find.textContaining(' BC · '), findsNothing);
  });
}
