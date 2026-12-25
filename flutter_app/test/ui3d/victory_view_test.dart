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

  testWidgets('a captured capital counts down on the tab, on both sides', (tester) async {
    var state = world(rivals: 2, mine: 2);
    final mine = state.buildings.first, theirs = state.buildings.lastWhere((x) => x.ownerID == 'ai_2');
    state = state.copyWith(capitals: {'player': mine.id, 'ai_2': theirs.id});
    state = CombatRules.captureBuilding(state, mine, 'ai_player');
    state = CombatRules.captureBuilding(state, theirs, 'player');
    await open(tester, state);
    expect(find.text('Your capital is taken'), findsOneWidget);
    expect(find.text('You hold the capital of Rival 2'), findsOneWidget);
    expect(find.textContaining('16 rounds'), findsWidgets);
    expect(find.textContaining('its captured capital is held for 15 rounds'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a countdown between others is told only without fog of war', (tester) async {
    for (final fog in [false, true]) {
      var state = world(rivals: 3, mine: 1);
      final theirs = state.buildings.lastWhere((x) => x.ownerID == 'ai_2');
      // A settler keeps the loser in the game, and so in the ranking.
      state = state.copyWith(
          capitals: {'ai_2': theirs.id},
          units: [UnitFactory.createUnit(UnitType.settler, const Position(x: 40, y: 40), ownerID: 'ai_2')]);
      state = CombatRules.captureBuilding(state, theirs, 'ai_player').copyWith(fogOfWar: fog);
      // Tall enough for the box and every row.
      await open(tester, state, size: const Size(390, 1400));
      expect(find.textContaining('holds the capital of Rival 2'), fog ? findsNothing : findsOneWidget);
      expect(find.textContaining('capital lost'), fog ? findsNothing : findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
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
    expect(find.text('Round ${mission.turn} of 80'), findsOneWidget);
    expect(find.text('AGAINST YOU'), findsOneWidget);
    expect(find.text('Robbers'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a mission lists only those at war: not the ones to ally with, and the main enemy of Alesia', (tester) async {
    final neighbours =
        ScenarioStart.build(Campaign.byId('foundations_07')!.resolve(const GameSetup()), worldSeed: 1).state;
    await open(tester, neighbours);
    expect(find.text('AGAINST YOU'), findsNothing);
    final alesia = ScenarioStart.build(Campaign.byId('caesar_20')!.resolve(const GameSetup()), worldSeed: 1).state;
    final enemies = [
      for (final id in alesia.activePlayerIds)
        if (DiplomacyRules.atWar(alesia, alesia.currentPlayerId, id)) id,
    ];
    expect(enemies.length, greaterThan(1));
    await tester.pumpWidget(const SizedBox());
    await open(tester, alesia, size: const Size(390, 2000));
    for (final id in enemies) {
      expect(find.byKey(ValueKey('victory-row-$id')), findsOneWidget);
    }
  });

  testWidgets('with few rivals left only the alliance that can be made is offered', (tester) async {
    await open(tester, world(rivals: 2));
    await tester.tap(find.byKey(const ValueKey('victory-path-alliance')));
    await tester.pumpAndSettle();
    expect(find.text('Allies: 0 of 1 possible'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await open(tester, world());
    await tester.tap(find.byKey(const ValueKey('victory-path-alliance')));
    await tester.pumpAndSettle();
    expect(find.text('No alliance possible'), findsOneWidget);
  });

  testWidgets('on a phone held sideways the ways and the filter scroll with the list', (tester) async {
    await open(tester, world(rivals: 34), size: const Size(667, 375));
    expect(tester.takeException(), isNull);
    final list = find.ancestor(of: find.byKey(const ValueKey('victory-filter-all')), matching: find.byType(ListView));
    expect(list, findsOneWidget);
    expect(tester.getSize(list).height, greaterThan(150));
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
