import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/widgets/market_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  testWidgets('the picked size is what one trade gives', (tester) async {
    final market = Building.create(BuildingType.market, Position(x: 0, y: 0), ownerID: 'player');
    var state = GameState.empty()
        .copyWith(buildings: [market], playerManager: PlayerManager.withDefaultPlayersAndAI(), currentPlayerId: 'player');
    state = state.updatePlayerResources(
        'player', ResourcesCollection.empty().add(ResourceType.wood, 20000).add(ResourceType.iron, Resource.maxAmount));
    final trades = <(ResourceType, ResourceType, int)>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: MarketPanel(
                    state: state, market: market, onExchange: (_, from, to, amount) => trades.add((from, to, amount)))))));

    bool open(String key) => tester.widget<ElevatedButton>(find.byKey(ValueKey(key))).onPressed != null;

    await tester.tap(find.byKey(const ValueKey('market-size-10000')));
    await tester.pump();
    expect(open('trade-wood-stone'), isTrue);
    expect(open('trade-wood-iron'), isFalse, reason: 'the iron store is full');
    expect(open('trade-stone-wood'), isFalse, reason: 'there is no stone');
    await tester.tap(find.byKey(const ValueKey('trade-wood-stone')));
    expect(trades, [(ResourceType.wood, ResourceType.stone, 10000)]);

    await tester.tap(find.byKey(const ValueKey('market-size-1000000')));
    await tester.pump();
    expect(open('trade-wood-stone'), isFalse, reason: 'not enough wood');
  });
}
