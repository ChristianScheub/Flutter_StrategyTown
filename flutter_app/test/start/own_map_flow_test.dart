// ignore: deprecated_member_use
import 'package:flutter/material.dart';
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
}
