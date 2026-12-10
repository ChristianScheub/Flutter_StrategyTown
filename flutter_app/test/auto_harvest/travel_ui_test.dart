// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/widgets/game_map.dart';
import 'package:flutter_city_frontend/widgets/travel_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

void main() {
  ProviderContainer containerWith(GameState s) {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(gameStateProvider.notifier).loadGameState(s);
    final runner = c.read(autoHarvestProvider);
    c.listen<GameState>(gameStateProvider, (b, n) => autoHarvestOnGameChanged(runner, b, n));
    return c;
  }

  Future<void> pumpButton(WidgetTester tester, ProviderContainer c, String unitId) => tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            home: Scaffold(body: Consumer(builder: (context, ref, _) {
              final s = ref.watch(gameStateProvider);
              return TravelButton(gameState: s, unit: GameState.unitById(s.units, unitId)!);
            })),
          ),
        ),
      );

  testWidgets('"Send to…" waits for a tap; the tap sends the unit and tells how long', (tester) async {
    final c = containerWith(world(testMap(), [unitAt(UnitType.soldierTroop, 2, 2, id: 'sol')]));
    await pumpButton(tester, c, 'sol');
    expect(find.text('Send to…'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('travel')));
    await tester.pump();
    expect(c.read(travelPickProvider), 'sol');
    expect(find.text('Tap the destination… (cancel)'), findsOneWidget);

    // The tap on the map (what the game screen does with it).
    final text = TravelButton.sendPicked(c.read(autoHarvestProvider), c.read(travelPickProvider.notifier),
        c.read(gameStateProvider), const Position(x: 20, y: 18));
    expect(text, startsWith('Soldier Troop: on the way to (20, 18), about'));
    expect(c.read(travelPickProvider), isNull);
    await tester.pump();
    expect(find.textContaining('To (20, 18)'), findsOneWidget);
    final moved = GameState.unitById(c.read(gameStateProvider).units, 'sol')!;
    expect(moved.position, isNot(const Position(x: 2, y: 2)), reason: 'it starts at once');

    // The cross stops the trip.
    await tester.tap(find.byKey(const ValueKey('travel-stop')));
    await tester.pump();
    expect(c.read(autoHarvestProvider).hasOrder('sol'), isFalse);
    expect(find.text('Send to…'), findsOneWidget);
  });

  testWidgets('a second tap on the chip cancels choosing; an ordinary tap is not taken', (tester) async {
    final c = containerWith(world(testMap(), [unitAt(UnitType.settler, 2, 2, id: 's')]));
    await pumpButton(tester, c, 's');
    await tester.tap(find.byKey(const ValueKey('travel')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('travel')));
    await tester.pump();
    expect(c.read(travelPickProvider), isNull);
    expect(
        TravelButton.sendPicked(c.read(autoHarvestProvider), c.read(travelPickProvider.notifier),
            c.read(gameStateProvider), const Position(x: 9, y: 9)),
        isNull);
    expect(c.read(autoHarvestProvider).orders, isEmpty);
  });

  testWidgets('the message, the chip and the map count the same turns; the stop button is easy to hit',
      (tester) async {
    final c = containerWith(world(testMap(), [unitAt(UnitType.settler, 2, 2, id: 's')]));
    await pumpButton(tester, c, 's');
    await tester.tap(find.byKey(const ValueKey('travel')));
    await tester.pump();
    expect(find.byKey(const ValueKey('travel-hint')), findsOneWidget, reason: 'choosing says what to do');
    await tester.pump(const Duration(seconds: 1)); // the hint slides in
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(c.read(travelPickProvider), isNull, reason: 'the hint cancels choosing');
    await tester.tap(find.byKey(const ValueKey('travel')));
    await tester.pump();
    final text = TravelButton.sendPicked(c.read(autoHarvestProvider), c.read(travelPickProvider.notifier),
        c.read(gameStateProvider), const Position(x: 21, y: 20));
    await tester.pump();
    final s = c.read(gameStateProvider);
    final unit = GameState.unitById(s.units, 's')!;
    final turns = c.read(autoHarvestProvider).travelRoute(s, unit)!.turns;
    expect(text, endsWith('about $turns turns'));
    expect(find.textContaining('~$turns turns'), findsOneWidget);
    final stop = tester.getSize(find.byKey(const ValueKey('travel-stop')));
    expect(stop.width, greaterThanOrEqualTo(44));
    expect(stop.height, greaterThanOrEqualTo(44));
  });

  test('a refused tile says why', () {
    final c = containerWith(world(testMap(tiles: [water(9, 9)]), [unitAt(UnitType.lumberjack, 2, 2, id: 'lj')]));
    c.read(travelPickProvider.notifier).state = 'lj';
    final text = TravelButton.sendPicked(c.read(autoHarvestProvider), c.read(travelPickProvider.notifier),
        c.read(gameStateProvider), const Position(x: 9, y: 9));
    expect(text, 'Lumberjack cannot go onto that tile');
    expect(c.read(autoHarvestProvider).orders, isEmpty);
  });

  testWidgets('no button for aircraft or other players\' units', (tester) async {
    final c = containerWith(world(testMap(), [
      unitAt(UnitType.fighter, 3, 3, id: 'plane'),
      unitAt(UnitType.knight, 6, 6, owner: 'ai_player', id: 'theirs'),
    ]));
    for (final id in ['plane', 'theirs']) {
      await pumpButton(tester, c, id);
      expect(find.byKey(const ValueKey('travel')), findsNothing, reason: id);
    }
  });

  testWidgets('the 2D map marks the destination with a flag and the unit with a small flag', (tester) async {
    final unit = unitAt(UnitType.knight, 0, 0, id: 'k');
    Widget map({bool on = false}) => MaterialApp(
          home: Scaffold(
            body: GameMap(
              map: testMap(),
              units: [unit],
              buildings: const [],
              cameraPosition: const Position(x: 0, y: 0),
              onTileTap: (_) {},
              onUnitTap: (_) {},
              onBuildingTap: (_) {},
              travellingUnitIds: on ? {'k'} : const {},
              travelDestinations: on ? const [Position(x: 2, y: 1)] : const [],
            ),
          ),
        );
    await tester.pumpWidget(map());
    expect(find.byKey(const ValueKey('travel-flag-2-1')), findsNothing);
    expect(find.byKey(const ValueKey('travel-badge')), findsNothing);
    await tester.pumpWidget(map(on: true));
    expect(find.byKey(const ValueKey('travel-flag-2-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('travel-badge')), findsOneWidget);
  });
}
