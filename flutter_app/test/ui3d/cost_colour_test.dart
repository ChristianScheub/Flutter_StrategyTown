// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/action_panel_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  testWidgets('a price is red only in the resources that are short', (tester) async {
    tester.view.physicalSize = const Size(2400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final city = Building.create(BuildingType.cityCenter, const Position(x: 2, y: 2), ownerID: 'player');
    final state = GameState(
      map: TileMap(),
      units: const [],
      buildings: [city],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 2, y: 2),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    ).updatePlayerResources(
        'player',
        const ResourcesCollection(resources: {
          ResourceType.wood: Resource(type: ResourceType.wood, amount: 10),
          ResourceType.stone: Resource(type: ResourceType.stone, amount: 900),
          ResourceType.iron: Resource(type: ResourceType.iron, amount: 900),
          ResourceType.food: Resource(type: ResourceType.food, amount: 900),
        }));
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: ActionPanel3D(
            gameState: state,
            selection: ResolvedSelection(Selection(buildingId: city.id), state),
            details: const SizedBox(),
            onFoundCity: () {},
            onHarvest: () {},
            onBuild: (_) {},
            onTrain: (_) {},
            onUpgrade: () {},
            onRepairWall: () {},
            onLayMine: () {},
            onClose: () {},
            onMoveCapital: () {},
          ),
        ),
      ),
    ));
    final cost = ResearchRules.upgradeCost(state, 'player', city);
    expect(cost[ResourceType.wood], greaterThan(10));
    Color colourOf(int amount) => tester
        .widgetList<Text>(find.text('$amount'))
        .first
        .style!
        .color!;
    expect(colourOf(cost[ResourceType.wood]!), const Color(0xFFF08A80));
    expect(colourOf(cost[ResourceType.food]!), const Color(0xFFC9D0DC));
  });
}
