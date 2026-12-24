// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/stats_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/victory_hint.dart';
import 'package:flutter_city_frontend/ui3d/hud/victory_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';

void main() {
  setUpAll(Campaign.install);

  /// [rivals] computer players with one city each; the player has [mine] cities.
  GameState world({int rivals = 1, int mine = 1, int turn = 6}) {
    var players = PlayerManager.withDefaultPlayersAndAI();
    final ids = <String>['ai_player'];
    for (var i = 2; i <= rivals; i++) {
      final id = 'ai_$i';
      ids.add(id);
      players = players.addPlayer(Player.ai(id: id, name: 'Rival $i'));
    }
    return GameState(
      map: TileMap(),
      units: const [],
      buildings: [
        for (var i = 0; i < mine; i++)
          Building.create(BuildingType.cityCenter, Position(x: i * 8, y: 0), ownerID: 'player'),
        for (var i = 0; i < ids.length; i++)
          Building.create(BuildingType.cityCenter, Position(x: i * 8, y: 20), ownerID: ids[i]),
      ],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: turn,
      playerManager: players,
      currentPlayerId: 'player',
    );
  }

  Future<void> open(WidgetTester tester, GameState state, {Size size = const Size(390, 844)}) async {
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
            builder: (context) => Center(child: TextButton(onPressed: () => Stats3D.show(context), child: const Text('open'))),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the Empire opens on Victory: who is left, how one wins, where I stand', (tester) async {
    await open(tester, world(rivals: 2, mine: 2));
    expect(find.byType(VictoryView), findsOneWidget);
    expect(find.text('2 rivals still in · 0 out'), findsOneWidget);
    expect(find.textContaining('The score does not decide.'), findsOneWidget);
    expect(find.text('Player (you)'), findsOneWidget);
    expect(find.text('All 2'), findsOneWidget);
    expect(find.text('At war 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('many countries: the first three and my neighbours, the rest behind "more"', (tester) async {
    await open(tester, world(rivals: 34));
    expect(find.text('34 rivals still in · 0 out'), findsOneWidget);
    expect(find.byKey(const ValueKey('victory-row-player')), findsOneWidget);
    final more = find.byKey(const ValueKey('victory-more'));
    expect(more, findsWidgets);
    expect(tester.getSize(more.first).height, greaterThanOrEqualTo(44));
    await tester.tap(more.first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('victory-more')), findsNothing);
  });

  testWidgets('a filter shows only those at war, and me', (tester) async {
    var state = world(rivals: 3);
    state = state.copyWith(diplomacy: state.diplomacy.copyWith(defaultStatus: DiplomaticStatus.war));
    await open(tester, state);
    await tester.tap(find.byKey(const ValueKey('victory-filter-allies')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('victory-row-ai_player')), findsNothing);
    expect(find.byKey(const ValueKey('victory-row-player')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('victory-filter-war')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('victory-row-ai_player')), findsOneWidget);
  });

  testWidgets('alliance and research tell the rule and my stand', (tester) async {
    await open(tester, world(rivals: 3));
    await tester.tap(find.byKey(const ValueKey('victory-path-alliance')));
    await tester.pumpAndSettle();
    expect(find.text('Allies: 0 of 2 possible'), findsOneWidget);
    expect(find.text('3 countries'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('victory-path-research')));
    await tester.pumpAndSettle();
    expect(find.text('AGI I not started'), findsOneWidget);
    expect(find.text('AGI II not started'), findsOneWidget);
    // Nobody is at it yet: only my own row.
    expect(find.byKey(const ValueKey('victory-row-ai_player')), findsNothing);
  });

  testWidgets('without research victory there is no research way', (tester) async {
    await open(tester, world().copyWith(researchVictory: false));
    expect(find.byKey(const ValueKey('victory-path-research')), findsNothing);
  });

  testWidgets('a mission shows its goals, the round limit and who is against me instead of the ways', (tester) async {
    final mission = ScenarioStart.build(Campaign.byId('foundations_06')!.resolve(const GameSetup()), worldSeed: 1).state;
    await open(tester, mission);
    expect(find.byKey(const ValueKey('victory-path-conquest')), findsNothing);
    expect(find.text("The Robbers' Keep"), findsOneWidget);
    expect(find.text("Take or destroy the robbers' tower"), findsOneWidget);
    expect(find.text('Round ${mission.turn} of 40'), findsOneWidget);
    expect(find.text('AGAINST YOU'), findsOneWidget);
    expect(find.text('Robbers'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a game that is over has no Victory tab', (tester) async {
    final state = world().copyWith(buildings: [
      Building.create(BuildingType.cityCenter, const Position(x: 0, y: 0), ownerID: 'player'),
    ]);
    expect(state.isGameOver, isTrue);
    await open(tester, state);
    expect(find.byKey(const ValueKey('stats-tab-victory')), findsNothing);
    expect(find.text('RANKING · TOTAL SCORE'), findsOneWidget);
  });

  testWidgets('it fits a small phone', (tester) async {
    await open(tester, world(rivals: 34), size: const Size(320, 568));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the hint opens the Empire or goes away', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Center(child: VictoryHint(onOpen: () => calls.add('open'), onClose: () => calls.add('close'))))));
    await tester.tap(find.text('How to win? Open Empire'));
    await tester.tap(find.byKey(const ValueKey('victoryHintClose')));
    expect(calls, ['open', 'close']);
    expect(tester.getSize(find.byKey(const ValueKey('victoryHint'))).height, greaterThanOrEqualTo(44));
  });
}
