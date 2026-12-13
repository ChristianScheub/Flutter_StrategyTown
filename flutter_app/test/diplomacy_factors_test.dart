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
    // The forecast needs the plan of an AI that plays a doctrine, and none has played a round here: take the level without one.
    notifier.setAiPlayerProfile('ai_player', level.profile.copyWith(style: StyleMode.neutral));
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

  group('deep diplomacy', () {
    GameState deep({bool treaty = false}) {
      var s = start(turn: 30, warSince: 10).copyWith(diplomacyDeep: true);
      s = s.copyWith(diplomacy: s.diplomacy.withRelation(
          'player',
          'ai_player',
          treaty
              ? const Relation(DiplomaticStatus.peace, since: 20, lockUntil: 22)
              : const Relation(DiplomaticStatus.war, since: 10)));
      return s.copyWith(diplomacy: s.diplomacy.copyWith(incidents: [
        const Incident(IncidentKind.cityTaken, 'player', 'ai_player', 28),
        const Incident(IncidentKind.allianceLeft, 'player', 'ai_player', 25),
      ]));
    }

    testWidgets('the card shows the opinion bar, the reputation and the history of incidents', (tester) async {
      await open(tester, deep(), AiDifficulty.medium);
      expect(find.byKey(const ValueKey('reputation')), findsOneWidget);
      expect(find.byKey(const ValueKey('opinion-bar-ai_player')), findsOneWidget);
      expect(find.textContaining('Opinion of you: '), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('details-ai_player')));
      await tester.tap(find.byKey(const ValueKey('details-ai_player')));
      await tester.pumpAndSettle();
      // Reasons: the opinion table with the incidents that still count.
      expect(find.byKey(const ValueKey('opinion-ai_player')), findsOneWidget);
      expect(find.textContaining('City conquered'), findsOneWidget);
      expect(find.textContaining('Alliance left'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tab-ai_player-history')));
      await tester.pumpAndSettle();
      expect(find.textContaining('You took a city of'), findsOneWidget);
      expect(find.textContaining('You left the alliance with'), findsOneWidget);
    });

    testWidgets('a classic game shows none of it', (tester) async {
      await open(tester, start(), AiDifficulty.medium);
      expect(find.byKey(const ValueKey('reputation')), findsNothing);
      expect(find.byKey(const ValueKey('opinion-bar-ai_player')), findsNothing);
    });

    testWidgets('Very easy keeps no opinions', (tester) async {
      await open(tester, deep(), AiDifficulty.veryEasy);
      expect(find.text('Keeps no opinions'), findsOneWidget);
    });

    testWidgets('the war question names the reputation, the missing reason and the reactions', (tester) async {
      await open(tester, deep(treaty: true), AiDifficulty.medium);
      final button = find.widgetWithText(OutlinedButton, 'Declare war');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('war-dialog')), findsOneWidget);
      expect(find.byKey(const ValueKey('war-outlook')), findsOneWidget);
      final outlook = WarOutlook.of(deep(treaty: true), 'player', 'ai_player');
      expect(outlook.breaksTreaty, isTrue);
      expect(outlook.reputationChange, -10);
      expect(find.text('\u221210'), findsWidgets);
      expect(find.byKey(const ValueKey('war-outlook-cause')), findsOneWidget);
      expect(find.byKey(const ValueKey('war-outlook-ai_player')), findsOneWidget);
    });
  });
}
