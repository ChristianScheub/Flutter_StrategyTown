// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/ui3d/hud/diplomacy_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import '../diplomacy_window.dart';
import 'package:game_ai/internals.dart';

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
    final notifier = container.read(gameStateProvider.notifier);
    notifier.loadGameState(state);
    // The forecast needs the plan of an AI that plays a doctrine, and none has played a round here: take the level without one.
    notifier.setAiProfile(AiDifficulty.easy.profile.copyWith(style: StyleMode.neutral));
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
    expect(find.text('PEACE · 1'), findsOneWidget);
    expect(find.text('AT WAR · 0'), findsOneWidget);
    await unfold(tester, 'ai_player');
    expect(find.text('Declare war'), findsOneWidget);
    expect(find.text('Offer pact'), findsOneWidget);
  });

  testWidgets('declaring war asks first; cancel keeps the peace', (tester) async {
    final container = await open(tester, start());
    await unfold(tester, 'ai_player');
    await tester.tap(find.text('Declare war'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('war-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('war-cancel')));
    await tester.pumpAndSettle();
    expect(container.read(gameStateProvider).diplomacy.status('player', 'ai_player'), DiplomaticStatus.peace);
  });

  testWidgets('declaring war changes the state through the controller', (tester) async {
    final container = await open(tester, start());
    await unfold(tester, 'ai_player');
    await tester.tap(find.text('Declare war'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('war-confirm')));
    await tester.pumpAndSettle();
    final state = container.read(gameStateProvider);
    expect(state.diplomacy.status('player', 'ai_player'), DiplomaticStatus.war);
    // The country moved to the other group and stays unfolded.
    expect(find.text('AT WAR · 1'), findsOneWidget);
    expect(find.text('War'), findsOneWidget);
    expect(find.text('Offer peace'), findsOneWidget);
  });

  testWidgets('offers to you come first and can be declined', (tester) async {
    final container = await open(tester, start(offers: const [Proposal('ai_player', 'player', ProposalKind.pact, 2)]));
    expect(find.text('Offers · 1'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();
    expect(container.read(gameStateProvider).diplomacy.proposals, isEmpty);
    expect(find.text('Accept'), findsNothing);
    expect(find.text('No offers to you'), findsOneWidget);
  });

  testWidgets('fits a phone and the buttons are big enough to tap', (tester) async {
    await open(tester, start(offers: const [Proposal('ai_player', 'player', ProposalKind.alliance, 2)]),
        size: const Size(390, 844));
    expect(tester.takeException(), isNull);
    void tall(Finder f, String what) => expect(tester.getSize(f).height, greaterThanOrEqualTo(44), reason: what);
    Finder button(String label) => find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>());
    for (final label in ['Accept', 'Counter', 'Decline']) {
      tall(button(label), label);
    }
    for (final tab in ['offers', 'countries', 'world']) {
      tall(find.byKey(ValueKey('diplomacy-tab-$tab')), tab);
    }
    await tapShown(tester, 'diplomacy-tab-countries');
    tall(find.byKey(const ValueKey('diplomacy-search')), 'search');
    tall(find.byKey(const ValueKey('group-peace')), 'group');
    tall(find.byKey(const ValueKey('country-ai_player')), 'row');
    await unfold(tester, 'ai_player');
    for (final label in ['Declare war', 'Offer pact', 'Offer alliance', 'Make a deal']) {
      if (button(label).evaluate().isNotEmpty) tall(button(label), label);
    }
    tall(button('Declare war'), 'Declare war');
    expect(tester.takeException(), isNull);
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
    await tapShown(tester, 'diplomacy-tab-world');
    expect(find.text('BETWEEN THE OTHERS · 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('War'), findsWidgets);
  });

  testWidgets('an offer says what it means, when it expires and who makes it', (tester) async {
    await open(tester, start(offers: const [Proposal('ai_player', 'player', ProposalKind.pact, 3)]));
    expect(find.textContaining('No attacks for 10 rounds, then peace. Expires at the end of this round.'), findsOneWidget);
    expect(find.textContaining('at war with nobody'), findsOneWidget);
  });

  testWidgets('a war shows since when, and the AI\'s answer to peace is forecast', (tester) async {
    final s = start();
    final atWar = s.copyWith(
        turn: 20,
        diplomacy: s.diplomacy.withRelation('player', 'ai_player', const Relation(DiplomaticStatus.war, since: 15)));
    await open(tester, atWar);
    await unfold(tester, 'ai_player');
    expect(find.text('War since round 15.'), findsOneWidget);
    // The war is 5 rounds old: the AI never makes peace that early.
    expect(find.text('Peace: likely no · the war is only 5 rounds old'), findsOneWidget);
  });

  testWidgets('a pact shows until when', (tester) async {
    final s = start();
    final pact = s.copyWith(
        turn: 8, diplomacy: s.diplomacy.withRelation('player', 'ai_player', const Relation(DiplomaticStatus.pact, since: 5)));
    await open(tester, pact);
    await unfold(tester, 'ai_player');
    expect(find.text('Pact until round 15 (7 rounds left), then peace.'), findsOneWidget);
  });

  testWidgets('declaring war lists what follows from it', (tester) async {
    await open(tester, start());
    await unfold(tester, 'ai_player');
    await tester.tap(find.text('Declare war'));
    await tester.pumpAndSettle();
    expect(find.text('Their allies'), findsOneWidget);
    expect(find.text('none'), findsOneWidget);
    expect(find.text('theirs 1 · yours 1'), findsOneWidget);
  });

  /// The same two countries and two more, so that there is something to search and to group.
  GameState four({List<Proposal> offers = const []}) {
    var state = start(offers: offers);
    state = state.copyWith(
      playerManager: state.playerManager
          .addPlayer(Player.ai(id: 'a2', name: 'Norway', resources: ResourcesCollection.initial()))
          .addPlayer(Player.ai(id: 'a3', name: 'Poland', resources: ResourcesCollection.initial())),
      units: [
        ...state.units,
        UnitFactory.createUnit(UnitType.archer, const Position(x: 12, y: 2), ownerID: 'a2'),
        UnitFactory.createUnit(UnitType.archer, const Position(x: 14, y: 2), ownerID: 'a3'),
      ],
    );
    return state;
  }

  testWidgets('the window opens on the offers when one waits, else on the countries', (tester) async {
    await open(tester, start(offers: const [Proposal('ai_player', 'player', ProposalKind.pact, 3)]));
    expect(find.byKey(const ValueKey('offer-ai_player-pact')), findsOneWidget);
    expect(find.byKey(const ValueKey('diplomacy-search')), findsNothing);
  });

  testWidgets('two offers of one player: every button answers its own card', (tester) async {
    const offers = [
      Proposal('ai_player', 'player', ProposalKind.pact, 3),
      Proposal('ai_player', 'player', ProposalKind.alliance, 3),
    ];
    var container = await open(tester, four(offers: offers), size: const Size(390, 844));
    Finder on(String card, String key) =>
        find.descendant(of: find.byKey(ValueKey(card)), matching: find.byKey(ValueKey(key)));
    Future<void> press(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    // Declining the second card leaves the first.
    await press(on('offer-ai_player-alliance', 'offer-decline-ai_player'));
    expect([for (final p in container.read(gameStateProvider).diplomacy.proposals) p.kind], [ProposalKind.pact]);

    // Accepting the second card makes an alliance, not the pact of the first.
    await tester.pumpWidget(const SizedBox());
    container = await open(tester, four(offers: offers), size: const Size(390, 844));
    await press(on('offer-ai_player-alliance', 'offer-accept-ai_player'));
    expect(container.read(gameStateProvider).diplomacy.status('player', 'ai_player'), DiplomaticStatus.alliance);
  });

  testWidgets('the search finds a country, and tapping it unfolds it in its group', (tester) async {
    await open(tester, four(), size: const Size(390, 844));
    await tester.enterText(find.byKey(const ValueKey('diplomacy-search')), 'pol');
    await tester.pumpAndSettle();
    expect(find.text('1 of 3'), findsOneWidget);
    expect(find.byKey(const ValueKey('country-a2')), findsNothing);
    expect(find.byKey(const ValueKey('group-war')), findsNothing);
    await tapShown(tester, 'country-a3');
    expect(find.byKey(const ValueKey('country-card-a3')), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('diplomacy-search'))).controller!.text, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a search without a match says so and can be cleared', (tester) async {
    await open(tester, four());
    await tester.enterText(find.byKey(const ValueKey('diplomacy-search')), 'atlantis');
    await tester.pumpAndSettle();
    expect(find.text('No country matches “atlantis”'), findsOneWidget);
    expect(find.text('Searched all 3 countries, in every group.'), findsOneWidget);
    await tapShown(tester, 'diplomacy-search-reset');
    expect(find.byKey(const ValueKey('country-a2')), findsOneWidget);
  });

  testWidgets('only one country is unfolded, and a group can be folded', (tester) async {
    await open(tester, four());
    await tapShown(tester, 'country-a2');
    await tapShown(tester, 'country-a3');
    expect(find.byKey(const ValueKey('country-card-a2')), findsNothing);
    expect(find.byKey(const ValueKey('country-card-a3')), findsOneWidget);
    await tapShown(tester, 'country-close-a3');
    expect(find.byKey(const ValueKey('country-card-a3')), findsNothing);
    await tapShown(tester, 'group-peace');
    expect(find.byKey(const ValueKey('country-a2')), findsNothing);
  });

  testWidgets('what you offered stands under "Sent by you" and leads to the country', (tester) async {
    await open(tester, four(offers: const [Proposal('player', 'a3', ProposalKind.pact, 3)]));
    await tapShown(tester, 'diplomacy-tab-offers');
    expect(find.text('SENT BY YOU · 1'), findsOneWidget);
    expect(find.text('You offered: Non-aggression pact'), findsOneWidget);
    await tapShown(tester, 'sent-a3-pact');
    expect(find.byKey(const ValueKey('country-card-a3')), findsOneWidget);
    expect(find.text('Pact offered'), findsOneWidget);
  });

  testWidgets('a search result of the country that is unfolded already keeps it unfolded', (tester) async {
    await open(tester, four(), size: const Size(390, 844));
    await tapShown(tester, 'country-a3');
    await tester.enterText(find.byKey(const ValueKey('diplomacy-search')), 'pol');
    await tester.pumpAndSettle();
    await tapShown(tester, 'country-a3');
    expect(find.byKey(const ValueKey('country-card-a3')), findsOneWidget);
  });

  testWidgets('Escape closes the window also after the search was used', (tester) async {
    Future<void> escape() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }

    for (final leave in ['clear', 'result', 'submit']) {
      await tester.pumpWidget(const SizedBox());
      await open(tester, four(), size: const Size(390, 844));
      await tester.enterText(find.byKey(const ValueKey('diplomacy-search')), 'pol');
      await tester.pumpAndSettle();
      if (leave == 'clear') await tapShown(tester, 'diplomacy-search-clear');
      if (leave == 'result') await tapShown(tester, 'country-a3');
      if (leave == 'submit') {
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
      }
      await escape();
      expect(find.text('Diplomacy'), findsNothing, reason: leave);
    }
  });

  testWidgets('one alliance offer to a group of two is one entry', (tester) async {
    var state = four(offers: const [
      Proposal('player', 'a2', ProposalKind.alliance, 3),
      Proposal('player', 'a3', ProposalKind.alliance, 3),
    ]);
    state = state.copyWith(
        diplomacy: state.diplomacy.withRelation('a2', 'a3', const Relation(DiplomaticStatus.alliance, since: 1)));
    await open(tester, state);
    await tapShown(tester, 'diplomacy-tab-offers');
    expect(find.text('SENT BY YOU · 1'), findsOneWidget);
    expect(find.text('Poland must agree too'), findsOneWidget);
  });
}
