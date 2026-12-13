// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/hud/weather_report.dart';
import 'package:flutter_city_frontend/widgets/new_game_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/models/game/player_manager.dart';

Position pos(int x, int y) => Position(x: x, y: y);

GameState world({int turn = 70, List<Building> extra = const []}) => GameState.empty().copyWith(
      map: TileMap(seed: 3),
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
      turn: turn,
      eventFrequency: EventFrequency.wild,
      buildings: [Building.create(BuildingType.cityCenter, pos(0, 0), ownerID: 'player'), ...extra],
    );

/// A round in which a drought is announced (not yet settled for [certain] false).
GameState droughtIn(GameState s, {required bool certain}) {
  for (var t = 62; t < 400; t++) {
    final f = EventRules.upcoming(s.copyWith(turn: t), 'player');
    if (f.any((x) => x.kind == EventKind.drought && x.certain == certain && (!certain || x.happens))) {
      return s.copyWith(turn: t);
    }
  }
  throw StateError('no drought');
}

Widget host(Widget child) => MaterialApp(
      theme: HudStyle.theme(ThemeData.dark()),
      home: Scaffold(body: SingleChildScrollView(child: SizedBox(width: 420, child: child))),
    );

void main() {
  setUp(() => GameRng.seed(1));

  group('weather report', () {
    testWidgets('a coming drought: a high chance, then sure; the numbers; nothing for off', (tester) async {
      final far = droughtIn(world(), certain: false);
      final looked = <Position>[];
      await tester.pumpWidget(host(WeatherSection(state: far, me: 'player', onLookAt: looked.add, onBuild: (_, __) {})));
      expect(find.textContaining('WEATHER ·'), findsOneWidget);
      expect(find.text('Drought'), findsOneWidget);
      expect(find.text('High chance'), findsOneWidget);
      expect(find.textContaining('Food −40% for 6 rounds'), findsOneWidget);

      final sure = droughtIn(world(), certain: true);
      await tester.pumpWidget(host(WeatherSection(state: sure, me: 'player', onLookAt: looked.add, onBuild: (_, __) {})));
      expect(find.text('It is coming'), findsOneWidget);
      expect(find.byKey(const ValueKey('weather-decide')), findsOneWidget);

      final off = sure.copyWith(eventFrequency: EventFrequency.off);
      expect(WeatherSection.hasNews(off, 'player'), isFalse);
      expect(WeatherSection.count(off, 'player'), 0);
    });

    testWidgets('"what you can do" lists only what is possible; what is missing only if nothing helps', (tester) async {
      final sure = droughtIn(world(), certain: true);
      // No market, no big city: nothing possible, so the missing things are named.
      await tester.pumpWidget(host(WeatherSection(state: sure, me: 'player', onLookAt: (_) {}, onBuild: (_, __) {})));
      expect(find.textContaining('Needs a city of level 5'), findsOneWidget);
      expect(find.textContaining('Needs the technology Trade'), findsOneWidget);
      expect(find.text('Show me'), findsNothing);

      // With a market it is the only thing shown, with a "Show me".
      final market = world(extra: [Building.create(BuildingType.market, pos(1, 1), ownerID: 'player')]);
      final withMarket = droughtIn(market, certain: true);
      final looked = <Position>[];
      await tester.pumpWidget(host(WeatherSection(state: withMarket, me: 'player', onLookAt: looked.add, onBuild: (_, __) {})));
      expect(find.text('Trade for food at the market'), findsOneWidget);
      expect(find.textContaining('Needs a city'), findsNothing);
      await tester.tap(find.text('Show me'));
      expect(looked, [pos(1, 1)]);
    });

    testWidgets('a plague card offers to build housing: "Build" reports the city', (tester) async {
      GameState? plagueRound;
      for (var t = 40; t < 400 && plagueRound == null; t++) {
        final s = world(turn: t);
        if (EventRules.upcoming(s, 'player').any((f) => f.kind == EventKind.plague && !f.calledOff)) plagueRound = s;
      }
      final built = <(BuildingType, Position)>[];
      await tester.pumpWidget(host(WeatherSection(
          state: plagueRound!, me: 'player', onLookAt: (_) {}, onBuild: (t, p) => built.add((t, p)))));
      expect(find.text('Plague'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('advice-build-buildHousing')));
      expect(built, [(BuildingType.housing, pos(0, 0))]);
    });

    testWidgets('the round report holds the weather and counts it', (tester) async {
      final s = droughtIn(world(), certain: true);
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData.dark()),
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 700,
            child: RoundReportView(
              report: RoundReport(s.turn, 'player', const []),
              onLookAt: (_) {},
              onClose: () {},
              weatherCount: WeatherSection.count(s, 'player'),
              weather: WeatherSection(state: s, me: 'player', onLookAt: (_) {}, onBuild: (_, __) {}),
            ),
          ),
        ),
      ));
      expect(find.textContaining('weather'), findsWidgets);
      expect(find.text('Nothing happened to you.'), findsNothing);
      expect(find.text('Drought'), findsOneWidget);
    });
  });

  group('windows', () {
    testWidgets('the decision window offers buy, build and sit out, and returns the choice', (tester) async {
      final s = droughtIn(world(extra: [Building.create(BuildingType.market, pos(1, 1), ownerID: 'player')]), certain: true);
      final f = EventRules.pendingDecision(s, 'player')!;
      String? result;
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData.dark()),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showDroughtDecision(context, s, 'player', f),
            child: const Text('open'),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('A drought is coming'), findsOneWidget);
      expect(find.text('Buy food at the market'), findsOneWidget);
      expect(find.text('Build the granary'), findsOneWidget);
      expect(find.text('Sit it out'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('decide-sit')));
      await tester.pumpAndSettle();
      expect(result, 'sitOut');
    });

    testWidgets('without a market "buy" is not possible', (tester) async {
      final s = droughtIn(world(), certain: true);
      final f = EventRules.pendingDecision(s, 'player')!;
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData.dark()),
        home: Builder(builder: (context) => TextButton(onPressed: () => showDroughtDecision(context, s, 'player', f), child: const Text('open'))),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('decide-buy'))).onPressed, isNull);
      expect(find.textContaining('Needs a market'), findsOneWidget);
    });

    testWidgets('the find dialog says what was found and the era', (tester) async {
      final s = world();
      final entry = EventLogEntry(round: s.turn, kind: EventKind.find, player: 'player', phase: 'found', detail: 'medicine', amount: 1);
      await tester.pumpWidget(MaterialApp(
        theme: HudStyle.theme(ThemeData.dark()),
        home: Builder(builder: (context) => TextButton(onPressed: () => showFindDialog(context, s, 'player', entry), child: const Text('open'))),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('You found: Medicine (Era 1)'), findsOneWidget);
      expect(find.textContaining('A gap in your tree: Writing is still missing'), findsOneWidget);
    });

    testWidgets('the history lists what happened', (tester) async {
      var s = EventRules.forceStart(world(), EventKind.richHarvest);
      s = EventRules.forceStart(s, EventKind.drought);
      await tester.pumpWidget(host(EventHistory(state: s, me: 'player')));
      expect(find.textContaining('A rich harvest began'), findsOneWidget);
      expect(find.textContaining('A mild drought began').evaluate().length + find.textContaining('A drought began').evaluate().length, 1);
    });
  });

  testWidgets('the new game dialog has the random events option, off by default', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    GameSetup? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await NewGameDialog.show(context, const GameSetup(levels: ['easy'])),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('events-help'))).data, startsWith('Off'));
    await tester.ensureVisible(find.text('Wild'));
    await tester.tap(find.text('Wild'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(result!.events, EventFrequency.wild);
  });
}
