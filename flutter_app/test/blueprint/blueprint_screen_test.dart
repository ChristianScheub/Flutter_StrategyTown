// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/architect_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/blueprint/blueprint_runner.dart';
import 'package:flutter_city_frontend/services/rally/rally_provider.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/ui3d/plan/wall_plan.dart';
import 'package:flutter_city_frontend/ui3d/plan/wall_plan_draft.dart';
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
        container: c,
        // (over a first page, as in the app: there is somewhere to go back to)
        child: MaterialApp(
            initialRoute: '/game',
            routes: {'/': (_) => const SizedBox(), '/game': (_) => const GameScreen()},
            debugShowCheckedModeBanner: false)));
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
    // The tools are behind the narrow bar while the map is used.
    final behind = key.startsWith('brush-') || key.startsWith('step') || key.startsWith('mode-') || key == 'blueprintKeepRow';
    if (behind && find.byKey(const ValueKey('blueprintExpand')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const ValueKey('blueprintExpand')));
      await frames(tester, 3);
    }
    // A brush further along the row is built only once it is scrolled to.
    if (key.startsWith('brush-') && find.byKey(ValueKey(key)).evaluate().isEmpty) {
      // (on a phone held sideways the brushes are in the panel's scrolling part)
      await tester.ensureVisible(find.byKey(const ValueKey('blueprintBrushes')));
      await tester.pump();
      tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('blueprintBrushes')), matching: find.byType(Scrollable))).position.jumpTo(0);
      await tester.pump();
      await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 120,
          scrollable: find.descendant(of: find.byKey(const ValueKey('blueprintBrushes')), matching: find.byType(Scrollable)));
    }
    // Scrolled only when needed: scrolling a fitting button to the top would put it under the panel's fixed head.
    if (find.byKey(ValueKey(key)).hitTestable().evaluate().isEmpty) await tester.ensureVisible(find.byKey(ValueKey(key)).first);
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

  group('two architects', () {
    const free = Position(x: 13, y: 12);
    const planned = 'Architect 1 has already planned this tile.';

    Future<ProviderContainer> second(WidgetTester tester, {Size size = const Size(390, 844)}) async {
      final c = await open(tester, cityWorld(units: [architect(13, 8, id: 'a'), architect(14, 8, id: 'b')]), size: size);
      final a = c.read(blueprintProvider);
      a.numberOf(c.read(gameStateProvider).units.firstWhere((u) => u.id == 'a'));
      a.add('a', BuildingType.wall, walls);
      a.add('a', BuildingType.defensiveTower, [towerAt]);
      await select(tester, c, 'b');
      await press(tester, 'openBlueprint');
      return c;
    }

    WallPlanView view(WidgetTester tester) => tester.widget<GameMap3D>(find.byType(GameMap3D)).wallPlan!.value!;

    Future<void> gone(WidgetTester tester) async {
      tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).removeCurrentSnackBar();
      await frames(tester, 2);
    }

    Future<void> tap(WidgetTester tester, Position p) async {
      tapMap(tester, p);
      await frames(tester, 3);
    }

    testWidgets('the other plan is shown as its own, a tap on it says whose it is and takes nothing', (tester) async {
      final c = await second(tester);
      expect(view(tester).others, {for (final t in [...walls, towerAt]) t: 'A1'});
      expect(view(tester).cityJobs, unorderedEquals([for (final t in walls) (BuildingType.wall, t), (BuildingType.defensiveTower, towerAt)]));

      await press(tester, 'brush-wall');
      await tap(tester, walls.first);
      expect(find.text(planned), findsOneWidget);
      expect(view(tester).labels![walls.first], isNull);
      expect(view(tester).tiles, isEmpty);
      expect(tester.widget<ButtonStyleButton>(find.byKey(const ValueKey('blueprintUndo'))).onPressed, isNull,
          reason: 'a refused tap is nothing to undo');
      await gone(tester);

      await tap(tester, free);
      expect(view(tester).labels![free], '1');
      await press(tester, 'blueprintDone');
      expect(c.read(blueprintProvider).planOf('b')?.steps.expand((s) => s.tiles) ?? [free], [free]);
    });

    testWidgets('a tile the other plan holds without building there now is still taken', (tester) async {
      final c = await second(tester);
      // A dam's tile that a drought left dry: nothing to build there for now.
      c.read(blueprintProvider).add('a', BuildingType.dam, [free]);
      await press(tester, 'brush-wall');
      await tap(tester, free);
      expect(find.text(planned), findsOneWidget);
      expect(view(tester).others[free], 'A1');
      expect(view(tester).labels![free], isNull);
    });

    testWidgets('a building brush and a tap without a brush say it too', (tester) async {
      final c = await second(tester);
      await tap(tester, walls.first);
      expect(find.text(planned), findsOneWidget);
      await gone(tester);
      await press(tester, 'brush-defensiveTower');
      await tap(tester, towerAt);
      expect(find.text(planned), findsOneWidget);
      expect(c.read(blueprintProvider).stepsOf('b'), isEmpty);
    });

    testWidgets('a drawn line runs through, counts and labels only the free tiles', (tester) async {
      await second(tester);
      await press(tester, 'brush-wall');
      await press(tester, 'mode-line');
      await tap(tester, walls.first);
      await tap(tester, free);
      expect(view(tester).labels!.keys, [free]);
      expect(find.textContaining('1 wall'), findsOneWidget);
      // No gate is made of another plan's tile.
      await press(tester, 'mode-gate');
      await tap(tester, walls[1]);
      expect(find.text(planned), findsOneWidget);
      expect(view(tester).tiles.where((t) => t.spot == PlanSpot.gate), isEmpty);
    });

    testWidgets('an orphaned plan keeps its number', (tester) async {
      final c = await open(tester, cityWorld(units: [architect(13, 8, id: 'a'), architect(14, 8, id: 'b')]));
      final runner = c.read(blueprintProvider);
      runner.numberOf(c.read(gameStateProvider).units.firstWhere((u) => u.id == 'a'));
      runner.add('a', BuildingType.wall, walls);
      final state = c.read(gameStateProvider);
      c.read(gameStateProvider.notifier).updateState(state.copyWith(units: [for (final u in state.units) if (u.id != 'a') u]));
      await frames(tester);
      await select(tester, c, 'b');
      await press(tester, 'openBlueprint');
      expect(runner.orphansOf(me), isNotEmpty);
      expect(view(tester).others, {for (final t in walls) t: 'A1'});
      // (the news that an architect is gone is still up)
      tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
      await frames(tester, 4);
      await tap(tester, walls.first);
      expect(find.text(planned), findsOneWidget);
    });

    testWidgets('tiles of an own step can still be changed, and another step is named', (tester) async {
      final c = await second(tester);
      await press(tester, 'brush-wall');
      // (the way of drawing is the one last used, in the whole session)
      await press(tester, 'mode-tap');
      await tap(tester, free);
      await press(tester, 'blueprintKeepRow');
      await press(tester, 'brush-wall');
      await tap(tester, free);
      expect(find.text('Another step is planned there.'), findsOneWidget);
      expect(view(tester).labels![free], '1');
      await gone(tester);
      await press(tester, 'blueprintKeepRow');
      await press(tester, 'step-${c.read(blueprintProvider).stepsOf('b').single.id}');
      await press(tester, 'stepMove');
      await tap(tester, free);
      expect(find.text('Another step is planned there.'), findsNothing);
      expect(view(tester).labels![free], isNull);
    });
  });

  testWidgets('a tower that cannot be built names the reason of the rule: message, card and step', (tester) async {
    const far = Position(x: 20, y: 3);
    const why = 'it must touch land of your city, tower or fortress';
    final c = await open(tester, start(), size: const Size(844, 390));
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    await press(tester, 'brush-defensiveTower');
    tapMap(tester, far);
    await frames(tester, 3);
    expect(find.text('Defensive Tower planned. Not buildable there yet: $why.'), findsOneWidget);
    final id = c.read(blueprintProvider).stepsOf('a').single.id;
    // (sideways the steps take the brushes' place)
    await press(tester, 'blueprintExpand');
    await press(tester, 'blueprintToggle');
    await press(tester, 'step-$id');
    final status = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.byKey(const ValueKey('blueprintStepStatus')), matching: find.byType(RichText)));
    expect(status.text.toPlainText(), 'Waits, cannot be built here: $why');
    expect(status.didExceedMaxLines, isFalse);
    await press(tester, 'blueprintDone');
    expect(find.text('Waits, cannot be built here: $why'), findsOneWidget, reason: 'the card says it too');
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

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await frames(tester);
  }

  testWidgets('Back in the blueprint mode builds nothing: it leaves as the "X" does', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    final buildings = c.read(gameStateProvider).buildings.length;

    // Nothing drawn: the mode just closes.
    await press(tester, 'openBlueprint');
    expect(c.read(blueprintProvider).editing, 'a');
    await back(tester);
    expect(c.read(blueprintProvider).editing, isNull);
    expect(find.text('Back to the main menu?'), findsNothing);

    await draw(tester);
    await back(tester);
    expect(find.byKey(const ValueKey('blueprintConfirm')), findsOneWidget, reason: 'asks before the drawing is thrown away');
    await back(tester);
    expect(c.read(blueprintProvider).editing, 'a', reason: 'back in the question keeps drawing');
    expect(c.read(blueprintProvider).stepsOf('a'), hasLength(2));

    await back(tester);
    await tester.tap(find.text('Discard changes').last);
    await frames(tester);
    expect(c.read(blueprintProvider).editing, isNull);
    expect(c.read(blueprintProvider).stepsOf('a'), isEmpty);
    expect(c.read(gameStateProvider).buildings.length, buildings, reason: 'nothing was built');
    expect(find.byType(GameScreen), findsOneWidget);
  });

  testWidgets('Back while a round is running does nothing', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    c.read(turnRunningProvider.notifier).state = true;
    await back(tester);
    expect(c.read(selectionProvider).unitId, 'a');
    expect(find.text('Back to the main menu?'), findsNothing);
    c.read(turnRunningProvider.notifier).state = false;
    await frames(tester);
  });

  testWidgets('a lost architect asks for a decision', (tester) async {
    final c = await open(tester, cityWorld(units: [architect(13, 8, id: 'a'), architect(2, 2, id: 'b')]));
    await select(tester, c, 'a');
    await draw(tester);
    await press(tester, 'blueprintDone');
    c.read(gameControllerProvider).clearSelection();
    final s = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).updateState(s.copyWith(units: [for (final u in s.units) if (u.id != 'a') u]));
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

  List<String> rows(ProviderContainer c, String id) => [
        for (final s in c.read(blueprintProvider).stepsOf(id))
          '${s.type.name} ${s.tiles.map((t) => '${t.x},${t.y}').join(' ')}'
      ];

  int wallCount(ProviderContainer c) =>
      c.read(gameStateProvider).buildings.where((b) => b.type == BuildingType.wall).length;

  Future<void> endTurns(WidgetTester tester, ProviderContainer c, int n) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => c.read(gameControllerProvider).endTurnAsync());
      await frames(tester, 6);
    }
  }

  testWidgets('a new game started from the start screen begins without the old blueprints', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    await draw(tester);
    await press(tester, 'blueprintDone');
    await tester.pumpWidget(const SizedBox());
    // As the start screen does: the game enters while no game screen is there.
    c.read(gameStateProvider.notifier).loadGameState(start().copyWith(units: [architect(13, 8, id: 'other')]));
    await tester.pumpWidget(UncontrolledProviderScope(
        container: c, child: const MaterialApp(home: GameScreen(), debugShowCheckedModeBanner: false)));
    await frames(tester);
    await endTurns(tester, c, 1);
    final blueprints = c.read(blueprintProvider);
    expect(blueprints.plans, isEmpty);
    expect(blueprints.orphansOf(me), isEmpty);
  });

  testWidgets('a load while a row is being drawn does not carry it over', (tester) async {
    final c = await open(tester, start());
    await tester.runAsync(() => SaveGameService.saveGame(c.read(gameStateProvider), name: 'clean'));
    final key = (await tester.runAsync(() => SaveGameService.getSaveList()))!.single['key'] as String;
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    await press(tester, 'brush-wall');
    for (final p in walls) {
      tapMap(tester, p);
    }
    await frames(tester, 3);
    final loaded = (await tester.runAsync(() => SaveGameService.loadGame(key)))!;
    c.read(gameStateProvider.notifier).loadGameState(loaded);
    await frames(tester);
    expect(c.read(blueprintProvider).plans, isEmpty);
    expect(wallCount(c), 0);
    expect(find.byKey(const ValueKey('blueprintDock')), findsNothing);
  });

  testWidgets('a row changed and left by another selection replaces the step', (tester) async {
    final c = await open(tester, start());
    final hub = c.read(autopilotHubProvider);
    hub.update(hub.settings.withPaused(true)); // nothing is built meanwhile
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    await press(tester, 'brush-wall');
    for (final p in walls) {
      tapMap(tester, p);
    }
    await frames(tester, 3);
    await press(tester, 'blueprintKeepRow');
    await press(tester, 'step-${c.read(blueprintProvider).stepsOf('a').single.id}');
    await press(tester, 'stepMove');
    tapMap(tester, walls.last);
    await frames(tester, 3);
    c.read(gameControllerProvider).clearSelection();
    await frames(tester);
    expect(rows(c, 'a'), ['wall 13,9 13,10']);
  });

  testWidgets('redrawing a row keeps the tiles that are only taken for now', (tester) async {
    final c = await open(tester, start());
    final hub = c.read(autopilotHubProvider);
    hub.update(hub.settings.withPaused(true));
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    await press(tester, 'brush-wall');
    for (final p in walls) {
      tapMap(tester, p);
    }
    await frames(tester, 3);
    await press(tester, 'blueprintKeepRow');
    final s = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).updateState(
        s.copyWith(buildings: [...s.buildings, Building.create(BuildingType.farm, walls[1], ownerID: me)]));
    await frames(tester);
    await press(tester, 'step-${c.read(blueprintProvider).stepsOf('a').single.id}');
    await press(tester, 'stepMove');
    await press(tester, 'blueprintKeepRow');
    expect(rows(c, 'a'), ['wall 13,9 13,10 13,11']);
  });

  testWidgets('the wall brush never drafts a ring by itself, and Undo takes a ring back', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    await press(tester, 'brush-defensiveTower');
    tapMap(tester, towerAt);
    await frames(tester, 3);
    await press(tester, 'brush-wall');
    await press(tester, 'mode-ring');
    await press(tester, 'blueprintUndo');
    expect(find.byKey(const ValueKey('radius-1')), findsNothing, reason: 'the ring is gone');
    expect(c.read(blueprintProvider).stepsOf('a'), hasLength(1), reason: 'the tower stays');
    await press(tester, 'mode-ring');
    await press(tester, 'blueprintUndo');
    await press(tester, 'blueprintKeepRow');
    await press(tester, 'brush-wall');
    expect(find.byKey(const ValueKey('radius-1')), findsNothing);
    await press(tester, 'blueprintKeepRow');
    expect(c.read(blueprintProvider).stepsOf('a'), hasLength(1));
  });

  testWidgets('a save and the background keep the row being drawn', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    await press(tester, 'brush-wall');
    for (final p in walls) {
      tapMap(tester, p);
    }
    await frames(tester, 3);
    await tester.runAsync(() => SaveGameService.saveGame(c.read(gameStateProvider), name: 'mid'));
    await frames(tester);
    final key = (await tester.runAsync(() => SaveGameService.getSaveList()))!.single['key'] as String;
    final prefs = await tester.runAsync(SharedPreferences.getInstance);
    expect(prefs!.getString('auto_blueprint_$key'), contains('wall'));
    // The brushes are back: no half-alive wall brush.
    expect(find.byKey(const ValueKey('blueprintBrushes')), findsOneWidget);

    await press(tester, 'brush-wall');
    tapMap(tester, const Position(x: 13, y: 12));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await frames(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await frames(tester);
    expect(find.byKey(const ValueKey('blueprintBrushes')), findsOneWidget);
    expect(c.read(blueprintProvider).stepsOf('a'), hasLength(2));
  });

  testWidgets('the autopilot trip of an architect ends when a blueprint is drawn for him', (tester) async {
    final c = await open(tester, start().copyWith());
    expect(c.read(autoHarvestProvider).assignBuild('a', towerAt, BuildingType.defensiveTower), isTrue);
    await frames(tester);
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    await press(tester, 'brush-wall');
    for (final p in walls) {
      tapMap(tester, p);
    }
    await frames(tester, 3);
    await press(tester, 'blueprintDone');
    expect(c.read(autoHarvestProvider).hasOrder('a'), isFalse);
    await endTurns(tester, c, 6);
    expect(wallCount(c), 3);
  });

  testWidgets('a new architect on the way to a rally point takes the blueprint instead', (tester) async {
    final c = await open(tester, start());
    final harvest = c.read(autoHarvestProvider);
    expect(harvest.sendToRally('a', const Position(x: 6, y: 6), 'city'), isNull);
    await frames(tester);
    expect(harvest.onRally('a'), isTrue);
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    await press(tester, 'brush-wall');
    for (final p in walls) {
      tapMap(tester, p);
    }
    await frames(tester, 3);
    await press(tester, 'blueprintDone');
    expect(harvest.onRally('a'), isFalse);
    await endTurns(tester, c, 8);
    expect(wallCount(c), 3);
  });

  testWidgets('a trip of the player ends without pausing the blueprint', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    await press(tester, 'brush-wall');
    for (final p in walls) {
      tapMap(tester, p);
    }
    await frames(tester, 3);
    await press(tester, 'blueprintDone');
    c.read(autoHarvestProvider).setTravel('a', const Position(x: 13, y: 5));
    await endTurns(tester, c, 8);
    expect(c.read(autoHarvestProvider).hasOrder('a'), isFalse, reason: 'arrived');
    expect(c.read(blueprintProvider).planOf('a')?.paused ?? false, isFalse);
    expect(wallCount(c), 3);
  });

  for (final (label, size) in [('upright', const Size(390, 800)), ('sideways', const Size(800, 330))]) {
    testWidgets('placing leaves the map free: only a narrow bar stands on it ($label)', (tester) async {
      final c = await open(tester, start(), size: size);
      final hub = c.read(autopilotHubProvider);
      hub.update(hub.settings.withPaused(true)); // nothing is built meanwhile
      await select(tester, c, 'a');
      await press(tester, 'openBlueprint');
      expect(tester.takeException(), isNull);
      await press(tester, 'brush-wall');
      tapMap(tester, walls.first);
      await frames(tester, 4);
      var bar = tester.getRect(find.byKey(const ValueKey('blueprintBar')));
      expect(bar.height, lessThanOrEqualTo(60));
      expect(find.byKey(const ValueKey('blueprintDock')), findsNothing);
      await press(tester, 'blueprintKeepRow');
      await press(tester, 'brush-defensiveTower');
      bar = tester.getRect(find.byKey(const ValueKey('blueprintBar')));
      expect(bar.height, lessThanOrEqualTo(60), reason: 'a building brush frees the map at once');
      tapMap(tester, towerAt);
      await frames(tester, 3);
      await press(tester, 'blueprintDone');
      expect(c.read(blueprintProvider).stepsOf('a'), hasLength(2));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a phone held sideways: the mode, the running and the orphaned blueprint stay flat', (tester) async {
    final c = await open(tester, cityWorld(units: [architect(13, 8, id: 'a'), architect(2, 2, id: 'b')]),
        size: const Size(800, 330));
    final hub = c.read(autopilotHubProvider);
    hub.update(hub.settings.withPaused(true)); // nothing is built meanwhile
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    double height(String key) => tester.getRect(find.byKey(ValueKey(key))).height;
    expect(height('blueprintDock'), lessThanOrEqualTo(66), reason: 'one row of brushes');
    await press(tester, 'brush-wall');
    await press(tester, 'mode-ring');
    // (two rows; the test font is far wider than a real one, so the distances wrap once more here)
    expect(height('blueprintDock'), lessThanOrEqualTo(160), reason: 'tools and the distances');
    for (final key in ['mode-tap', 'mode-ring', 'mode-gate', 'blueprintKeepRow', 'blueprintAbort', 'blueprintDone']) {
      expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget, reason: key);
    }
    expect(find.byKey(const ValueKey('radius-4')).hitTestable(), findsOneWidget);
    await press(tester, 'blueprintKeepRow');
    await press(tester, 'blueprintToggle');
    await press(tester, 'step-${c.read(blueprintProvider).stepsOf('a').first.id}');
    expect(height('blueprintDock'), lessThanOrEqualTo(66), reason: 'a step and its actions');
    for (final key in ['stepEarlier', 'stepLater', 'stepMove', 'stepRemove', 'blueprintDone']) {
      expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget, reason: key);
    }
    await press(tester, 'blueprintDone');
    expect(height('blueprintCard'), lessThanOrEqualTo(66));
    for (final key in ['blueprintResumeAll', 'blueprintEdit', 'blueprintClear']) {
      expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget, reason: key);
    }
    c.read(gameControllerProvider).clearSelection();
    final s = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).updateState(s.copyWith(units: [for (final u in s.units) if (u.id != 'a') u]));
    await frames(tester);
    await press(tester, 'orphanCard');
    for (final key in ['orphanGive-b', 'orphanKeep', 'orphanDiscard']) {
      expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget, reason: key);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a blueprint drawn right after a load ends the saved trip of its architect', (tester) async {
    final c = await open(tester, start());
    expect(c.read(autoHarvestProvider).sendToRally('a', const Position(x: 6, y: 6), 'city'), isNull);
    await frames(tester);
    await tester.runAsync(() => SaveGameService.saveGame(c.read(gameStateProvider), name: 'trip'));
    await tester.pumpWidget(const SizedBox());
    final key = (await tester.runAsync(() => SaveGameService.getSaveList()))!.single['key'] as String;
    final c2 = await open(tester, (await tester.runAsync<GameState?>(() => SaveGameService.loadGame(key)))!);
    await select(tester, c2, 'a');
    await draw(tester);
    await press(tester, 'blueprintDone');
    await endTurns(tester, c2, 1);
    expect(c2.read(autoHarvestProvider).onRally('a'), isFalse);
  });

  testWidgets('a kept blueprint keeps the new architect from the rally point', (tester) async {
    final c = await open(tester, cityWorld(units: [architect(13, 8, id: 'a')]));
    await select(tester, c, 'a');
    await draw(tester);
    await press(tester, 'blueprintDone');
    c.read(gameControllerProvider).clearSelection();
    final blueprints = c.read(blueprintProvider);
    final s = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).updateState(s.copyWith(units: const []));
    await frames(tester);
    blueprints.keepForNext(blueprints.orphansOf(me).single);
    final now = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).updateState(now.copyWith(units: [architect(12, 8, id: 'new')]));
    await frames(tester);
    expect(blueprints.has('new'), isTrue);
    expect(c.read(rallyProvider).ownAutopilot!(c.read(gameStateProvider).units.single), isTrue);
  });

  testWidgets('Undo while a step waits for its new tile only calls the move off', (tester) async {
    final c = await open(tester, start());
    final hub = c.read(autopilotHubProvider);
    hub.update(hub.settings.withPaused(true));
    await select(tester, c, 'a');
    await draw(tester);
    await press(tester, 'step-${c.read(blueprintProvider).stepsOf('a').last.id}');
    await press(tester, 'stepMove');
    await press(tester, 'blueprintUndo');
    expect(c.read(blueprintProvider).stepsOf('a'), hasLength(2));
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

  testWidgets('X leaves without building: at once when nothing changed, else it asks and takes all back', (tester) async {
    final c = await open(tester, start());
    final state = c.read(gameStateProvider);
    final cityId = state.buildings.firstWhere((b) => b.type == BuildingType.cityCenter && b.ownerID == me).id;
    final city = c.read(architectAutopilotProvider);
    city.add(cityId, BuildingType.defensiveTower, site: const Position(x: 10, y: 6));
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    await press(tester, 'blueprintAbort');
    expect(find.byKey(const ValueKey('blueprintConfirm')), findsNothing);
    expect(find.byKey(const ValueKey('blueprintDock')), findsNothing);

    await press(tester, 'openBlueprint');
    tapMap(tester, const Position(x: 10, y: 6));
    await frames(tester, 3);
    await press(tester, 'blueprintTakeOver');
    await press(tester, 'brush-wall');
    tapMap(tester, walls.first);
    await frames(tester, 3);
    await press(tester, 'blueprintExpand');
    await press(tester, 'blueprintAbort');
    await tester.tap(find.text('Keep editing'));
    await frames(tester);
    expect(find.byKey(const ValueKey('blueprintDock')), findsOneWidget);
    await press(tester, 'blueprintAbort');
    expect(find.text('What already stands stays.'), findsOneWidget);
    await press(tester, 'blueprintConfirm');
    expect(find.byKey(const ValueKey('blueprintDock')), findsNothing);
    expect(c.read(blueprintProvider).stepsOf('a'), isEmpty);
    expect(city.jobsOf(cityId), hasLength(1), reason: 'the taken over job is back in the city plan');
    expect(c.read(gameStateProvider).buildings.length, state.buildings.length, reason: 'nothing was built');
    expect(tester.takeException(), isNull);
  });

  testWidgets('X keeps the blueprint as it was when the mode was opened, paused or not', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    await draw(tester);
    await press(tester, 'blueprintDone');
    final blueprints = c.read(blueprintProvider)..setPaused('a', true);
    await frames(tester);
    final before = rows(c, 'a');
    await press(tester, 'blueprintEdit');
    await press(tester, 'step-${blueprints.stepsOf('a').first.id}');
    await press(tester, 'stepRemove');
    await press(tester, 'blueprintAbort');
    await press(tester, 'blueprintConfirm');
    expect(rows(c, 'a'), before);
    expect(blueprints.planOf('a')!.paused, isTrue);
  });

  testWidgets('building that starts without "Start building" is announced', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    await draw(tester);
    c.read(gameControllerProvider).clearSelection();
    await frames(tester);
    expect(find.textContaining('Architect 1 starts the blueprint'), findsOneWidget);
    expect(wallCount(c), greaterThan(0));
  });

  testWidgets('"Start building" itself says no such thing', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    await draw(tester);
    await press(tester, 'blueprintDone');
    expect(find.textContaining('starts the blueprint'), findsNothing);
  });

  for (final (size, scale) in [(const Size(800, 330), 1.3), (const Size(844, 390), 1.0), (const Size(360, 640), 1.3)]) {
    testWidgets('brush names are never cut at ${size.width}x${size.height}, text $scale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      SharedPreferences.setMockInitialValues({'setting_era_coach_seen': true, 'victory_coach_seen': true});
      final c = await open(tester, start(), size: size);
      await select(tester, c, 'a');
      await press(tester, 'openBlueprint');
      final name = find.descendant(
          of: find.byKey(const ValueKey('brush-defensiveTower')), matching: find.byType(RichText));
      if (name.evaluate().isEmpty) {
        await tester.scrollUntilVisible(find.byKey(const ValueKey('brush-defensiveTower')), 120,
            scrollable:
                find.descendant(of: find.byKey(const ValueKey('blueprintBrushes')), matching: find.byType(Scrollable)));
      }
      final paragraph = tester.renderObject<RenderParagraph>(name.first);
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(paragraph.text.style!.fontSize, greaterThanOrEqualTo(12));
    });
  }

  for (final (size, scale) in [(const Size(800, 330), 1.3), (const Size(844, 390), 1.0)]) {
    testWidgets('sideways with nine architects keeping and discarding stay in reach (${size.width}, $scale)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      SharedPreferences.setMockInitialValues({'setting_era_coach_seen': true, 'victory_coach_seen': true});
      final c = await open(
          tester,
          cityWorld(units: [
            architect(13, 8, id: 'a'),
            for (var i = 0; i < 9; i++) architect(2 + i, 2, id: 'b$i'),
          ]),
          size: size);
      final hub = c.read(autopilotHubProvider);
      hub.update(hub.settings.withPaused(true));
      final blueprints = c.read(blueprintProvider)..add('a', BuildingType.defensiveTower, [towerAt]);
      expect(blueprints.has('a'), isTrue);
      final s = c.read(gameStateProvider);
      c.read(gameStateProvider.notifier).updateState(s.copyWith(units: [for (final u in s.units) if (u.id != 'a') u]));
      await frames(tester);
      await press(tester, 'orphanCard');
      await frames(tester);
      for (final key in ['orphanKeep', 'orphanDiscard']) {
        expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget, reason: key);
      }
      expect(find.byKey(const ValueKey('orphanMoreBelow')), findsOneWidget);
      await tester.drag(find.byKey(const ValueKey('orphanArchitects')), const Offset(0, -600));
      await frames(tester);
      expect(find.byKey(const ValueKey('orphanGive-b8')).hitTestable(), findsOneWidget);
      expect(find.byKey(const ValueKey('orphanMoreBelow')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a row only opened by "Change" is no change: Close, and X asks nothing', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    await draw(tester);
    await press(tester, 'blueprintDone');
    final blueprints = c.read(blueprintProvider)..setPaused('a', true);
    await frames(tester);
    final before = rows(c, 'a');
    final wall = blueprints.stepsOf('a').firstWhere((s) => s.type == BuildingType.wall);
    for (final leave in ['blueprintKeepRow', 'blueprintAbort']) {
      await press(tester, 'blueprintEdit');
      await press(tester, 'step-${wall.id}');
      await press(tester, 'stepMove');
      expect(find.text('Close'), findsOneWidget);
      if (leave == 'blueprintKeepRow') await press(tester, leave);
      await press(tester, 'blueprintAbort');
      expect(find.byKey(const ValueKey('blueprintConfirm')), findsNothing, reason: leave);
      expect(rows(c, 'a'), before);
    }
  });

  testWidgets('the switch button is short only where the title would shrink', (tester) async {
    Future<void> check(Size size, double scale, String label) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      SharedPreferences.setMockInitialValues({'setting_era_coach_seen': true, 'victory_coach_seen': true});
      final c = await open(tester, cityWorld(units: [architect(13, 8, id: 'a'), architect(2, 2, id: 'b')]), size: size);
      await select(tester, c, 'a');
      await press(tester, 'openBlueprint');
      expect(find.descendant(of: find.byKey(const ValueKey('blueprintSwitch')), matching: find.text(label)), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }

    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await check(const Size(600, 800), 1, 'Switch to A2');
    await check(const Size(360, 740), 1.3, 'A2');
  });

  testWidgets('X puts a taken over city job back at its place and leaves a rally order alone', (tester) async {
    final c = await open(tester, start());
    final state = c.read(gameStateProvider);
    final cityId = state.buildings.firstWhere((b) => b.type == BuildingType.cityCenter && b.ownerID == me).id;
    final city = c.read(architectAutopilotProvider);
    city.add(cityId, BuildingType.defensiveTower, site: const Position(x: 10, y: 6));
    city.add(cityId, BuildingType.farm);
    final jobs = [for (final j in city.jobsOf(cityId)) (j.id, j.type, j.site)];
    expect(c.read(autoHarvestProvider).sendToRally('a', const Position(x: 6, y: 6), 'city'), isNull);
    await frames(tester);
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    tapMap(tester, const Position(x: 10, y: 6));
    await frames(tester, 3);
    await press(tester, 'blueprintTakeOver');
    await press(tester, 'blueprintAbort');
    await press(tester, 'blueprintConfirm');
    expect([for (final j in city.jobsOf(cityId)) (j.id, j.type, j.site)], jobs);
    expect(c.read(autoHarvestProvider).onRally('a'), isTrue);
  });

  testWidgets('X after a save taken while drawing has the game saved again', (tester) async {
    final c = await open(tester, start());
    await select(tester, c, 'a');
    await draw(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await frames(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await frames(tester);
    await press(tester, 'blueprintExpand');
    await press(tester, 'blueprintAbort');
    await press(tester, 'blueprintConfirm');
    await frames(tester);
    final saves = (await tester.runAsync(() => SaveGameService.getSaveList()))!;
    final loaded = (await tester.runAsync(() => SaveGameService.loadGame(saves.first['key'] as String)))!;
    final c2 = await open(tester, loaded);
    expect(c2.read(blueprintProvider).plans, isEmpty);
  });

  testWidgets('a very flat phone: open tiles take the card\'s place, "Fold" brings it back', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'setting_era_coach_seen': true, 'victory_coach_seen': true});
    final c = await open(tester, start(), size: const Size(800, 330));
    final hub = c.read(autopilotHubProvider);
    hub.update(hub.settings.withPaused(true));
    c.read(blueprintProvider).add('a', BuildingType.defensiveTower, [towerAt]);
    await select(tester, c, 'a');
    final card = find.byKey(const ValueKey('blueprintCard'));
    final tiles = find.byKey(const ValueKey('actionTiles'));
    expect(card, findsOneWidget);
    expect(tiles, findsNothing);
    await press(tester, 'panelFold');
    expect(tiles, findsOneWidget);
    expect(card, findsNothing);
    await press(tester, 'panelFold');
    expect(card, findsOneWidget);
    await press(tester, 'info');
    expect(find.descendant(of: find.byKey(const ValueKey('over-info')), matching: card), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Actions" opens the tiles also after a "Fold" elsewhere, and they stay open', (tester) async {
    final c = await open(tester, cityWorld(units: [architect(13, 8, id: 'a'), architect(2, 2, id: 'b')]));
    final hub = c.read(autopilotHubProvider);
    hub.update(hub.settings.withPaused(true));
    c.read(blueprintProvider).add('a', BuildingType.defensiveTower, [towerAt]);
    final tiles = find.byKey(const ValueKey('actionTiles'));
    await select(tester, c, 'b');
    await press(tester, 'panelFold');
    expect(tiles, findsNothing);
    await select(tester, c, 'a');
    expect(tiles, findsNothing);
    await press(tester, 'panelFold');
    expect(tiles, findsOneWidget);
    final s = c.read(gameStateProvider);
    c.read(gameStateProvider.notifier).updateState(s.copyWith(turn: s.turn));
    await frames(tester);
    expect(tiles, findsOneWidget, reason: 'a change of the game does not fold them away');
    await press(tester, 'panelFold');
    expect(tiles, findsNothing);
  });

  testWidgets('a worker on a flat phone keeps its tiles in the line of the bar', (tester) async {
    SharedPreferences.setMockInitialValues({'setting_era_coach_seen': true, 'victory_coach_seen': true});
    final worker = UnitFactory.createUnit(UnitType.farmer, const Position(x: 13, y: 8), ownerID: me).copyWith(id: 'w');
    final c = await open(tester, cityWorld(units: [worker]), size: const Size(740, 360));
    await select(tester, c, 'w');
    final tiles = find.byKey(const ValueKey('actionTiles'));
    expect(tiles, findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('selectionBar')), matching: tiles), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a small phone with a row tool: whole hint, the number stays, targets large enough', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'setting_era_coach_seen': true, 'victory_coach_seen': true});
    final c = await open(tester, start(), size: const Size(360, 640));
    await select(tester, c, 'a');
    await press(tester, 'openBlueprint');
    await press(tester, 'brush-wall');
    expect(find.text('A1'), findsOneWidget, reason: 'for whom, also with one architect');
    expect(find.textContaining('· Blueprint'), findsNothing);
    expect(find.text('Close'), findsOneWidget);
    for (final key in ['blueprintAbort', 'blueprintKeepRow', 'mode-tap', 'mode-line', 'blueprintDone']) {
      final box = tester.getSize(find.byKey(ValueKey(key)));
      expect(box.height, greaterThanOrEqualTo(44), reason: key);
    }
    expect(find.textContaining('Tap tiles in build order').hitTestable(), findsOneWidget);
    await press(tester, 'blueprintKeepRow');
    expect(find.textContaining('· Blueprint'), findsOneWidget, reason: 'the usual title is back');
    expect(tester.takeException(), isNull);
  });
}
