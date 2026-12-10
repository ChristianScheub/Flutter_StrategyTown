// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/widgets/auto_harvest_toggle.dart';
import 'package:flutter_city_frontend/widgets/unit_widget.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

void main() {
  Future<ProviderContainer> pumpToggle(WidgetTester tester, GameState state, String unitId) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(state);
    final runner = container.read(autoHarvestProvider);
    container.listen<GameState>(gameStateProvider, (b, n) => autoHarvestOnGameChanged(runner, b, n));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(builder: (context, ref, _) {
            final s = ref.watch(gameStateProvider);
            return AutoHarvestToggle(gameState: s, unit: GameState.unitById(s.units, unitId)!);
          }),
        ),
      ),
    ));
    return container;
  }

  testWidgets('the switch turns the order on and off; switched on, the unit starts at once', (tester) async {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    final c = await pumpToggle(tester, world(testMap(tiles: [forest(5, 5, 100)]), [lj]), 'lj');
    expect(find.text('Auto-harvest'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing, reason: 'a lumberjack has nothing to choose');
    await tester.tap(find.byKey(const ValueKey('auto-harvest')));
    await tester.pump();
    expect(c.read(autoHarvestProvider).orderOf('lj')?.resource, ResourceType.wood);
    expect(find.text('Auto-harvest on'), findsOneWidget);
    final unit = GameState.unitById(c.read(gameStateProvider).units, 'lj')!;
    expect(unit.actionsLeft, 0, reason: 'it harvested with all its actions');
    await tester.tap(find.byKey(const ValueKey('auto-harvest')));
    await tester.pump();
    expect(c.read(autoHarvestProvider).hasOrder('lj'), isFalse);
  });

  testWidgets('a miner chooses stone or iron (stone first)', (tester) async {
    final miner = unitAt(UnitType.miner, 5, 5, id: 'm').copyWith(actionsLeft: 0);
    final c = await pumpToggle(tester, world(testMap(), [miner]), 'm');
    expect(find.byType(ChoiceChip), findsNWidgets(2));
    final stoneChip = tester.widget<ChoiceChip>(find.byKey(const ValueKey('auto-harvest:stone')));
    expect(stoneChip.selected, isTrue);
    await tester.tap(find.byKey(const ValueKey('auto-harvest:iron')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('auto-harvest')));
    await tester.pump();
    expect(c.read(autoHarvestProvider).orderOf('m')?.resource, ResourceType.iron);
    // Changed while on: the order follows.
    await tester.tap(find.byKey(const ValueKey('auto-harvest:stone')));
    await tester.pump();
    expect(c.read(autoHarvestProvider).orderOf('m')?.resource, ResourceType.stone);
  });

  testWidgets('no switch for other players\' units or units that cannot harvest', (tester) async {
    final theirs = unitAt(UnitType.lumberjack, 5, 5, owner: 'ai_player', id: 'theirs');
    final archer = unitAt(UnitType.archer, 6, 6, id: 'archer');
    final boat = unitAt(UnitType.fishingBoat, 7, 7, id: 'boat');
    final s = world(testMap(), [theirs, archer, boat]);
    for (final id in ['theirs', 'archer', 'boat']) {
      await pumpToggle(tester, s, id);
      expect(find.byType(FilterChip), findsNothing, reason: id);
    }
  });

  testWidgets('a unit with an order carries a small mark', (tester) async {
    final lj = unitAt(UnitType.lumberjack, 5, 5, id: 'lj');
    Widget at(bool on) => MaterialApp(home: Scaffold(body: UnitWidget(unit: lj, size: 48, autoHarvest: on)));
    await tester.pumpWidget(at(false));
    expect(find.byKey(const ValueKey('auto-harvest-badge')), findsNothing);
    await tester.pumpWidget(at(true));
    expect(find.byKey(const ValueKey('auto-harvest-badge')), findsOneWidget);
  });
}
