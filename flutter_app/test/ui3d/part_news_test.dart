// A mission in parts says when a part is done: what was done, what is next, and where to look.
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/ui3d/hud/mission_panel.dart';
import 'package:flutter_city_frontend/ui3d/hud/part_news.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

void main() {
  setUpAll(Campaign.install);

  test('the next part names what was done, the new goal and its place', () {
    final state = ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    final progress = state.scenario!.objectives!;
    final next = state.copyWith(scenario: state.scenario!.withObjectives(progress.copyWith(stage: 'home')));
    expect(PartNews.between(state, state, known: state), isNull);
    final news = PartNews.between(state, next, known: next)!;
    expect((news.done, news.total), (1, 2));
    expect(news.finished, ['camp']);
    expect(news.goals, ['cart']);
    expect(news.newEnemies, isFalse);
    expect(news.place, const Position(x: 4, y: 16));
  });

  testWidgets('on the map the window comes once, shows the goal on request and leaves a dot on the folded flag',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final state = ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    c.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
            localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: GameScreen())));
    Future<void> wait(int ticks) async {
      for (var i = 0; i < ticks; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await wait(4);
    final progress = state.scenario!.objectives!;
    c.read(gameStateProvider.notifier)
        .updateState(state.copyWith(scenario: state.scenario!.withObjectives(progress.copyWith(stage: 'home'))));
    await wait(10);
    expect(find.byKey(const ValueKey('partStamp')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('partShow')));
    await wait(16);
    expect(find.byKey(const ValueKey('partStamp')), findsNothing);
    expect(tester.widget<Badge>(find.byKey(const ValueKey('mission-goals-new'))).isLabelVisible, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('the goals panel says which part it is', (tester) async {
    final state = ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppTexts.delegates,
        supportedLocales: AppTexts.locales,
        home: Scaffold(body: Align(alignment: Alignment.topLeft, child: MissionPanel(state: state)))));
    await tester.pumpAndSettle();
    expect(find.text('Part 1 of 2'), findsOneWidget);
  });

  test('a great battle keeps to its acts', () {
    final state = ScenarioStart.build(Campaign.byId('caesar_05')!.resolve(const GameSetup()), worldSeed: 1).state;
    final objectives = ObjectiveLibrary.of('caesar_05');
    final next = state.copyWith(
        scenario: state.scenario!.withObjectives(state.scenario!.objectives!.copyWith(stage: objectives.stages[1].id)));
    expect(PartNews.between(state, next, known: next), isNull);
  });

  testWidgets('the ground of a goal still to do is outlined, and its line takes the map there', (tester) async {
    final state = ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    final home = state.copyWith(
        scenario: state.scenario!.withObjectives(state.scenario!.objectives!.copyWith(stage: 'home')));
    // A camp to beat names no ground; a cart to bring home does.
    expect(PartNews.goalAreas(state), isEmpty);
    final area = PartNews.goalAreas(home).single;
    expect(area.contains(const Position(x: 4, y: 16)), isTrue);

    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Position? shown;
    await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppTexts.delegates,
        supportedLocales: AppTexts.locales,
        home: Scaffold(
            body: Align(alignment: Alignment.topLeft, child: MissionPanel(state: home, onLookAt: (p) => shown = p)))));
    await tester.pumpAndSettle();
    final line = find.byKey(const ValueKey('mission-goal-cart'));
    expect(tester.getSize(line).height, greaterThanOrEqualTo(48));
    await tester.tap(line);
    expect(shown, const Position(x: 4, y: 16));
  });

  testWidgets('a goal shows no enemy the player cannot see', (tester) async {
    final state = ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    final camp = state.scenario!.objectives!.tags['camp']!.toSet();
    final unseen = state.copyWith(units: [for (final u in state.units) if (!camp.contains(u.id)) u]);
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget panel(GameState known) => MaterialApp(
        localizationsDelegates: AppTexts.delegates,
        supportedLocales: AppTexts.locales,
        home: Scaffold(
            body: Align(alignment: Alignment.topLeft, child: MissionPanel(state: state, known: known, onLookAt: (_) {}))));
    await tester.pumpWidget(panel(state));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mission-goal-camp')), findsOneWidget);
    await tester.pumpWidget(panel(unseen));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mission-goal-camp')), findsNothing);
  });

  testWidgets('a loaded game that is further on shows no window', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final state = ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    c.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
            localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: GameScreen())));
    Future<void> wait(int ticks) async {
      for (var i = 0; i < ticks; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await wait(4);
    c.read(gameStateProvider.notifier).loadGameState(state.copyWith(
        scenario: state.scenario!.withObjectives(state.scenario!.objectives!.copyWith(stage: 'home'))));
    await wait(10);
    expect(find.byKey(const ValueKey('partStamp')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });

  test('a fixed place the player has not found yet is still to do', () {
    final state = ScenarioStart.build(Campaign.byId('varga_08')!.resolve(const GameSetup()), worldSeed: 1).state;
    final progress = state.scenario!.objectives!;
    final goal = ObjectiveLibrary.of('varga_08').stages.first.goals.first;
    // What the player knows at the start: none of the enemy.
    final known = state.copyWith(
        units: [for (final u in state.units) if (u.ownerID == progress.side) u],
        buildings: [for (final b in state.buildings) if (b.ownerID == progress.side) b]);
    expect(PartNews.placeOf(goal.when, ObjectiveView(state, progress, state.turn), known), const Position(x: 28, y: 11));
  });
}
