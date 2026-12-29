// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/deal_builder.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'diplomacy_window.dart';
import 'package:game_ai/internals.dart';

void main() {
  GameState start({
    DiplomaticStatus status = DiplomaticStatus.peace,
    int turn = 30,
    List<Proposal> proposals = const [],
    List<Deal> deals = const [],
    bool aiStronger = true,
  }) {
    final s = GameState(
      map: TileMap(),
      units: [
        UnitFactory.createUnit(UnitType.knight, const Position(x: 2, y: 2), ownerID: 'player'),
        UnitFactory.createUnit(UnitType.archer, const Position(x: 20, y: 20), ownerID: 'third'),
        UnitFactory.createUnit(UnitType.archer, const Position(x: 9, y: 9), ownerID: 'ai_player'),
        if (aiStronger) UnitFactory.createUnit(UnitType.archer, const Position(x: 9, y: 10), ownerID: 'ai_player'),
      ],
      buildings: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: turn,
      // A third player, so that the other is not the last rival (nobody makes deals with the last one).
      playerManager: PlayerManager(players: {
        'player': Player.human(id: 'player', name: 'Player', resources: ResourcesCollection.initial()),
        'ai_player': Player.ai(id: 'ai_player', name: 'AI Opponent', resources: ResourcesCollection.initial()),
        'third': Player.ai(id: 'third', name: 'Third', resources: ResourcesCollection.initial()),
      }),
      currentPlayerId: 'player',
    );
    return s.copyWith(
        diplomacy: s.diplomacy
            .withRelation('player', 'ai_player', Relation(status, since: 10))
            .copyWith(proposals: proposals, deals: deals));
  }

  Future<ProviderContainer> open(WidgetTester tester, GameState state,
      {AiDifficulty level = AiDifficulty.easy, Widget Function(BuildContext)? screen}) async {
    tester.view.physicalSize = const Size(1200, 2600);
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
              builder: screen ??
                  (context) => Center(child: TextButton(onPressed: () => Diplomacy3D.show(context), child: const Text('open')))),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('the builder shows their answer with the numbers, and sends the deal', (tester) async {
    final c = await open(tester, start());
    await unfold(tester, 'ai_player');
    await tap(tester, 'make-deal-ai_player');
    expect(find.byKey(const ValueKey('deal-builder')), findsOneWidget);
    // Nothing chosen yet.
    expect(find.byKey(const ValueKey('deal-problem')), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('deal-send'))).onPressed, isNull);
    await tap(tester, 'give-plus');
    expect(find.byKey(const ValueKey('factor-result')), findsOneWidget);
    expect(find.text('Payment to them'), findsOneWidget);
    expect(find.textContaining('Chance: '), findsOneWidget);
    expect(find.byKey(const ValueKey('deal-voice')), findsOneWidget);
    // Easy takes payments only: a trade is a hard no for it, and can still be sent.
    await tap(tester, 'deal-chip-trade');
    expect(find.byKey(const ValueKey('factor-veto')), findsOneWidget);
    expect(find.textContaining('only takes simple payments'), findsWidgets);
    await tap(tester, 'tgive-plus');
    expect(tester.widget<Text>(find.byKey(const ValueKey('tgive-value'))).data, '6');
    await tap(tester, 'deal-chip-sight');
    await tap(tester, 'deal-send');
    final sent = c.read(gameStateProvider).diplomacy.proposals.single;
    expect((sent.from, sent.to, sent.kind), ('player', 'ai_player', ProposalKind.deal));
    expect(sent.terms!.tradeGiveAmount, 6);
    expect(sent.terms!.sight, isTrue);
    expect(sent.terms!.rounds, 10);
    expect(sent.terms!.give, {ResourceType.iron: 10});
  });

  testWidgets('a right of passage stands alone: ten rounds, the other lasting terms go off, and it is sent', (tester) async {
    final c = await open(tester, start(), level: AiDifficulty.medium);
    await unfold(tester, 'ai_player');
    await tap(tester, 'make-deal-ai_player');
    await tap(tester, 'deal-chip-sight');
    await tap(tester, 'deal-chip-passage');
    expect(tester.widget<FilterChip>(find.byKey(const ValueKey('deal-chip-passage'))).selected, isTrue);
    expect(tester.widget<FilterChip>(find.byKey(const ValueKey('deal-chip-sight'))).selected, isFalse, reason: 'it stands alone');
    expect(find.byKey(const ValueKey('deal-passage-note')), findsOneWidget);
    expect(find.text('Runs for'), findsNothing, reason: 'always ten rounds');
    // Another lasting term takes the passage off again.
    await tap(tester, 'deal-chip-guarantee');
    expect(tester.widget<FilterChip>(find.byKey(const ValueKey('deal-chip-passage'))).selected, isFalse);
    await tap(tester, 'deal-chip-passage');
    await tap(tester, 'deal-send');
    final sent = c.read(gameStateProvider).diplomacy.proposals.single;
    expect(sent.terms!.passage, isTrue);
    expect(sent.terms!.rounds, DealRules.passageRounds);
    expect(sent.terms!.sight || sent.terms!.guarantee || sent.terms!.hasTrade, isFalse);
  });

  testWidgets('between allies there is nothing to open: the chip is off', (tester) async {
    await open(tester, start(status: DiplomaticStatus.alliance), level: AiDifficulty.medium);
    await unfold(tester, 'ai_player');
    await tap(tester, 'make-deal-ai_player');
    expect(tester.widget<FilterChip>(find.byKey(const ValueKey('deal-chip-passage'))).onSelected, isNull);
  });

  testWidgets('terms the rules do not allow are said so, and cannot be sent', (tester) async {
    await open(
      tester,
      start(),
      screen: (context) => Center(
          child: TextButton(
              onPressed: () => DealBuilder.show(context,
                  me: 'player', other: 'ai_player', otherName: 'Computer', initial: const DealTerms(give: {ResourceType.iron: 300})),
              child: const Text('open'))),
    );
    expect(find.byKey(const ValueKey('deal-problem')), findsOneWidget);
    expect(find.textContaining('does not have that much'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('deal-send'))).onPressed, isNull);
  });

  testWidgets('the builder names the current limit: fixed for small stores, a share of a big store', (tester) async {
    await open(
      tester,
      start(),
      screen: (context) => Center(
          child: TextButton(
              onPressed: () => DealBuilder.show(context, me: 'player', other: 'ai_player', otherName: 'Computer'),
              child: const Text('open'))),
    );
    expect(find.text('Up to 300 iron at once'), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
    // 2 000 000 iron: a tenth of it is the limit; the other side holds 10 only.
    final rich = start().updatePlayerResources(
        'player', ResourcesCollection.empty().add(ResourceType.iron, 2000000).add(ResourceType.wood, 50));
    await open(
      tester,
      rich,
      screen: (context) => Center(
          child: TextButton(
              onPressed: () => DealBuilder.show(context, me: 'player', other: 'ai_player', otherName: 'Computer'),
              child: const Text('open'))),
    );
    expect(find.text('Up to 200000 iron at once'), findsOneWidget);
    expect(find.text('Up to 300 iron at once'), findsOneWidget);
    await tap(tester, 'deal-chip-trade');
    expect(find.text('Up to 20 wood a round'), findsOneWidget);
    // A step takes 1/30 of the limit.
    await tap(tester, 'give-plus');
    expect(tester.widget<Text>(find.byKey(const ValueKey('give-value'))).data, '6670');
  });

  testWidgets('"What would help?" offers a payment when they would say no, capped to what you hold', (tester) async {
    await open(tester, start(status: DiplomaticStatus.war));
    await unfold(tester, 'ai_player');
    expect(find.text('Peace with payment'), findsOneWidget);
    await unfold(tester, 'ai_player');
    await tap(tester, 'make-deal-ai_player');
    await tap(tester, 'give-plus');
    expect(find.byKey(const ValueKey('deal-help')), findsOneWidget);
    expect(find.textContaining('Add a payment of'), findsOneWidget);
  });

  testWidgets('an incoming offer shows their words, the terms and what it is worth; Counter opens the builder', (tester) async {
    final offer = Proposal('ai_player', 'player', ProposalKind.deal, 30,
        const DealTerms(rounds: 8).withTrade(ResourceType.wood, 10, ResourceType.food, 6));
    final c = await open(tester, start(proposals: [offer]));
    expect(find.byKey(const ValueKey('deal-offer-ai_player')), findsOneWidget);
    expect(find.byKey(const ValueKey('deal-offer-voice-ai_player')), findsOneWidget);
    expect(find.textContaining('Every round for 8 rounds'), findsOneWidget);
    expect(find.text('Worth to you: +32 resource units'), findsOneWidget);
    expect(find.byKey(const ValueKey('offer-counter-ai_player')), findsOneWidget);
    await tap(tester, 'offer-counter-ai_player');
    expect(find.byKey(const ValueKey('deal-builder')), findsOneWidget);
    // The offer is declined, and the builder starts from the terms turned around: I give 6 food, I get 10 wood.
    expect(c.read(gameStateProvider).diplomacy.proposals, isEmpty);
    expect(tester.widget<Text>(find.byKey(const ValueKey('tgive-value'))).data, '6');
    expect(tester.widget<Text>(find.byKey(const ValueKey('tget-value'))).data, '10');
  });

  testWidgets('accepting an incoming deal starts it', (tester) async {
    final offer = Proposal('ai_player', 'player', ProposalKind.deal, 30, const DealTerms(sight: true, rounds: 10));
    final c = await open(tester, start(proposals: [offer]));
    await tester.ensureVisible(find.text('Accept'));
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    final deals = c.read(gameStateProvider).diplomacy.deals;
    expect(deals.single.terms.sight, isTrue);
    await about(tester, 'ai_player', 'deals');
    expect(find.byKey(const ValueKey('running-deals-ai_player')), findsOneWidget);
  });

  testWidgets('running deals show the time left and can be ended', (tester) async {
    final deal = Deal('player', 'ai_player', const DealTerms(rounds: 12).withTrade(ResourceType.wood, 5, ResourceType.food, 5), 28, 40);
    final c = await open(tester, start(deals: [deal]));
    await about(tester, 'ai_player', 'deals');
    expect(find.byKey(const ValueKey('running-deals-ai_player')), findsOneWidget);
    expect(find.textContaining('10 rounds left'), findsOneWidget);
    await tap(tester, 'end-deal-ai_player');
    final state = c.read(gameStateProvider);
    expect(state.diplomacy.deals, isEmpty);
    expect(state.diplomacy.incidents.single.kind, IncidentKind.dealEnded);
    expect(find.byKey(const ValueKey('running-deals-ai_player')), findsNothing);
  });
}
