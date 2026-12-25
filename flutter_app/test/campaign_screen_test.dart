// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/campaign_screen.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/ui3d/hud/mission_stars.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(Campaign.install);

  testWidgets('the chapter shows stars, every mission is open, the briefing names the goals', (tester) async {
    SharedPreferences.setMockInitialValues({'setting_campaign_stars': '{"foundations_01":2}'});
    await tester.pumpWidget(const MaterialApp(home: CampaignScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('2 of 30 stars'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    expect(tester.widget<ListTile>(find.byKey(const ValueKey('mission-foundations_03'))).enabled, isTrue);
    await tester.tap(find.byKey(const ValueKey('mission-foundations_02')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('• Grow the city to level 3'), findsOneWidget);
    expect(find.byKey(const ValueKey('mission-start')), findsOneWidget);
  });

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

  test('a rebuilt mission takes over the stars of the one it replaces, and keeps the better', () async {
    SharedPreferences.setMockInitialValues({'setting_campaign_stars': '{"caesar_20":3,"caesar_05":1}'});
    expect((await SettingsService.loadCampaignStars())['caesar_05'], 3);
    SharedPreferences.setMockInitialValues({'setting_campaign_stars': '{"caesar_20":1,"caesar_05":2}'});
    expect((await SettingsService.loadCampaignStars())['caesar_05'], 2);
    SharedPreferences.setMockInitialValues({});
    expect(await SettingsService.loadCampaignStars(), isEmpty);
  });
}
