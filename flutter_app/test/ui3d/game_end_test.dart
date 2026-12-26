// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_end_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_over_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(Campaign.install);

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

  test('the view goes to the oldest own city, else to where the first lost one was, else nowhere', () {
    final younger = cityAt('c', 9, 'player');
    expect(endPosition(game([other, city, younger]), 'player'), city.position);

    var lost = game([other]);
    expect(endPosition(lost, 'player'), isNull);
    lost = lost.copyWith(
        events: lost.events.copyWith(captures: [taken(7, 9, victim: 'ai_player'), taken(4, 3), taken(5, 6, round: 8)]));
    expect(endPosition(lost, 'player'), const Position(x: 4, y: 1));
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

  testWidgets('in the game: look at the map, ask again, statistics and back', (tester) async {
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

  test('a mission goal "by round N" is judged in the round the game was', () {
    final s = ScenarioStart.build(Campaign.byId('foundations_04')!.resolve(const GameSetup()), worldSeed: 1).state;
    final objectives = ObjectiveLibrary.of('foundations_04');
    final limit = objectives.stars.map((g) => g.when).whereType<ByRound>().first.round;
    final done = s.copyWith(
        turn: limit + 1,
        scenario: s.scenario!.withObjectives(
            s.scenario!.objectives!.copyWith(verdict: Verdict(won: true, round: limit, stars: 3))));
    final goal = objectives.stars.firstWhere((g) => g.when is ByRound);
    final shown = GameEndData.of(done).goals.where((g) => g.bonus).toList()[objectives.stars.indexOf(goal)];
    expect(shown.met, isTrue);
  });

  test('when a person wins, the end is theirs, also if another one is at the screen', () {
    var players = PlayerManager.withDefaultPlayersAndAI();
    players = players.addPlayer(Player.human(id: 'friend', name: 'Friend'));
    final state = game([cityAt('f', 5, 'friend')]).copyWith(playerManager: players);
    expect(state.winnerIds, ['friend']);
    expect(endViewer(state), 'friend');
    expect(endPosition(state, endViewer(state)), const Position(x: 5, y: 5));
  });

  for (final (name, size, scale) in [
    ('a phone held sideways', const Size(568, 320), 1.0),
    ('large text', const Size(360, 640), 2.0),
  ]) {
    testWidgets('$name: everything is there and reachable', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = game([city]);
      final data = GameEndData.of(state.copyWith(history: [
        TurnService.withRoundStats(state.copyWith(history: const []), 1).history.single,
      ]));
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: GameEndScreen(
            data: data,
            instant: true,
            primaryLabel: 'New game',
            onFlight: (_) {},
            onPrimary: (_) {},
            onStats: (_) {},
            onMenu: (_) {}),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const ValueKey('gameEndMap')));
      await tester.pump();
      expect(tester.getRect(find.byKey(const ValueKey('gameEndMap'))).bottom, lessThanOrEqualTo(size.height));
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(800, 330), 2.0), (const Size(844, 390), 1.3)]) {
    testWidgets('the end of a chapter at $size x$scale: the closing words above buttons that stay', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final base = GameEndData.of(game([city]));
      final data = GameEndData(
          victory: true, word: base.word, wordSub: base.wordSub, why: base.why, numbers: base.numbers, history: base.history,
          ids: base.ids, colors: base.colors, names: base.names, me: base.me, stars: 2,
          epilogue: 'Rome is his. A year later, on the Ides of March, men he had pardoned stand around him with daggers.');
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: GameEndScreen(data: data, instant: true, onFlight: (_) {}, onPrimary: (_) {}, onStats: (_) {}, onMenu: (_) {}),
      ));
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(minutes: 2));
      expect(tester.takeException(), isNull);
      // The last chapter has no next one: no main button, the menu stays in sight.
      expect(find.byKey(const ValueKey('gameEndPrimary')), findsNothing);
      expect(tester.getRect(find.byKey(const ValueKey('gameEndMenu'))).bottom, lessThanOrEqualTo(size.height));
      // It scrolls to the end of the words.
      await tester.drag(find.byKey(const ValueKey('gameEndScroll')), const Offset(0, -3000));
      await tester.pumpAndSettle();
      final words = tester.getRect(find.byKey(const ValueKey('gameEndEpilogue')));
      expect(words.bottom, lessThanOrEqualTo(size.height));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  test('closing words only for a won last mission of a chapter that has them', () {
    final last = Campaign.chapters.first.missions.last.id, first = Campaign.chapters.first.missions.first.id;
    String? words(String id, bool won, [String text = 'The end.']) =>
        GameEndData.chapterEpilogue(id, won: won, lookup: (_) => text);
    expect(words(last, true), 'The end.');
    expect(words(last, false), isNull, reason: 'no closing words on a defeat');
    expect(words(first, true), isNull);
    expect(words('free', true), isNull);
    expect(words(last, true, ''), isNull, reason: 'no box without text');
    expect(GameEndData.of(game([city])).epilogue, isNull);
  });

  testWidgets('winning the last mission of Caesar shows his closing words', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final munda = Campaign.chapters.firstWhere((c) => c.id == 'caesar').missions.last;
    expect(munda.id, 'caesar_10');
    final start = ScenarioStart.build(munda.resolve(const GameSetup()), worldSeed: 1).state;
    final progress = start.scenario!.objectives!.copyWith(verdict: const Verdict(won: true, round: 20, stars: 2));
    final data = GameEndData.of(start.copyWith(scenario: start.scenario!.withObjectives(progress)));
    expect(data.epilogue, startsWith('Rome is his'));
    await tester.pumpWidget(MaterialApp(
        home: GameEndScreen(data: data, instant: true, onFlight: (_) {}, onPrimary: (_) {}, onStats: (_) {}, onMenu: (_) {})));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(minutes: 2));
    expect(find.byKey(const ValueKey('gameEndEpilogue')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a finished game is left without a question, and can still be saved by hand', (tester) async {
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

    // The Results button of the bar below the statistics keeps the map bare.
    await tester.tap(find.byKey(const ValueKey('gameOverStats')));
    await wait();
    await tester.tap(find.text('RESULTS').last);
    await wait();
    expect(find.byKey(const Key('gameOverTitle')), findsOneWidget);
    expect(tester.widget<GameHud3D>(find.byType(GameHud3D)).bare, isTrue);

    // By hand: look at the map, then the menu saves.
    await tester.tap(find.byKey(const ValueKey('gameEndMap')));
    await wait();
    await tester.tap(find.text('More'));
    await wait();
    await tester.tap(find.byKey(const ValueKey('more-saveload')));
    await wait();
    final save = find.byKey(const ValueKey('more-autosave'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    // The game is packed in the background: real time and frames in turn.
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await wait();
    expect(await tester.runAsync(SaveGameService.getSaveList), isNotEmpty);
    await tester.tap(find.byKey(const ValueKey('resultsButton')));
    await wait();

    // On to a new game: no window in between.
    await tester.tap(find.byKey(const ValueKey('gameEndPrimary')));
    await wait(12);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byKey(const Key('gameOverTitle')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('a new game from the menu over a finished one asks nothing about saving it', (tester) async {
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
    await tester.tap(find.byKey(const ValueKey('gameEndMap')));
    await wait();
    await tester.tap(find.text('More'));
    await wait();
    await tester.tap(find.byKey(const ValueKey('more-saveload')));
    await wait();
    final entry = find.byKey(const ValueKey('more-new_game'));
    await tester.ensureVisible(entry);
    // Nothing asks any more, and the entry does not say so.
    expect(find.text('asks first'), findsNothing);
    await tester.tap(entry);
    await wait(12);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(GameSetupScreen), findsOneWidget);
    expect(await tester.runAsync(SaveGameService.getSaveList), isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('from the end of a finished game to the main menu, without a question', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(game([city]));
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c, child: MaterialApp(navigatorKey: navigator, home: const Text('start'))));
    navigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => const GameScreen()));
    Future<void> wait([int times = 8]) async {
      for (var i = 0; i < times; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await wait(18);
    await tester.tap(find.byKey(const ValueKey('gameEndMenu')));
    await wait();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('start'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });
}
