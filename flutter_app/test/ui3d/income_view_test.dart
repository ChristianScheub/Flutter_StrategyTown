// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/income_view.dart';
import 'package:flutter_city_frontend/ui3d/hud/stats_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  GameState world({bool producing = true}) {
    final city = Building.create(BuildingType.cityCenter, const Position(x: 0, y: 0), ownerID: 'player');
    final camp = Building.create(BuildingType.lumberCamp, const Position(x: 1, y: 0), ownerID: 'player');
    final farm = Building.create(BuildingType.farm, const Position(x: 2, y: 0), ownerID: 'player');
    final aiCity = Building.create(BuildingType.cityCenter, const Position(x: 8, y: 8), ownerID: 'ai_player');
    return GameState(
      map: TileMap(),
      units: [
        UnitFactory.createUnit(UnitType.knight, const Position(x: 2, y: 2), ownerID: 'player'),
        UnitFactory.createUnit(UnitType.archer, const Position(x: 9, y: 9), ownerID: 'ai_player'),
      ],
      buildings: [city, if (producing) camp, if (producing) farm, aiCity],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 6,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
  }

  Future<void> openStats(WidgetTester tester, GameState state, {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                  onPressed: () => Stats3D.show(context, tab: StatsTab.economy), child: const Text('open')),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the economy tab shows the own income statement', (tester) async {
    final s = world();
    await openStats(tester, s);
    expect(find.text('INCOME STATEMENT · WOOD'), findsOneWidget);
    expect(find.byKey(const ValueKey('income-table-wood')), findsOneWidget);
    final net = IncomeRules.of(s, 'player', ResourceType.wood).net;
    expect(net, greaterThan(0));
    expect(tester.widget<Text>(find.byKey(const ValueKey('income-net-wood'))).data, signedAmount(net));
    // The other resources have their own statement, food with the upkeep.
    await tester.tap(find.byKey(const ValueKey('stats-resource-food')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('income-line-upkeep')), findsOneWidget);
    expect(find.byKey(const ValueKey('income-line-farms')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without production the statement says what to build', (tester) async {
    await openStats(tester, world(producing: false));
    expect(find.byKey(const ValueKey('income-empty')), findsOneWidget);
    expect(find.text('Nothing yet. Build a lumber camp to get wood.'), findsOneWidget);
  });

  testWidgets('a wide screen also shows every resource side by side', (tester) async {
    await openStats(tester, world(), size: const Size(1280, 800));
    expect(find.byKey(const ValueKey('income-matrix')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the popover shows the statement and offers the full statistics', (tester) async {
    final s = world();
    var full = false;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showIncomePopover(context,
              state: s, playerId: 'player', type: ResourceType.food, nameOf: (id) => id, onFull: () => full = true),
          child: const Text('go'),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('income-popover-food')), findsOneWidget);
    expect(find.byKey(const ValueKey('income-line-farms')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('income-full')));
    await tester.pumpAndSettle();
    expect(full, isTrue);
    expect(find.byKey(const ValueKey('income-popover-food')), findsNothing);
  });
}
