// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/stats_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  GameState start({bool withHistory = true}) {
    final city = Building.create(BuildingType.cityCenter, const Position(x: 0, y: 0), ownerID: 'player');
    final farm = Building.create(BuildingType.farm, const Position(x: 1, y: 0), ownerID: 'player');
    final camp = Building.create(BuildingType.lumberCamp, const Position(x: 0, y: 1), ownerID: 'ai_player');
    final aiCity = Building.create(BuildingType.cityCenter, const Position(x: 8, y: 8), ownerID: 'ai_player');
    final state = GameState(
      map: TileMap(),
      units: [
        UnitFactory.createUnit(UnitType.knight, const Position(x: 2, y: 2), ownerID: 'player'),
        UnitFactory.createUnit(UnitType.settler, const Position(x: 3, y: 2), ownerID: 'player'),
        UnitFactory.createUnit(UnitType.archer, const Position(x: 9, y: 9), ownerID: 'ai_player'),
      ],
      buildings: [city, farm, camp, aiCity],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 6,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    if (!withHistory) return state;
    return state.copyWith(history: [
      for (var r = 1; r <= 5; r++)
        RoundStats(round: r, players: {
          'player': PlayerRoundStats(score: 100 + 20 * r, production: 10 + r, army: 20, cities: 1),
          'ai_player': PlayerRoundStats(score: 150 + 5 * r, production: 12, army: 30 - r, cities: 1),
        }),
    ]);
  }

  Future<void> open(WidgetTester tester, GameState state,
      {Size size = const Size(390, 844), double textScale = 1, StatsTab? on = StatsTab.overview}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(onPressed: () => Stats3D.show(context, tab: on), child: const Text('open')),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester, StatsTab t) async {
    final finder = find.byKey(ValueKey('stats-tab-${t.name}'));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('a computer player\'s level is named once: "Adaptive AI", "Hard AI", not "Adaptive AI AI"', (tester) async {
    final state = start().copyWith(aiLevels: {'ai_player': AiDifficulty.hard.name});
    await open(tester, state);
    expect(find.text('Adaptive AI'), findsOneWidget);
    expect(find.textContaining('AI AI'), findsNothing);
    expect(find.text('Human player'), findsOneWidget);
  });

  testWidgets('the overview ranks everyone and splits your score into its parts', (tester) async {
    final state = start();
    await open(tester, state);
    expect(find.text('Empire'), findsOneWidget);
    expect(find.text('Statistics · Round ${state.turn}'), findsOneWidget);
    expect(find.text('RANKING · TOTAL SCORE'), findsOneWidget);
    expect(find.text('change since round 4'), findsOneWidget);
    final me = StatsService.of(state, 'player');
    expect(find.textContaining('(you)'), findsOneWidget);
    for (final c in ScoreCategory.values) {
      expect(find.text(Stats3D.categoryName(c)), findsWidgets);
    }
    expect(find.text('${me.score[ScoreCategory.cities]}'), findsOneWidget);
  });

  testWidgets('the Events tab is there only in a game with events', (tester) async {
    await open(tester, start());
    expect(find.byKey(const ValueKey('stats-tab-events')), findsNothing);
  });

  testWidgets('with events on the Events tab shows what is coming and what happened', (tester) async {
    final s = EventRules.forceStart(start().copyWith(eventFrequency: EventFrequency.normal, turn: 70), EventKind.richHarvest);
    await open(tester, s);
    await tab(tester, StatsTab.events);
    expect(tester.takeException(), isNull);
    expect(find.text('SO FAR'), findsOneWidget);
    expect(find.textContaining('A rich harvest began'), findsOneWidget);
  });

  testWidgets('every tab shows on a phone without overflowing', (tester) async {
    await open(tester, start());
    for (final t in StatsTab.values.where((t) => t != StatsTab.events)) {
      await tab(tester, t);
      expect(tester.takeException(), isNull, reason: t.name);
    }
    await tab(tester, StatsTab.economy);
    expect(find.text('Your wood production'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('stats-resource-food')));
    await tester.pumpAndSettle();
    expect(find.text('Your food production'), findsOneWidget);
    await tab(tester, StatsTab.timeline);
    expect(find.text('SHARE OF SCORE'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('stats-metric-army')));
    await tester.pumpAndSettle();
    expect(find.text('SHARE OF ARMY'), findsOneWidget);
  });

  testWidgets('a small phone with large text still fits every tab', (tester) async {
    await open(tester, start(), size: const Size(360, 740), textScale: 2);
    for (final t in StatsTab.values.where((t) => t != StatsTab.events)) {
      await tab(tester, t);
      expect(tester.takeException(), isNull, reason: t.name);
    }
  });

  testWidgets('an old save without a history says why and starts after one round', (tester) async {
    final old = start(withHistory: false);
    await open(tester, old);
    await tab(tester, StatsTab.timeline);
    expect(find.textContaining('older than the statistics'), findsOneWidget);
    // One recorded round plus "now" is already a line.
    await open(tester, TurnService.withRoundStats(old, old.turn).copyWith(turn: old.turn + 1));
    await tab(tester, StatsTab.timeline);
    expect(find.text('SHARE OF SCORE'), findsOneWidget);
    expect(find.text('Now · round ${old.turn + 1}'), findsOneWidget);
  });

  testWidgets('on a wide screen the ranking stays beside the tabs', (tester) async {
    await open(tester, start(), size: const Size(1280, 800));
    expect(find.text('RANKING · TOTAL SCORE'), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-tab-overview')), findsNothing);
    expect(find.text('Your wood production'), findsOneWidget, reason: 'economy opens beside the ranking');
    await tab(tester, StatsTab.military);
    expect(find.text('ARMY · BY STRENGTH'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
