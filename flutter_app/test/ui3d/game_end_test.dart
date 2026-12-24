// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/game/game_state_notifier.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_end_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_over_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  CityCenter cityAt(String id, int x, String owner) =>
      CityCenter(id: id, position: Position(x: x, y: x), unitCosts: const {}, ownerID: owner);
  final city = cityAt('a', 3, 'player');
  final other = cityAt('b', 20, 'ai_player');

  GameState game(List<Building> buildings, {List<Unit> units = const []}) => GameState(
        map: TileMap(),
        units: units,
        buildings: buildings,
        resources: ResourcesCollection.initial(),
        cameraPosition: const Position(x: 0, y: 0),
        turn: 12,
        playerManager: PlayerManager.withDefaultPlayersAndAI(),
        currentPlayerId: 'player',
      );

  CityCapture taken(int x, int level, {int round = 3, String victim = 'player'}) => CityCapture(
      round: round,
      cityId: 'c$x',
      cityName: 'c$x',
      x: x,
      y: 1,
      taker: 'ai_player',
      victim: victim,
      oldLevel: level,
      newLevel: 1,
      newRadius: 1,
      loot: const {},
      gained: 0);

  test('the view goes to the largest own city, else to where the largest lost one was, else nowhere', () {
    expect(endPosition(game([city, other]), 'player'), city.position);

    var lost = game([other]);
    expect(endPosition(lost, 'player'), isNull);
    lost = lost.copyWith(
        events: lost.events
            .copyWith(captures: [taken(4, 3), taken(5, 6), taken(6, 6, round: 8), taken(7, 9, victim: 'ai_player')]));
    expect(endPosition(lost, 'player'), const Position(x: 6, y: 1), reason: 'the latest of the two largest');
  });

  test('a lost game says so, in which round, and counts the most cities there ever were', () {
    final state = game([other]);
    final data = GameEndData.of(state);
    expect(data.victory, isFalse);
    expect(data.word, 'Defeat');
    expect(data.wordSub, 'You lost');
    expect(data.numbers.map((n) => n.$1), ['Rounds', 'Most cities', 'Destroyed', 'Units lost']);
    expect(data.numbers.first.$2, 12);
    expect(GameOverText.of(state).title, 'Defeat');
  });

  test('a won game counts the own cities and names the realm', () {
    final data = GameEndData.of(game([city]));
    expect(data.victory, isTrue);
    expect(data.realm, 'Your realm · 1 city');
    expect(data.numbers[1], ('Cities', 1));
  });

  Future<({int Function() flights, int Function() primary})> open(WidgetTester tester,
      {bool instant = false, bool still = false}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var flights = 0, primary = 0;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: still), child: child!),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => GameEndScreen.show(
              context,
              () => GameEndScreen(
                    data: GameEndData.of(game([city])),
                    instant: instant,
                    primaryLabel: 'New game',
                    onFlight: (_) => flights++,
                    onPrimary: (_) => primary++,
                    onStats: (_) {},
                    onMenu: (_) {},
                  )),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    return (flights: () => flights, primary: () => primary);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('gameEndMap')));
    await tester.pumpAndSettle(const Duration(milliseconds: 500), EnginePhase.sendSemanticsUpdate,
        const Duration(minutes: 2));
  }

  testWidgets('first the word, then the flight, then the sheet whose buttons answer after a moment', (tester) async {
    final calls = await open(tester);
    expect(find.text('VICTORY!'), findsOneWidget);
    expect(find.byKey(const ValueKey('gameEndPrimary')), findsNothing);
    expect(calls.flights(), 0);
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 100));
    expect(calls.flights(), 1);
    expect(find.text('Your realm · 1 city'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('gameEndPrimary'))).onPressed, isNull);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.byKey(const ValueKey('gameEndPrimary')));
    expect(calls.primary(), 1);
    expect(calls.flights(), 1);
    await close(tester);
  });

  testWidgets('a tap skips the show, but not at once', (tester) async {
    final calls = await open(tester);
    await tester.tap(find.byKey(const ValueKey('gameEndSkip')));
    await tester.pump();
    expect(find.byKey(const ValueKey('gameEndPrimary')), findsNothing);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('gameEndSkip')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const ValueKey('gameEndPrimary')), findsOneWidget);
    expect(calls.flights(), 1);
    await close(tester);
  });

  for (final (name, instant, still) in [('asked for again', true, false), ('without motion', false, true)]) {
    testWidgets('$name the end is there at once', (tester) async {
      final calls = await open(tester, instant: instant, still: still);
      expect(find.byKey(const ValueKey('gameEndPrimary')), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const ValueKey('gameEndPrimary'))).onPressed, isNotNull);
      expect(calls.flights(), 1);
      await close(tester);
    });
  }

  testWidgets('in the game: look at the map, ask again, statistics and back, save before leaving', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(game([city]));
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: GameScreen())));
    Future<void> wait() async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await wait();
    // The game was over when the screen opened: its end is there without the show.
    expect(find.text('Loaded game · ended in round 12'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('gameEndMap')));
    await wait();
    expect(find.byKey(const Key('gameOverTitle')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('resultsButton')));
    await wait();
    expect(find.byKey(const Key('gameOverTitle')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('gameOverStats')));
    await wait();
    await tester.tap(find.byKey(const ValueKey('stats-back')));
    await wait();
    expect(find.byKey(const Key('gameOverTitle')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('gameOverStats')));
    await wait();
    await tester.tap(find.byTooltip('Close'));
    await wait();
    expect(find.byKey(const Key('gameOverTitle')), findsNothing, reason: '✕ goes to the map');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('a game that ends now is not saved by itself: leaving it asks first', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(game([city, other]));
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: GameScreen())));
    Future<void> wait([int times = 6]) async {
      for (var i = 0; i < times; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await wait();
    c.read(gameStateProvider.notifier).updateState(game([city]));
    await wait(18);
    expect(find.byKey(const Key('gameOverTitle')), findsOneWidget);
    expect(find.textContaining('Loaded game'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('gameEndMenu')));
    await wait();
    expect(find.text('This finished game is not saved automatically.'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await wait();
    expect(find.byKey(const Key('gameOverTitle')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('gameEndPrimary')));
    await wait();
    expect(find.text('Start a new game?'), findsOneWidget);
    await tester.tap(find.text('Save first'));
    // The game is packed in the background: real time and frames in turn.
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await wait();
    expect(find.byKey(const Key('gameOverTitle')), findsNothing, reason: 'saved, and on to the new game');
    expect(await tester.runAsync(SaveGameService.getSaveList), isNotEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });
}
