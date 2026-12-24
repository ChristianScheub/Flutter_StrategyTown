// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/building_info.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/stats_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

GameState twoPlayers({List<RoundStats> history = const []}) {
  final city = Building.create(BuildingType.cityCenter, const Position(x: 0, y: 0), ownerID: 'player');
  final farm = Building.create(BuildingType.farm, const Position(x: 1, y: 0), ownerID: 'player');
  final aiCity = Building.create(BuildingType.cityCenter, const Position(x: 8, y: 8), ownerID: 'ai_player');
  return GameState(
    map: TileMap(),
    units: [
      UnitFactory.createUnit(UnitType.settler, const Position(x: 3, y: 2), ownerID: 'player'),
      UnitFactory.createUnit(UnitType.farmer, const Position(x: 9, y: 9), ownerID: 'ai_player'),
    ],
    buildings: [city, farm, aiCity],
    resources: ResourcesCollection.initial(),
    cameraPosition: const Position(x: 0, y: 0),
    turn: 3,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
    history: history,
  );
}

Future<void> openWith(WidgetTester tester, GameState state, void Function(BuildContext) show) async {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer();
  addTearDown(container.dispose);
  container.read(gameStateProvider.notifier).loadGameState(state);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) => Center(child: TextButton(onPressed: () => show(context), child: const Text('open')))),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('diplomacy: with one rival there is nothing "between the others"', (tester) async {
    await openWith(tester, twoPlayers(), Diplomacy3D.show);
    await tester.tap(find.byKey(const ValueKey('diplomacy-tab-world')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reputation')), findsOneWidget);
    expect(find.textContaining('BETWEEN THE OTHERS'), findsNothing);
  });

  group('statistics', () {
    final history = [
      for (var r = 1; r <= 2; r++)
        RoundStats(round: r, players: {
          'player': const PlayerRoundStats(score: 100, production: 5, army: 0, cities: 1),
          'ai_player': const PlayerRoundStats(score: 100, production: 5, army: 0, cities: 1),
        }),
    ];

    testWidgets('no production: no rank, "no production yet"', (tester) async {
      await openWith(tester, twoPlayers(history: history), Stats3D.show);
      await tester.tap(find.byKey(const ValueKey('stats-tab-economy')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('stats-resource-wood')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('noRank')), findsOneWidget);
      expect(find.textContaining('no production yet'), findsOneWidget);
    });

    testWidgets('no army anywhere: one empty state instead of rows of zeros', (tester) async {
      await openWith(tester, twoPlayers(history: history), Stats3D.show);
      await tester.tap(find.byKey(const ValueKey('stats-tab-military')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('noArmy')), findsOneWidget);
      expect(find.text('No army yet'), findsOneWidget);
    });

    testWidgets('timeline: the marks stand beside the chart; with two rounds it says more will come', (tester) async {
      // One recorded round and the one now: two rounds.
      await openWith(tester, twoPlayers(history: history.take(1).toList()), Stats3D.show);
      await tester.ensureVisible(find.byKey(const ValueKey('stats-tab-timeline')));
      await tester.tap(find.byKey(const ValueKey('stats-tab-timeline')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shareMark-50')), findsOneWidget);
      expect(find.byKey(const ValueKey('timelineSoon')), findsOneWidget);
    });
  });

  group('building info', () {
    test('a farm brings food each round; every building says what it does', () {
      final s = twoPlayers();
      final farm = s.buildings.firstWhere((b) => b.type == BuildingType.farm);
      expect(BuildingInfo.yieldOf(s, farm)[ResourceType.food], greaterThan(0));
      expect(BuildingInfo.yieldOf(s, s.buildings.first), isEmpty);
      expect(BuildingInfo.role(BuildingType.library), contains('Up to 3'));
      for (final t in BuildingType.values) {
        expect(BuildingInfo.role(t), isNotEmpty);
      }
    });

    testWidgets('it shows the yield as a chip', (tester) async {
      final s = twoPlayers();
      final farm = s.buildings.firstWhere((b) => b.type == BuildingType.farm);
      await tester.pumpWidget(MaterialApp(
          theme: HudStyle.theme(ThemeData.dark()),
          home: Scaffold(body: BuildingInfo(state: s, building: farm))));
      expect(find.byKey(const ValueKey('yield-food')), findsOneWidget);
      expect(find.text('Brings food every round'), findsOneWidget);
    });
  });
}
