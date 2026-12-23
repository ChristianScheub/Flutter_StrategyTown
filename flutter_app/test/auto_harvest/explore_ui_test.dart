// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_city_frontend/widgets/auto_explore_button.dart';
import 'package:flutter_city_frontend/widgets/explored_area.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

void main() {
  Future<ProviderContainer> pump(WidgetTester tester, GameState state, String unitId) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(state);
    final runner = container.read(autoHarvestProvider);
    // What the player has seen, as the game screen keeps it.
    final explored = ExploredArea()..see(state, 'player');
    runner.seen = explored.contains;
    container.listen<GameState>(gameStateProvider, (b, n) {
      explored.see(n, 'player');
      autoHarvestOnGameChanged(runner, b, n);
    });
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(builder: (context, ref, _) {
            final s = ref.watch(gameStateProvider);
            return AutoExploreButton(gameState: s, unit: GameState.unitById(s.units, unitId)!);
          }),
        ),
      ),
    ));
    return container;
  }

  testWidgets('a scout picks a mode from the menu, explores, and the stop button ends it', (tester) async {
    final c = await pump(tester, world(testMap(size: 80), [unitAt(UnitType.rider, 10, 10, id: 'r')]), 'r');
    expect(find.text('Auto-explore'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('explore')));
    await tester.pumpAndSettle();
    // A land unit has no coast mode; every other mode comes with its help text.
    expect(find.text(ExploreMode.outward.label), findsOneWidget);
    expect(find.text(ExploreMode.outward.help), findsOneWidget);
    expect(find.text(ExploreMode.rivals.label), findsOneWidget);
    expect(find.text(ExploreMode.coast.label), findsNothing);
    await tester.tap(find.byKey(const ValueKey('explore:outward')));
    await tester.pumpAndSettle();
    expect(c.read(autoHarvestProvider).orderOf('r')?.explore, ExploreMode.outward);
    expect(find.text('Exploring: ${ExploreMode.outward.label}'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('explore-stop')));
    await tester.pumpAndSettle();
    expect(c.read(autoHarvestProvider).hasOrder('r'), isFalse);
    expect(find.text('Auto-explore'), findsOneWidget);
  });

  testWidgets('a warship asks first; no keeps it with the army, yes goes on to the menu', (tester) async {
    final sea = [
      for (var x = 0; x < 80; x++)
        for (var y = 0; y < 80; y++) water(x, y),
    ];
    final s = world(testMap(size: 80, tiles: sea), [unitAt(UnitType.warship, 40, 40, id: 'w')]);
    final c = await pump(tester, s, 'w');
    await tester.tap(find.byKey(const ValueKey('explore')));
    await tester.pumpAndSettle();
    expect(find.text(AutoExploreButton.askText), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('explore-ask-no')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('explore:coast')), findsNothing);
    expect(c.read(autoHarvestProvider).hasOrder('w'), isFalse);

    await tester.tap(find.byKey(const ValueKey('explore')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('explore-ask-yes')));
    await tester.pumpAndSettle();
    expect(find.text(ExploreMode.coast.label), findsOneWidget, reason: 'boats also follow the coast');
    await tester.tap(find.byKey(const ValueKey('explore:coast')));
    await tester.pumpAndSettle();
    expect(c.read(autoHarvestProvider).orderOf('w')?.explore, ExploreMode.coast);
  });

  testWidgets('no button for workers, the other player\'s scouts or a plane without an airfield', (tester) async {
    final s = world(testMap(size: 40), [
      unitAt(UnitType.farmer, 5, 5, id: 'farmer'),
      unitAt(UnitType.rider, 6, 6, owner: 'ai_player', id: 'theirs'),
      unitAt(UnitType.scoutPlane, 7, 7, id: 'plane'),
    ]);
    for (final id in ['farmer', 'theirs', 'plane']) {
      await pump(tester, s, id);
      expect(find.byKey(const ValueKey('explore')), findsNothing, reason: id);
    }
  });
}
