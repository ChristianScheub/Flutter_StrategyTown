// Units of a mission that are on their way: one card says so, a mark stands where they arrive.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/ui3d/hud/arrival_news.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// genghis_01 with three notices: of the enemy, of the player's own and of the ally.
Objectives _with(Objectives base) => Objectives(
      stages: base.stages,
      defeat: base.defeat,
      roundLimit: base.roundLimit,
      triggers: const [
        Trigger('foes', RoundReached(1), [Spawn('hunt', [(UnitType.rider, 1, 7)], tag: 'foes')], warning: 2),
        Trigger('mine', RoundReached(1), [Spawn('you', [(UnitType.rider, 4, 16)], tag: 'mine')], warning: 1),
        Trigger('friends', RoundReached(1), [Spawn('toghrul', [(UnitType.rider, 3, 7)], tag: 'friends')], warning: 3),
      ],
    );

void main() {
  late Objectives original;
  setUpAll(() {
    Campaign.install();
    original = ObjectiveLibrary.of('genghis_01');
    ObjectiveLibrary.register('genghis_01', _with(original));
  });
  tearDownAll(() => ObjectiveLibrary.register('genghis_01', original));

  GameState noticed() {
    final state = ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1).state;
    final progress = state.scenario!.objectives!;
    return state.copyWith(
        scenario: state.scenario!
            .withObjectives(progress.copyWith(due: {'foes': state.turn + 2, 'mine': state.turn + 1, 'friends': state.turn + 3})));
  }

  test('what is coming is told by whose it is, the soonest first', () {
    final coming = Coming.of(noticed());
    expect([for (final c in coming) (c.kind, c.rounds)], [(ArrivalKind.own, 1), (ArrivalKind.enemy, 2), (ArrivalKind.ally, 3)]);
    expect(coming.first.place, const Position(x: 4, y: 16));
  });

  testWidgets('one card for all of them, gone once closed and back with a tap on a mark', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(noticed());
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
            localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: const GameScreen())));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('Reinforcements on the way'), findsOneWidget);
    expect(find.textContaining('Your reinforcements arrive in 1 round.'), findsOneWidget);
    expect(find.textContaining('Enemies arrive in 2 rounds.'), findsOneWidget);
    expect(find.textContaining('Allies arrive in 3 rounds.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Reinforcements on the way'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('noticeBanner')), matching: find.byTooltip('Close')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Reinforcements on the way'), findsNothing);
    Future<void> tapTile(Position p) async {
      tester.widget<GameMap3D>(find.byType(GameMap3D)).onTileTap(p);
      await tester.pump(const Duration(milliseconds: 300));
    }

    // With a unit selected the tap on a mark is its move, not the card.
    final own = c.read(gameStateProvider).units.firstWhere((u) => u.type == UnitType.commander);
    c.read(gameControllerProvider).selectUnit(own.id);
    await tester.pump(const Duration(milliseconds: 300));
    await tapTile(const Position(x: 1, y: 7));
    expect(find.text('Reinforcements on the way'), findsNothing);
    c.read(gameControllerProvider).clearSelection();
    await tester.pump(const Duration(milliseconds: 300));
    // Nor where something of the player's stands.
    await tapTile(own.position);
    expect(find.text('Reinforcements on the way'), findsNothing);
    c.read(gameControllerProvider).clearSelection();
    await tester.pump(const Duration(milliseconds: 300));
    await tapTile(const Position(x: 1, y: 7));
    expect(find.text('Reinforcements on the way'), findsOneWidget);
    expect(find.textContaining('Enemies arrive'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('noticeBannerShow')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Reinforcements on the way'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('the marks reach both maps, fog hides nothing, a new game shows the card again, what came is gone',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(noticed());
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
            localizationsDelegates: AppTexts.delegates, supportedLocales: AppTexts.locales, home: const GameScreen())));
    Future<void> wait() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await wait();
    expect(tester.widget<GameMap3D>(find.byType(GameMap3D)).arrivals, hasLength(3));
    expect(tester.widget<MiniMap3D>(find.byType(MiniMap3D)).arrivals, hasLength(3));
    expect(Coming.of(noticed().copyWith(fogOfWar: true)), Coming.of(noticed()));

    // The round report is open while another game is loaded: its card comes all the same.
    tester.widget<GameHud3D>(find.byType(GameHud3D)).onEndTurn();
    for (var i = 0; i < 5; i++) {
      await wait();
    }
    final open = tester.widget<GameHud3D>(find.byType(GameHud3D)).moreMenu?.onReport;
    expect(open, isNotNull);
    open!();
    await wait();
    // (the game loaded next is of the report's round, so that only the reset takes the report down)
    c.read(gameStateProvider.notifier).loadGameState(noticed().copyWith(turn: c.read(gameStateProvider).turn));
    await wait();
    expect(find.text('Reinforcements on the way'), findsOneWidget);

    // Arrived: no card and no mark.
    final state = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).loadGameState(state.copyWith(
        scenario: state.scenario!.withObjectives(state.scenario!.objectives!.copyWith(due: const {}))));
    await wait();
    expect(find.text('Reinforcements on the way'), findsNothing);
    expect(tester.widget<GameMap3D>(find.byType(GameMap3D)).arrivals, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });
}
