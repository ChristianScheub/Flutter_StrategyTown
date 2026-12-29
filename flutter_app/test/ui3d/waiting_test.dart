// A unit that waits to be handed over: grey on the map, a card when asked, marked when it becomes the player's.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/ui3d/hud/era_help.dart';
import 'package:flutter_city_frontend/ui3d/hud/waiting_units.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_city_frontend/ui3d/widgets/mini_map_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Objectives original;
  setUpAll(() {
    Campaign.install();
    original = ObjectiveLibrary.of('genghis_01');
    ObjectiveLibrary.register(
        'genghis_01',
        Objectives(
            stages: original.stages,
            defeat: original.defeat,
            roundLimit: original.roundLimit,
            waiting: const [
              Waiting('pursuit', UnitType.farmer, 8, 18, goal: 'cart'),
              Waiting('later', UnitType.rider, 9, 18, byRound: 5),
            ]));
  });
  tearDownAll(() => ObjectiveLibrary.register('genghis_01', original));

  GameState start() => ScenarioStart.build(Campaign.byId('genghis_01')!.resolve(const GameSetup()), worldSeed: 1).state;

  testWidgets('grey on both maps, asked about with nothing selected, gone once handed over', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(start());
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
    GameMap3D map() => tester.widget<GameMap3D>(find.byType(GameMap3D));
    expect([for (final w in map().waiting) w.place], const [Position(x: 8, y: 18), Position(x: 9, y: 18)]);
    expect(tester.widget<MiniMap3D>(find.byType(MiniMap3D)).waiting, hasLength(2));
    final card = find.byKey(const ValueKey('noticeBanner'));
    expect(find.textContaining('Waiting here.'), findsNothing);

    // With a unit selected the tap is its order.
    final own = c.read(gameStateProvider).units.firstWhere((u) => u.type == UnitType.commander);
    c.read(gameControllerProvider).selectUnit(own.id);
    await wait();
    map().onTileTap(const Position(x: 8, y: 18));
    await wait();
    expect(find.textContaining('Waiting here.'), findsNothing);
    c.read(gameControllerProvider).clearSelection();
    await wait();

    // A tip that stands there waits while the card is open: the two never lie over each other.
    expect(find.byType(CoachCard), findsOneWidget);
    map().onTileTap(const Position(x: 8, y: 18));
    await wait();
    expect(find.textContaining('Waiting here.'), findsOneWidget);
    expect(find.byType(CoachCard), findsNothing);
    expect(find.textContaining(RegExp('Waiting here.\n.+')), findsOneWidget);
    await tester.tap(find.descendant(of: card, matching: find.byTooltip('Close')));
    await wait();
    expect(find.textContaining('Waiting here.'), findsNothing);

    map().onTileTap(const Position(x: 9, y: 18));
    await wait();
    expect(find.textContaining('by round 5 at the latest'), findsOneWidget);

    // Real taps: on the figure, which reaches into the tile behind, but not where an enemy or a command is meant.
    // The view on the cart's tile: what is in the middle of the map is that tile.
    c.read(gameStateProvider.notifier).adoptGame(StartedGame(state: start().copyWith(cameraPosition: const Position(x: 8, y: 18))));
    await wait();
    await wait();
    final middle = tester.getCenter(find.byType(GameMap3D));
    await tester.tapAt(middle.translate(0, -28));
    await wait();
    expect(find.textContaining('Waiting here.'), findsOneWidget);
    await tester.tap(find.descendant(of: card, matching: find.byTooltip('Close')));
    await wait();
    c.read(gameControllerProvider).clearSelection();
    final commander = c.read(gameStateProvider).units.firstWhere((u) => u.type == UnitType.commander);
    c.read(gameControllerProvider).selectUnit(commander.id);
    await wait();
    await tester.tapAt(middle.translate(0, -28));
    await wait();
    expect(find.textContaining('Waiting here.'), findsNothing);
    c.read(gameControllerProvider).clearSelection();
    await wait();

    // Painting the marks draws no id of the game.
    final ids = GameRng.idCalls;
    await wait();
    expect(GameRng.idCalls, ids);

    // Something else chosen puts the card away.
    map().onTileTap(const Position(x: 9, y: 18));
    await wait();
    expect(find.textContaining('Waiting here.'), findsOneWidget);
    c.read(gameControllerProvider).selectUnit(commander.id);
    await wait();
    c.read(gameControllerProvider).clearSelection();
    await wait();
    expect(find.textContaining('Waiting here.'), findsNothing);

    // A later game where it was handed over already marks nothing.
    final loaded = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).adoptGame(StartedGame(
        state: loaded.copyWith(
            scenario: loaded.scenario!.withObjectives(loaded.scenario!.objectives!.copyWith(fired: {'pursuit'})))));
    await wait();
    await tester.pump(const Duration(seconds: 3));
    expect(map().waiting, hasLength(1));
    expect(c.read(gameStateProvider).scenario!.objectives!.fired, {'pursuit'});

    // Handed over: no grey unit any more.
    final state = c.read(gameStateProvider);
    final progress = state.scenario!.objectives!;
    c.read(gameStateProvider.notifier)
        .loadGameState(state.copyWith(scenario: state.scenario!.withObjectives(progress.copyWith(fired: {'pursuit', 'later'}))));
    await wait();
    expect(map().waiting, isEmpty);
    expect(WaitingUnit.of(c.read(gameStateProvider)), isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('the shared sign of a group opens its card, also with something standing on its first tile', (tester) async {
    final before = ObjectiveLibrary.of('genghis_01');
    addTearDown(() => ObjectiveLibrary.register('genghis_01', before));
    ObjectiveLibrary.register(
        'genghis_01',
        Objectives(
            stages: original.stages,
            defeat: original.defeat,
            roundLimit: original.roundLimit,
            waiting: const [
              Waiting('pursuit', UnitType.farmer, 8, 18, goal: 'cart'),
              Waiting('pursuit', UnitType.farmer, 9, 18, goal: 'cart'),
            ]));
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final state = start();
    final commander = state.units.firstWhere((u) => u.type == UnitType.commander);
    c.read(gameStateProvider.notifier).adoptGame(StartedGame(
        state: state.copyWith(cameraPosition: const Position(x: 8, y: 18), units: [
      for (final u in state.units) u.id == commander.id ? u.copyWith(position: const Position(x: 8, y: 18)) : u,
    ])));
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
    await wait();
    c.read(gameControllerProvider).clearSelection();
    await wait();
    final camera = tester.state<GameMap3DState>(find.byType(GameMap3D)).camera;
    final first = camera.worldToScreen(8.5, 18.5, 0), second = camera.worldToScreen(9.5, 18.5, 0);
    final sign = tester.getTopLeft(find.byType(GameMap3D)) + Offset((first.dx + second.dx) / 2, second.dy + 30);
    await tester.tapAt(sign);
    await wait();
    expect(find.textContaining('Waiting here.'), findsOneWidget);

    // While a unit is told where to go, the tile under the sign wins.
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('noticeBanner')), matching: find.byTooltip('Close')));
    final other = c.read(gameStateProvider).units.firstWhere((u) => u.id != commander.id && u.type == UnitType.rider);
    c.read(gameControllerProvider).selectUnit(other.id);
    await wait();
    await tester.tapAt(sign);
    await wait();
    expect(find.textContaining('Waiting here.'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });

  testWidgets('seen from far, a tap on a waiting tile is that unit and not its neighbour\'s figure; an arrival mark '
      'takes the card over', (tester) async {
    ObjectiveLibrary.register(
        'genghis_01',
        Objectives(
            stages: original.stages,
            defeat: original.defeat,
            roundLimit: original.roundLimit,
            triggers: const [
              Trigger('relief', RoundReached(1), [Spawn('you', [(UnitType.rider, 8, 16)], tag: 'relief')], warning: 2),
            ],
            waiting: const [
              Waiting('pursuit', UnitType.farmer, 8, 18, goal: 'cart'),
              Waiting('later', UnitType.rider, 9, 18, byRound: 5),
            ]));
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final state = start();
    c.read(gameStateProvider.notifier).adoptGame(StartedGame(
        state: state.copyWith(
            cameraPosition: const Position(x: 9, y: 18),
            scenario: state.scenario!.withObjectives(state.scenario!.objectives!.copyWith(due: {'relief': state.turn + 2})))));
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
    final card = find.byKey(const ValueKey('noticeBanner'));
    Future<void> close() async {
      await tester.tap(find.descendant(of: card, matching: find.byTooltip('Close')));
      await wait();
    }

    await close(); // the card of what is on its way
    // Seen from half the distance the two figures stand close: each tile is smaller than the touch area.
    final map = find.byType(GameMap3D);
    final camera = tester.state<GameMap3DState>(map).camera..zoom = .5;
    await wait();
    final tile = tester.getTopLeft(map) + camera.worldToScreen(9.5, 18.5, 0);
    await tester.tapAt(tile);
    await wait();
    expect(camera.zoom, .5);
    expect(find.textContaining('by round 5'), findsOneWidget);

    tester.widget<GameMap3D>(map).onTileTap(const Position(x: 8, y: 16));
    await wait();
    expect(find.textContaining('by round 5'), findsNothing);
    expect(find.text('Reinforcements on the way'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });
}
