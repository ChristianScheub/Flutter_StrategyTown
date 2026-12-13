// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  GameState start({int turn = 30, int warSince = 10}) {
    final s = GameState(
      map: TileMap(),
      units: [
        UnitFactory.createUnit(UnitType.knight, const Position(x: 2, y: 2), ownerID: 'player'),
        UnitFactory.createUnit(UnitType.knight, const Position(x: 3, y: 2), ownerID: 'player'),
        UnitFactory.createUnit(UnitType.knight, const Position(x: 4, y: 2), ownerID: 'player'),
        UnitFactory.createUnit(UnitType.archer, const Position(x: 9, y: 9), ownerID: 'ai_player'),
      ],
      buildings: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: turn,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    return s.copyWith(
        diplomacy: s.diplomacy.withRelation('player', 'ai_player', Relation(DiplomaticStatus.war, since: warSince)));
  }

  Future<ProviderContainer> open(WidgetTester tester, GameState state, AiDifficulty level) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(gameStateProvider.notifier);
    notifier.loadGameState(state);
    notifier.setAiPlayerProfile('ai_player', level.profile);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
              builder: (context) =>
                  Center(child: TextButton(onPressed: () => Diplomacy3D.show(context), child: const Text('open')))),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('the details show the factors, the sum and the result of an answer', (tester) async {
    await open(tester, start(), AiDifficulty.easy);
    expect(find.byKey(const ValueKey('details-body-ai_player')), findsNothing);
    await tester.ensureVisible(find.byKey(const ValueKey('details-ai_player')));
    await tester.tap(find.byKey(const ValueKey('details-ai_player')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('factors-ai_player-peace')), findsOneWidget);
    expect(find.text('War age'), findsOneWidget);
    expect(find.text('Sum'), findsOneWidget);
    final result = tester.widget<Text>(find.byKey(const ValueKey('factor-result'))).data!;
    expect(result, contains('→'));
    expect(find.textContaining('Chance: '), findsOneWidget);
  });

  testWidgets('a hard reason is shown as one, and waiting is offered when it passes', (tester) async {
    await open(tester, start(warSince: 25), AiDifficulty.easy);
    await tester.ensureVisible(find.byKey(const ValueKey('details-ai_player')));
    await tester.tap(find.byKey(const ValueKey('details-ai_player')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('factor-veto')), findsOneWidget);
    expect(find.textContaining('only 5 rounds old'), findsWidgets);
    expect(find.byKey(const ValueKey('help-ai_player-peace')), findsOneWidget);
    expect(find.textContaining('Wait '), findsOneWidget);
  });

  testWidgets('the other tabs show the offers and what has happened', (tester) async {
    await open(tester, start(), AiDifficulty.easy);
    await tester.ensureVisible(find.byKey(const ValueKey('details-ai_player')));
    await tester.tap(find.byKey(const ValueKey('details-ai_player')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-ai_player-history')));
    await tester.pumpAndSettle();
    expect(find.textContaining('War since round 10.'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('tab-ai_player-offers')));
    await tester.pumpAndSettle();
    expect(find.text('No open offers between you.'), findsOneWidget);
  });
}
