// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_city_frontend/screens/editor/map_draft.dart';
import 'package:flutter_city_frontend/screens/editor/map_paint.dart';
import 'package:flutter_city_frontend/screens/editor/my_maps_screen.dart';
import 'package:flutter_city_frontend/screens/editor/shape_screen.dart';
import 'package:flutter_city_frontend/screens/editor/starts_screen.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_city_frontend/services/map_library.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/services/setup_choice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetupChoice? _choice;

/// The set-up screen as the start screen asks for it, on a phone of [size].
Future<void> _open(WidgetTester tester, {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _choice = null;
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => _choice = await GameSetupScreen.ask(context, Scenario.free),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a map is shaped, its starts are set, and the set-up starts a game on it', (tester) async {
    await _open(tester);
    await _tap(tester, 'world-mine'); // no map yet: "My maps" opens
    expect(find.byType(MyMapsScreen), findsOneWidget);
    await _tap(tester, 'new-map');
    expect(find.byType(ShapeScreen), findsOneWidget);
    await _tap(tester, 'shape-lakes');
    await _tap(tester, 'shuffle');
    await _tap(tester, 'next-starts');
    expect(find.byType(StartsScreen), findsOneWidget);
    await _tap(tester, 'more-places');
    expect(tester.widget<Text>(find.byKey(const ValueKey('place-count'))).data, '3');
    await _tap(tester, 'use-map');

    // Back at the set-up, on the new map.
    expect(find.byType(GameSetupScreen), findsOneWidget);
    final saved = (await MapLibrary.list()).single;
    expect(saved.map.starts, hasLength(3));
    expect(saved.recipe!.shape, MapShape.lakes);
    expect(find.text(saved.map.name), findsWidgets);
    expect(find.byKey(const ValueKey('distance-Near')), findsNothing, reason: 'the players start on the places of the map');
    await _tap(tester, 'endless');
    await _tap(tester, 'start-game');
    expect(_choice!.drawn!.id, saved.map.id);
    expect(_choice!.mapKey, saved.key);
    expect(_choice!.endless, isTrue);
    expect(_choice!.setup.opponents, lessThanOrEqualTo(2));
  });

  testWidgets('the own map caps the rivals and is remembered apart from the random world', (tester) async {
    const random = GameSetup(levels: ['medium', 'medium', 'medium', 'medium'], distance: StartDistance.far);
    await tester.runAsync(() async {
      await SettingsService.saveSetup(Scenario.free, const SetupChoice(random));
      final map = MapShapes.generate(const MapRecipe(shape: MapShape.island, seed: 3), name: 'Duel');
      final key = (await MapLibrary.save(map)).key!;
      await SettingsService.saveDrawnSetup(random, mapKey: key, endless: false);
    });
    await _open(tester);
    expect(find.text('Duel'), findsWidgets, reason: 'the last game was on it');
    await _tap(tester, 'start-game');
    expect(_choice!.setup.opponents, 1);
    expect(_choice!.drawn, isNotNull);
    final kept = await tester.runAsync(() => SettingsService.savedSetup(Scenario.free));
    expect(kept!.setup.opponents, 4, reason: 'the random world keeps its rivals');

    // Back to a random world: its set-up is as it was.
    await _open(tester);
    await _tap(tester, 'world-random');
    await _tap(tester, 'start-game');
    expect(_choice!.drawn, isNull);
    expect(_choice!.setup.opponents, 4);
    await _open(tester);
    expect(find.byKey(const ValueKey('change-map')), findsNothing, reason: 'the last game was a random world');
  });

  testWidgets('a map that is gone leaves a random world', (tester) async {
    await tester.runAsync(() => SettingsService.saveDrawnSetup(const GameSetup(), mapKey: 'map.1', endless: false));
    await _open(tester);
    expect(find.byKey(const ValueKey('change-map')), findsNothing);
    await _tap(tester, 'start-game');
    expect(_choice!.drawn, isNull);
  });

  testWidgets('leaving a new map asks first, and Back from the starts keeps the draft', (tester) async {
    await _open(tester, size: const Size(844, 390));
    await _tap(tester, 'world-mine');
    await _tap(tester, 'new-map');
    await _tap(tester, 'next-starts');
    await _tap(tester, 'more-places');
    await _tap(tester, 'back');
    await _tap(tester, 'next-starts');
    expect(tester.widget<Text>(find.byKey(const ValueKey('place-count'))).data, '3', reason: 'the starts are still there');
    await _tap(tester, 'back');
    await _tap(tester, 'back');
    expect(find.byKey(const ValueKey('keep')), findsOneWidget);
    await _tap(tester, 'keep');
    expect(find.byType(ShapeScreen), findsOneWidget);
    await _tap(tester, 'back');
    await _tap(tester, 'confirm');
    expect(find.byType(MyMapsScreen), findsOneWidget);
    expect(await tester.runAsync(MapLibrary.list), isEmpty);
  });

  testWidgets('a map is renamed, copied and deleted', (tester) async {
    await tester.runAsync(() => MapLibrary.save(MapShapes.generate(const MapRecipe(shape: MapShape.plains, seed: 1), name: 'One')));
    await _open(tester);
    await _tap(tester, 'world-mine');
    final key = (await tester.runAsync(MapLibrary.list))!.single.key;
    await _tap(tester, 'more-$key');
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('map-name')), 'Two');
    await _tap(tester, 'save-name');
    expect(find.text('Two'), findsOneWidget);
    await _tap(tester, 'more-$key');
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(find.text('Two 2'), findsOneWidget);
    await _tap(tester, 'more-$key');
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await _tap(tester, 'confirm');
    expect((await tester.runAsync(MapLibrary.list))!.map((m) => m.map.name), ['Two 2']);
  });

  testWidgets('on a large map a finger finds the start it aims at', (tester) async {
    final draft = MapDraft.shaped(const MapRecipe(shape: MapShape.plains, seed: 2, size: 96), name: 'Big');
    await _screen(tester, StartsScreen(draft: draft));
    final before = draft.map.starts;
    final picture = tester.getRect(find.byKey(const ValueKey('map-picture')));
    final (:cell, :origin) = mapFit(draft.map, picture.size);
    Offset at(int i) => picture.topLeft + origin + Offset((before[i].$1 + 48.5) * cell, (before[i].$2 + 48.5) * cell);
    // Ten pixels off the middle of start 2 chooses it; a tap on it again lets it go; nothing moved.
    await tester.tapAt(at(1) + const Offset(10, 0));
    await tester.pump();
    expect(draft.selected, 1);
    await tester.tapAt(at(1));
    await tester.pump();
    expect(draft.selected, isNull);
    await tester.tapAt(at(0));
    await tester.pump();
    await tester.tapAt(at(1) + const Offset(6, 0));
    await tester.pump();
    expect(draft.selected, 1, reason: 'another marker is chosen, the first is not moved beside it');
    expect(draft.map.starts, before);
  });

  testWidgets('the number of places stays where it is while places are added', (tester) async {
    final draft = MapDraft.shaped(const MapRecipe(shape: MapShape.lakes, seed: 4), name: 'Many');
    await _screen(tester, StartsScreen(draft: draft), size: const Size(360, 640));
    final top = tester.getTopLeft(find.byKey(const ValueKey('more-places'))).dy;
    while (draft.canAddPlace) {
      await tester.tap(find.byKey(const ValueKey('more-places')));
      await tester.pump();
      expect(tester.getTopLeft(find.byKey(const ValueKey('more-places'))).dy, top, reason: 'at ${draft.map.starts.length} places');
    }
    expect(draft.map.starts.length, 9);
    expect(tester.getTopLeft(find.byKey(const ValueKey('more-places'))).dy, top);
    expect(tester.getBottomLeft(find.byKey(const ValueKey('more-places'))).dy, lessThan(640));
  });

  testWidgets('opened warnings leave the map its room on a small phone, and close again', (tester) async {
    final draft = MapDraft(map: DrawnMap(name: 'Bare', rows: [for (var y = 0; y < 48; y++) '.' * 48], starts: const [(-12, 0), (0, 0), (12, 0)]));
    await _screen(tester, StartsScreen(draft: draft), size: const Size(360, 640));
    final closed = tester.getSize(find.byKey(const ValueKey('map-picture'))).height;
    await _tap(tester, 'show-warnings');
    expect(tester.getSize(find.byKey(const ValueKey('map-picture'))).height, greaterThanOrEqualTo(160));
    await _tap(tester, 'show-warnings');
    expect(tester.getSize(find.byKey(const ValueKey('map-picture'))).height, closed);
  });

  testWidgets('a screen reader finds each start and can choose it', (tester) async {
    final handle = tester.ensureSemantics();
    final draft = MapDraft.shaped(const MapRecipe(shape: MapShape.island, seed: 5), name: 'Read');
    await _screen(tester, StartsScreen(draft: draft));
    for (var i = 0; i < draft.map.starts.length; i++) {
      final node = tester.getSemantics(find.byKey(ValueKey('start-$i')));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue, reason: 'start $i');
    }
    handle.dispose();
  });

  testWidgets('very large text leaves the buttons in view and something to scroll between them', (tester) async {
    for (final scale in [1.4, 1.6, 2.0]) {
      for (final size in const [Size(390, 844), Size(360, 720), Size(844, 390), Size(800, 330)]) {
        for (final kind in ['shape', 'starts', 'starts with an error']) {
          final shape = kind == 'shape';
          final draft = MapDraft.shaped(const MapRecipe(shape: MapShape.lakes, seed: 4), name: 'Big text');
          if (kind == 'starts with an error') {
            // Start 2 on top of the sea at the edge of the map.
            draft.select(1);
            draft.tap(-24, -24);
            expect(draft.playable, isFalse);
          }
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await _screen(tester, shape ? ShapeScreen(key: UniqueKey(), draft: draft) : StartsScreen(key: UniqueKey(), draft: draft), size: size);
          final why = '$kind at $scale on $size';
          for (final key in ['back', if (shape) 'shuffle', if (shape) 'next-starts' else 'use-map']) {
            final box = tester.getRect(find.byKey(ValueKey(key)));
            expect(box.top >= 0 && box.bottom <= size.height, isTrue, reason: '$key, $why: $box');
          }
          expect(tester.getSize(find.byType(Scrollable).first).height, greaterThanOrEqualTo(48), reason: why);
          expect(tester.getSize(find.byKey(const ValueKey('map-picture'))).height, greaterThanOrEqualTo(size.height < 500 ? 90 : 160), reason: why);
          // What stops the map can be read without scrolling on a wide screen.
          if (kind == 'starts with an error' && size.width >= 600) {
            final error = tester.getRect(find.text('Start 2 is not on free grass.'));
            final area = tester.getRect(find.byType(Scrollable).first);
            expect(area.contains(error.topLeft), isTrue, reason: '$why: $error in $area');
          }
          expect(tester.takeException(), isNull, reason: why);
        }
      }
    }
  });

  test('tapping what is chosen already keeps the moved starts and adds no step to undo', () {
    final draft = MapDraft.shaped(const MapRecipe(shape: MapShape.island, seed: 5), name: 'Same');
    draft.addPlace();
    final places = draft.map.starts;
    var steps = 0;
    draft.reshape(draft.recipe!.copyWith(size: draft.recipe!.size));
    draft.reshape(draft.recipe!.copyWith(shape: MapShape.island));
    expect(draft.map.starts, places);
    while (draft.canUndo) {
      draft.undo();
      steps++;
    }
    expect(steps, 1);
  });

  testWidgets('the own map remembers its set-up across a random game', (tester) async {
    const mine = GameSetup(levels: ['hard'], fogOfWar: true);
    await tester.runAsync(() async {
      final map = MapShapes.generate(const MapRecipe(shape: MapShape.island, seed: 3), name: 'Duel');
      final key = (await MapLibrary.save(map)).key!;
      await SettingsService.saveDrawnSetup(mine, mapKey: key, endless: false);
      await SettingsService.leaveDrawnSetup();
      await SettingsService.saveSetup(Scenario.free, const SetupChoice(GameSetup(levels: ['easy', 'easy', 'easy'])));
    });
    await _open(tester);
    await _tap(tester, 'world-mine');
    await _tap(tester, 'start-game');
    expect(_choice!.setup.levels, ['hard']);
    expect(_choice!.setup.fogOfWar, isTrue);
  });

  testWidgets('a second tap on "New map" opens nothing more', (tester) async {
    await _screen(tester, const MyMapsScreen());
    final button = tester.widget<FilledButton>(find.byKey(const ValueKey('new-map')));
    button.onPressed!();
    button.onPressed!();
    await tester.pumpAndSettle();
    await _tap(tester, 'back');
    await _tap(tester, 'confirm');
    expect(find.byType(MyMapsScreen), findsOneWidget);
    expect(find.byType(ShapeScreen), findsNothing);
  });
}

/// One screen of the editor on a phone of [size].
Future<void> _screen(WidgetTester tester, Widget screen, {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pumpAndSettle();
}
