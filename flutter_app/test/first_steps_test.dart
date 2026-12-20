// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/first_steps/first_steps.dart';
import 'package:flutter_city_frontend/ui3d/hud/first_steps_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameState world({int turn = 1, bool city = true, bool farmer = false, bool farm = false, bool tower = false}) {
  Building b(BuildingType t, int x) => Building.create(t, Position(x: x, y: 0), ownerID: 'player');
  return GameState(
    map: TileMap(),
    units: [
      UnitFactory.createUnit(UnitType.settler, const Position(x: 3, y: 2), ownerID: 'player'),
      if (farmer) UnitFactory.createUnit(UnitType.farmer, const Position(x: 4, y: 2), ownerID: 'player'),
    ],
    buildings: [
      if (city) b(BuildingType.cityCenter, 0),
      if (farm) b(BuildingType.farm, 1),
      if (tower) b(BuildingType.defensiveTower, 2),
      Building.create(BuildingType.cityCenter, const Position(x: 8, y: 8), ownerID: 'ai_player'),
    ],
    resources: ResourcesCollection.initial(),
    cameraPosition: const Position(x: 0, y: 0),
    turn: turn,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
  );
}

Future<FirstStepsController> fresh([Map<String, Object> prefs = const {}]) async {
  SharedPreferences.setMockInitialValues(prefs);
  final c = FirstStepsController();
  await c.load();
  return c;
}

void main() {
  group('steps are worked out from the game', () {
    test('a new game: nothing done but the city when it stands', () async {
      final c = await fresh();
      expect(c.done(world(city: false), 'player'), isEmpty);
      expect(c.done(world(), 'player'), {FirstStep.foundCity});
      expect(c.next({FirstStep.foundCity}), FirstStep.trainFarmer);
    });

    test('a player who did things already sees them ticked at once', () async {
      final c = await fresh();
      final s = world(farmer: true, farm: true, tower: true);
      expect(c.done(s, 'player'), {
        FirstStep.foundCity,
        FirstStep.trainFarmer,
        FirstStep.workField,
        FirstStep.buildTower,
      });
    });

    test('a step stays done when the unit is lost', () async {
      final c = await fresh();
      c.done(world(farmer: true), 'player');
      expect(c.done(world(), 'player'), contains(FirstStep.trainFarmer));
    });

    test('the autopilot step is ticked when the autopilot was tried', () async {
      final c = await fresh();
      expect(c.done(world(), 'player'), isNot(contains(FirstStep.tryAutopilot)));
      c.triedAutopilot();
      expect(c.done(world(), 'player'), contains(FirstStep.tryAutopilot));
    });
  });

  group('when the list is on the map', () {
    test('only the first game has it', () async {
      final c = await fresh();
      await c.startNewGame();
      expect(c.enabledThisGame, isTrue);
      expect(c.button(world(), 'player'), FirstStepsButton.full);
      await c.startNewGame();
      expect(c.enabledThisGame, isFalse);
      expect(c.button(world(), 'player'), FirstStepsButton.none);
    });

    test('the game count survives a restart of the app', () async {
      final c = await fresh();
      await c.startNewGame();
      final again = FirstStepsController();
      await again.load();
      await again.startNewGame();
      expect(again.enabledThisGame, isFalse);
    });

    test('a loaded game has no button, the menu still has the list', () async {
      final c = await fresh();
      await c.startNewGame();
      c.loadedGame();
      expect(c.button(world(), 'player'), FirstStepsButton.none);
      expect(c.done(world(), 'player'), isNotEmpty);
    });

    test('the option shows it in every new game', () async {
      final c = await fresh();
      await c.startNewGame();
      await c.setAlways(true);
      await c.startNewGame();
      expect(c.enabledThisGame, isTrue);
      expect((await fresh({'setting_first_steps_always': true})).always, isTrue);
    });

    test('"Hide goals" removes it for good, the option takes it back', () async {
      final c = await fresh();
      await c.startNewGame();
      await c.hide();
      expect(c.button(world(), 'player'), FirstStepsButton.none);
      final later = await fresh({'setting_first_steps_hidden': true});
      await later.startNewGame();
      expect(later.enabledThisGame, isFalse);
      await later.setAlways(true);
      expect(later.hidden, isFalse);
      await later.startNewGame();
      expect(later.enabledThisGame, isTrue);
    });

    test('never opened by round 4: a small dot; opened: the button stays', () async {
      final c = await fresh();
      await c.startNewGame();
      expect(c.button(world(turn: 3), 'player'), FirstStepsButton.full);
      expect(c.button(world(turn: 4), 'player'), FirstStepsButton.dot);
      await c.opened();
      expect(c.button(world(turn: 4), 'player'), FirstStepsButton.full);
    });

    test('from round 12 it leaves the map', () async {
      final c = await fresh();
      await c.startNewGame();
      await c.opened();
      expect(c.button(world(turn: 11), 'player'), FirstStepsButton.full);
      expect(c.button(world(turn: 12), 'player'), FirstStepsButton.none);
    });

    test('the callout shows in round 1 until the list was opened, once', () async {
      final c = await fresh();
      await c.startNewGame();
      expect(c.showCallout(world(turn: 1), 'player'), isTrue);
      expect(c.showCallout(world(turn: 2), 'player'), isFalse);
      await c.opened();
      expect(c.showCallout(world(turn: 1), 'player'), isFalse);
    });
  });

  group('the views', () {
    Future<ProviderContainer> open(WidgetTester tester, GameState s, {bool newGame = true}) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(gameStateProvider.notifier).loadGameState(s);
      final c = container.read(firstStepsProvider);
      if (newGame) await c.startNewGame();
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Consumer(
                builder: (context, ref, _) => Column(children: [
                  FirstStepsMapButton(
                      state: ref.watch(gameStateProvider),
                      onOpen: () => FirstStepsSheet.show(context, ref, onGo: (step) => goneTo = step)),
                ]),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      return container;
    }

    testWidgets('the button shows the count and the callout, the list opens, Go jumps', (tester) async {
      goneTo = null;
      await open(tester, world());
      expect(find.byKey(const ValueKey('firstStepsButton')), findsOneWidget);
      expect(find.text('1/7'), findsOneWidget);
      expect(find.byKey(const ValueKey('firstStepsCallout')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('firstStepsButton')));
      await tester.pumpAndSettle();
      expect(find.text('First steps'), findsOneWidget);
      expect(find.byKey(const ValueKey('firstStep-trainFarmer')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('firstStepsGo')));
      await tester.pumpAndSettle();
      expect(goneTo, FirstStep.trainFarmer);
    });

    testWidgets('no button without a first game', (tester) async {
      await open(tester, world(), newGame: false);
      expect(find.byKey(const ValueKey('firstStepsButton')), findsNothing);
      expect(find.byKey(const ValueKey('firstStepsDot')), findsNothing);
    });

    testWidgets('a round-4 game never opened shows the dot', (tester) async {
      await open(tester, world(turn: 4));
      expect(find.byKey(const ValueKey('firstStepsDot')), findsOneWidget);
      expect(find.byKey(const ValueKey('firstStepsCount')), findsNothing);
    });

    testWidgets('"Hide goals" asks, then the button is gone', (tester) async {
      final container = await open(tester, world());
      await tester.tap(find.byKey(const ValueKey('firstStepsButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('firstStepsHide')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Menu → First steps'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('firstStepsHideYes')));
      await tester.pumpAndSettle();
      expect(container.read(firstStepsProvider).hidden, isTrue);
      expect(find.byKey(const ValueKey('firstStepsButton')), findsNothing);
    });
  });
}

FirstStep? goneTo;
