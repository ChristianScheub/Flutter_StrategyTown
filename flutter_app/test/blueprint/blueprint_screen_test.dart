// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/blueprint/blueprint_runner.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/ui3d/widgets/game_map_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'blueprint_test.dart' show architect, cityWorld, me, towerAt, walls;

/// The blueprint mode on the real game screen, on a phone.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> frames(WidgetTester tester, [int n = 8]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<ProviderContainer> open(WidgetTester tester, GameState state, {Size size = const Size(390, 800)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c, child: const MaterialApp(home: GameScreen(), debugShowCheckedModeBanner: false)));
    await frames(tester);
    // The game's first hint of the eras lies over the panel with large text: read it away, as a player does.
    if (find.text('Understood').evaluate().isNotEmpty) {
      await tester.tap(find.text('Understood').first);
      await frames(tester, 4);
    }
    addTearDown(() async => tester.pumpWidget(const SizedBox()));
    return c;
  }

  GameState start() => cityWorld(units: [architect(13, 8, id: 'a')]);

  Future<void> select(WidgetTester tester, ProviderContainer c, String id) async {
    c.read(gameControllerProvider).selectUnit(id);
    await frames(tester);
  }

  void tapMap(WidgetTester tester, Position p) =>
      tester.widget<GameMap3D>(find.byType(GameMap3D)).planInput!.onTap(p);

  Future<void> press(WidgetTester tester, String key) async {
    // A brush further along the row is built only once it is scrolled to.
    if (key.startsWith('brush-') && find.byKey(ValueKey(key)).evaluate().isEmpty) {
      tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('blueprintBrushes')), matching: find.byType(Scrollable))).position.jumpTo(0);
      await tester.pump();
      await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 120,
          scrollable: find.descendant(of: find.byKey(const ValueKey('blueprintBrushes')), matching: find.byType(Scrollable)));
    }
    await tester.ensureVisible(find.byKey(ValueKey(key)).first);
    await tester.tap(find.byKey(ValueKey(key)).first);
    await frames(tester, 4);
  }

  Future<void> draw(WidgetTester tester) async {
    await press(tester, 'openBlueprint');
    await press(tester, 'brush-wall');
    for (final p in walls) {
      tapMap(tester, p);
    }
    await frames(tester, 3);
    await press(tester, 'blueprintKeepRow');
    await press(tester, 'brush-defensiveTower');
    tapMap(tester, towerAt);
    await frames(tester, 3);
  }

  testWidgets('draw walls and a tower, reorder, undo, Done: the architect begins', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    expect(find.text('Architect 1'), findsOneWidget);
    await draw(tester);
    final blueprints = c.read(blueprintProvider);
    expect(blueprints.stepsOf('a'), hasLength(2));
    expect(c.read(gameStateProvider).buildings.where((b) => b.type == BuildingType.wall), isEmpty,
        reason: 'nothing is built while drawing');

    // The tower first, then taken back.
    await press(tester, 'step-${blueprints.stepsOf('a')[1].id}');
    await press(tester, 'stepEarlier');
    expect(blueprints.stepsOf('a').first.type, BuildingType.defensiveTower);
    await press(tester, 'blueprintUndo');
    expect(blueprints.stepsOf('a').first.type, BuildingType.wall);

    await press(tester, 'blueprintDone');
    expect(find.byKey(const ValueKey('blueprintDock')), findsNothing);
    expect(find.byKey(const ValueKey('blueprintCard')), findsOneWidget);
    expect(c.read(gameStateProvider).buildings.where((b) => b.type == BuildingType.wall), isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a saved game brings its blueprint back and goes on with it', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    await draw(tester);
    await press(tester, 'blueprintDone');
    final saved = c.read(blueprintProvider).toJson();
    await tester.runAsync(() => SaveGameService.saveGame(c.read(gameStateProvider), name: 'bp'));
    await tester.pumpWidget(const SizedBox());

    final key = (await tester.runAsync(() => SaveGameService.getSaveList()))!.single['key'] as String;
    final loaded = (await tester.runAsync(() => SaveGameService.loadGame(key)))!;
    // As from the start screen: the game is loaded before the screen opens.
    final c2 = await open(tester, loaded);
    expect(c2.read(blueprintProvider).toJson(), saved);
    final before = c2.read(gameStateProvider).buildings.where((b) => b.type == BuildingType.wall).length;
    await tester.runAsync(() => c2.read(gameControllerProvider).endTurnAsync());
    await frames(tester, 20);
    expect(c2.read(gameStateProvider).buildings.where((b) => b.type == BuildingType.wall).length, greaterThan(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets('loading in the running game replaces the blueprints; a game without any clears them', (tester) async {
    final c = await open(tester, start());
    await tester.runAsync(() => SaveGameService.saveGame(c.read(gameStateProvider), name: 'none'));
    await select(tester, c, 'a');
    await draw(tester);
    await press(tester, 'blueprintDone');
    expect(c.read(blueprintProvider).has('a'), isTrue);
    final key = (await tester.runAsync(() => SaveGameService.getSaveList()))!.single['key'] as String;
    final loaded = (await tester.runAsync(() => SaveGameService.loadGame(key)))!;
    c.read(gameStateProvider.notifier).loadGameState(loaded);
    await frames(tester);
    expect(c.read(blueprintProvider).plans, isEmpty);
  });

  testWidgets('"Stop all" shows on the card and is taken back there', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    await draw(tester);
    await press(tester, 'blueprintDone');
    final hub = c.read(autopilotHubProvider);
    hub.update(hub.settings.withPaused(true));
    await frames(tester);
    expect(find.textContaining('Stop all'), findsOneWidget);
    await press(tester, 'blueprintResumeAll');
    expect(hub.settings.paused, isFalse);
  });

  testWidgets('"Send to… and build" of an architect is the first step', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    await draw(tester);
    await press(tester, 'blueprintDone');
    c.read(travelPickProvider.notifier).state = 'a';
    await frames(tester, 3);
    tester.widget<GameMap3D>(find.byType(GameMap3D)).onTileTap(const Position(x: 6, y: 10));
    await frames(tester);
    await press(tester, 'sendBuild:defensiveTower');
    await press(tester, 'sendBuildGo');
    final steps = c.read(blueprintProvider).stepsOf('a');
    expect(steps.first.tiles.single, const Position(x: 6, y: 10));
    expect(c.read(autoHarvestProvider).hasOrder('a'), isFalse, reason: 'no second order beside the blueprint');
  });

  testWidgets('the city plan leaves the drawn architect and tiles alone; its job can be taken over', (tester) async {
    final c = await open(tester, start());
    final state = c.read(gameStateProvider);
    final cityId = state.buildings.firstWhere((b) => b.type == BuildingType.cityCenter && b.ownerID == me).id;
    final city = c.read(architectAutopilotProvider);
    city.add(cityId, BuildingType.defensiveTower, site: const Position(x: 10, y: 6));
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    tapMap(tester, const Position(x: 10, y: 6));
    await frames(tester, 3);
    await press(tester, 'blueprintTakeOver');
    expect(c.read(blueprintProvider).stepsOf('a').single.tiles.single, const Position(x: 10, y: 6));
    expect(city.jobsOf(cityId), isEmpty);
    await press(tester, 'blueprintUndo');
    expect(c.read(blueprintProvider).stepsOf('a'), isEmpty);
    expect(city.jobsOf(cityId), hasLength(1));
  });

  testWidgets('a lost architect asks for a decision', (tester) async {
    final c = await open(tester, cityWorld(units: [architect(13, 8, id: 'a'), architect(2, 2, id: 'b')]));
    await select(tester, c, 'a');
    await draw(tester);
    await press(tester, 'blueprintDone');
    c.read(gameControllerProvider).clearSelection();
    final s = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).loadGameState(s.copyWith(units: [for (final u in s.units) if (u.id != 'a') u]));
    await frames(tester);
    expect(find.byKey(const ValueKey('orphanCard')), findsOneWidget);
    await press(tester, 'orphanCard');
    await press(tester, 'orphanDiscard');
    expect(find.byKey(const ValueKey('blueprintConfirm')), findsOneWidget, reason: 'asks first');
    await tester.tap(find.text('Cancel').last);
    await frames(tester);
    expect(c.read(blueprintProvider).orphansOf(me), hasLength(1));
    await press(tester, 'orphanGive-b');
    expect(c.read(blueprintProvider).has('b'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a narrow phone with large text holds the mode and the card', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // The bar at the bottom ("Diplomacy") overflows at this size already without blueprints: not looked at here.
    final onError = FlutterError.onError!;
    FlutterError.onError = (details) {
      if (!details.toString().contains('hud_nav.dart')) onError(details);
    };
    addTearDown(() => FlutterError.onError = onError);
    final c = await open(tester, start(), size: const Size(360, 740));
    await select(tester, c, 'a');
    await draw(tester);
    expect(tester.takeException(), isNull);
    await press(tester, 'step-${c.read(blueprintProvider).stepsOf('a').first.id}');
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('blueprintBrushes')), findsNothing, reason: 'the step takes the brushes\' place');
    expect(find.byKey(const ValueKey('stepRemove')).hitTestable(), findsOneWidget);
    await press(tester, 'step-${c.read(blueprintProvider).stepsOf('a').first.id}');
    await press(tester, 'brush-wall');
    await press(tester, 'mode-ring');
    expect(tester.takeException(), isNull);
    await press(tester, 'blueprintDone');
    expect(tester.takeException(), isNull);
  });
}
