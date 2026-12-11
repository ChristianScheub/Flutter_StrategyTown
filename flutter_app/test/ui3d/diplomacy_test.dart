// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  GameState start({List<Proposal> offers = const []}) {
    final state = GameState(
      map: TileMap(),
      units: [
        UnitFactory.createUnit(UnitType.knight, const Position(x: 2, y: 2), ownerID: 'player'),
        UnitFactory.createUnit(UnitType.archer, const Position(x: 9, y: 9), ownerID: 'ai_player'),
      ],
      buildings: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 3,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    return state.copyWith(diplomacy: state.diplomacy.copyWith(proposals: offers));
  }

  Future<ProviderContainer> open(WidgetTester tester, GameState state, {Size size = const Size(1200, 900)}) async {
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
              child: TextButton(onPressed: () => Diplomacy3D.show(context), child: const Text('open')),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('shows every other player with where you stand', (tester) async {
    await open(tester, start());
    expect(find.text('Diplomacy'), findsOneWidget);
    final ai = start().playerManager.getPlayer('ai_player')!.name;
    expect(find.text(ai), findsOneWidget);
    expect(find.text('Peace'), findsOneWidget);
    expect(find.text('Declare war'), findsOneWidget);
    expect(find.text('Offer pact'), findsOneWidget);
  });

  testWidgets('declaring war asks first; cancel keeps the peace', (tester) async {
    final container = await open(tester, start());
    await tester.tap(find.text('Declare war'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('war-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('war-cancel')));
    await tester.pumpAndSettle();
    expect(container.read(gameStateProvider).diplomacy.status('player', 'ai_player'), DiplomaticStatus.peace);
  });

  testWidgets('declaring war changes the state through the controller', (tester) async {
    final container = await open(tester, start());
    await tester.tap(find.text('Declare war'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('war-confirm')));
    await tester.pumpAndSettle();
    final state = container.read(gameStateProvider);
    expect(state.diplomacy.status('player', 'ai_player'), DiplomaticStatus.war);
    expect(find.text('War'), findsOneWidget);
    expect(find.text('Offer peace'), findsOneWidget);
  });

  testWidgets('offers to you come first and can be declined', (tester) async {
    final container = await open(tester, start(offers: const [Proposal('ai_player', 'player', ProposalKind.pact, 2)]));
    expect(find.text('Offers to you'.toUpperCase()), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();
    expect(container.read(gameStateProvider).diplomacy.proposals, isEmpty);
    expect(find.text('Accept'), findsNothing);
  });

  testWidgets('fits a phone and the buttons are big enough to tap', (tester) async {
    await open(tester, start(offers: const [Proposal('ai_player', 'player', ProposalKind.alliance, 2)]),
        size: const Size(390, 844));
    expect(tester.takeException(), isNull);
    for (final label in ['Accept', 'Decline', 'Declare war']) {
      final box = tester.getSize(find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>()));
      expect(box.height, greaterThanOrEqualTo(44), reason: label);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Diplomacy'), findsNothing);
  });

  testWidgets('long names of two others at war still fit a phone', (tester) async {
    var state = start();
    state = state.copyWith(
      playerManager: state.playerManager
          .addPlayer(Player.ai(id: 'a2', name: 'The Northern Confederation', resources: ResourcesCollection.initial()))
          .addPlayer(
              Player.ai(id: 'a3', name: 'United River Clans of the East', resources: ResourcesCollection.initial())),
      units: [
        ...state.units,
        UnitFactory.createUnit(UnitType.archer, const Position(x: 12, y: 2), ownerID: 'a2'),
        UnitFactory.createUnit(UnitType.archer, const Position(x: 14, y: 2), ownerID: 'a3'),
      ],
    );
    state = DiplomacyRules.declareWar(state, 'a2', 'a3').state;
    await open(tester, state, size: const Size(390, 844));
    await tester.scrollUntilVisible(find.text('BETWEEN THE OTHERS'), 200);
    expect(tester.takeException(), isNull);
    expect(find.text('War'), findsWidgets);
  });
}
