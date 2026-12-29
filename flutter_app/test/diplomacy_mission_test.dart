// The diplomacy window of a side that never negotiates (a side of a mission with a role): one quiet line instead of
// forecasts and offers, and nothing about what it thinks.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'diplomacy_window.dart';

void main() {
  GameState start(DiplomaticStatus status, {bool mission = true}) {
    final state = GameState(
      map: TileMap(),
      units: [
        UnitFactory.createUnit(UnitType.knight, const Position(x: 2, y: 2), ownerID: 'player'),
        UnitFactory.createUnit(UnitType.archer, const Position(x: 9, y: 9), ownerID: 'ai_player'),
      ],
      buildings: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 30,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    return state.copyWith(
        diplomacy: state.diplomacy.withRelation('player', 'ai_player', Relation(status, since: 1)),
        scenario: mission ? const ScenarioState(id: 'test.sides', factionOf: {}, seats: {'ai_player': SeatRole.directed}) : null);
  }

  Future<void> open(WidgetTester tester, GameState state) async {
    tester.view.physicalSize = const Size(1200, 2600);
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
                      child: TextButton(onPressed: () => Diplomacy3D.show(context), child: const Text('open')))))),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await unfold(tester, 'ai_player');
    await tester.tap(find.byKey(const ValueKey('details-ai_player')));
    await tester.pumpAndSettle();
  }

  Finder key(String name) => find.byKey(ValueKey(name));

  testWidgets('at war: no forecast, no offer, no opinion, only the line', (tester) async {
    await open(tester, start(DiplomaticStatus.war));
    expect(key('no-talks-ai_player'), findsOneWidget);
    for (final gone in ['offer-peace', 'make-deal', 'forecast-ai_player-peace', 'opinion-bar-ai_player']) {
      expect(key(gone.contains('ai_player') ? gone : '$gone-ai_player'), findsNothing, reason: gone);
    }
    expect(key('tab-ai_player-reasons'), findsNothing);
    expect(key('tab-ai_player-offers'), findsNothing);
    expect(key('tab-ai_player-history'), findsOneWidget);
  });

  testWidgets('at peace war can still be declared, and an ally can still be left', (tester) async {
    await open(tester, start(DiplomaticStatus.peace));
    expect(key('declare-war-ai_player'), findsOneWidget);
    for (final gone in ['offer-pact', 'offer-alliance', 'make-deal']) {
      expect(key('$gone-ai_player'), findsNothing, reason: gone);
    }
    await tester.pumpWidget(const SizedBox());
    await open(tester, start(DiplomaticStatus.alliance));
    expect(key('leave-alliance-ai_player'), findsOneWidget);
    expect(key('make-deal-ai_player'), findsNothing);
  });

  testWidgets('a free computer side is offered what it always was', (tester) async {
    await open(tester, start(DiplomaticStatus.war, mission: false));
    expect(key('no-talks-ai_player'), findsNothing);
    expect(key('offer-peace-ai_player'), findsOneWidget);
    expect(key('make-deal-ai_player'), findsOneWidget);
    expect(key('tab-ai_player-reasons'), findsOneWidget);
  });
}
