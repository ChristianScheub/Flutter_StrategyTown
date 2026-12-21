// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/round_report.dart';
import 'package:flutter_city_frontend/ui3d/hud/weather_report.dart';
import 'package:flutter_city_frontend/ui3d/render/event_marks.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_city_frontend/services/setup_choice.dart';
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
    testWidgets('a rogue AI reports the loss of research savings and duration', (tester) async {
      final s = world(extra: [Building.create(BuildingType.dataCentre, pos(1, 0), ownerID: 'player')])
          .copyWith(research: {'player': const PlayerResearch(completed: {'computers', 'networks', 'artificial_intelligence'})});
      final running = EventRules.forceStart(s, EventKind.rogueAi);
      await tester.pumpWidget(host(WeatherSection(state: running, me: 'player', onLookAt: (_) {}, onBuild: (_, __) {})));
      expect(find.textContaining('Rogue AI · now · 3 rounds left · Research savings −2 rounds'), findsOneWidget);
    });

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


  group('flood, meteorites and fog', () {
    /// Seed 5, a river a few tiles from the city at (-12, 9).
    GameState river({int turn = 70, bool fog = false, List<Building> extra = const [], List<Unit> units = const []}) =>
        GameState.empty().copyWith(
          map: TileMap(seed: 5),
          playerManager: PlayerManager.withDefaultPlayersAndAI(),
          currentPlayerId: 'player',
          turn: turn,
          eventFrequency: EventFrequency.wild,
          skyFrequency: EventFrequency.wild,
          fogOfWar: fog,
          buildings: [Building.create(BuildingType.cityCenter, pos(-12, 9), ownerID: 'player'), ...extra],
          units: units,
        );

    /// The first round from [from] whose forecast has [kind] (as [certain] says).
    GameState roundWith(GameState s, EventKind kind, {required bool certain, int from = 62}) {
      for (var t = from; t < from + 500; t++) {
        final f = EventRules.upcoming(s.copyWith(turn: t), 'player');
        if (f.any((x) => x.kind == kind && x.certain == certain && x.happens && x.affected)) return s.copyWith(turn: t);
      }
      throw StateError('no $kind');
    }

    testWidgets('a coming flood: the numbers, what is in the way, and the dam that needs Hydraulics', (tester) async {
      // Seed 5 has its first full flood at 514 with the rogue AI in the schedule.
      final s = roundWith(river(), EventKind.flood, certain: false, from: 512);
      await tester.pumpWidget(host(WeatherSection(state: s, me: 'player', onLookAt: (_) {}, onBuild: (_, __) {})));
      expect(find.text('Flood'), findsOneWidget);
      expect(find.textContaining('The rivers near your capital rise'), findsOneWidget);
      expect(find.textContaining('tiles of land go under water'), findsOneWidget);
      expect(find.textContaining('Yours in the way'), findsOneWidget);
      expect(find.textContaining('Afterwards fertile mud'), findsOneWidget);
      // Nothing helps yet: the missing technology is named.
      expect(find.textContaining('Needs the technology Hydraulics'), findsOneWidget);
      // With the technology and a unit in the way, both are offered, with "Show me".
      final f = EventRules.upcoming(s, 'player').firstWhere((x) => x.kind == EventKind.flood);
      final plan = TerrainEvents.planFor(s, 'player', f.start);
      final inWay = plan.tiles.first.$1;
      final tech = Set<String>.from(s.researchOf('player').completed)..add('hydraulics');
      final ready = s.copyWith(
          units: [UnitFactory.createUnit(UnitType.soldierTroop, inWay, ownerID: 'player')],
          research: {'player': PlayerResearch(completed: tech)});
      final looked = <Position>[];
      await tester.pumpWidget(host(WeatherSection(state: ready, me: 'player', onLookAt: looked.add, onBuild: (_, __) {})));
      expect(find.textContaining('Build a dam on the water'), findsOneWidget);
      expect(find.textContaining('Move your 1 unit off the land that will flood'), findsOneWidget);
      expect(find.textContaining('Needs the technology Hydraulics'), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('advice-show-moveUnits')));
      await tester.tap(find.byKey(const ValueKey('advice-show-moveUnits')));
      expect(looked, [inWay]);
    });

    testWidgets('meteorites: rings, two rounds ahead, sure; what stands in them', (tester) async {
      var s = river();
      final probe = EventRules.forceStart(s, EventKind.meteor).events.effects.first;
      final soldier = UnitFactory.createUnit(UnitType.soldierTroop, pos(probe.x, probe.y), ownerID: 'player');
      s = EventRules.forceStart(s.copyWith(units: [soldier]), EventKind.meteor);
      await tester.pumpWidget(host(WeatherSection(state: s, me: 'player', onLookAt: (_) {}, onBuild: (_, __) {})));
      expect(find.text('Meteorites'), findsOneWidget);
      expect(find.text('It is coming'), findsOneWidget);
      expect(find.textContaining('4 rings are marked on the map'), findsOneWidget);
      expect(find.textContaining('In the rings: 1 of your unit'), findsOneWidget);
      expect(find.textContaining('Move your 1 unit out of the rings'), findsOneWidget);
      expect(find.textContaining('500 iron'), findsOneWidget);
      // The map shows the rings, with the rounds left on the middle tile of each.
      final marks = EventMarks.of(s, 'player')!;
      expect(marks.rings.length, 4 * 5);
      expect(marks.rings.where((r) => r.centre).length, 4);
      expect(marks.rings.every((r) => r.rounds == 2), isTrue);
      expect(EventMarks.of(s.nextTurn(), 'player')!.rings.every((r) => r.rounds == 1), isTrue);
      expect(EventMarks.of(s.nextTurn().nextTurn(), 'player')?.rings ?? const [], isEmpty);
    });

    testWidgets('fog: sight halved, and a running fog shows as a card', (tester) async {
      final s = roundWith(river(fog: true), EventKind.fog, certain: false);
      await tester.pumpWidget(host(WeatherSection(state: s, me: 'player', onLookAt: (_) {}, onBuild: (_, __) {})));
      expect(find.text('Fog'), findsOneWidget);
      expect(find.textContaining('sees only 6 tiles instead of 12 for 3 rounds'), findsOneWidget);
      expect(find.textContaining('Keep your army close'), findsOneWidget);
      final running = EventRules.forceStart(river(fog: true), EventKind.fog);
      await tester.pumpWidget(host(WeatherSection(state: running, me: 'player', onLookAt: (_) {}, onBuild: (_, __) {})));
      expect(find.byKey(const ValueKey('weather-running-fog')), findsOneWidget);
      expect(find.textContaining('Sight 6 tiles for everybody'), findsOneWidget);
    });

    testWidgets('a running flood: the card, the marks of the water and the mud, and the history', (tester) async {
      var s = EventRules.forceStart(river(), EventKind.flood);
      await tester.pumpWidget(host(WeatherSection(state: s, me: 'player', onLookAt: (_) {}, onBuild: (_, __) {})));
      expect(find.byKey(const ValueKey('weather-running-flood')), findsOneWidget);
      expect(find.textContaining('Water at ring 1 of'), findsOneWidget);
      final marks = EventMarks.of(s, 'player')!;
      expect(marks.flooded, isNotEmpty);
      expect(marks.zone, isNotEmpty, reason: 'the next ring');
      final e = s.events.effects.firstWhere((x) => x.kind == EventKind.flood);
      for (var i = 0; i < e.value + 1; i++) {
        s = s.nextTurn();
      }
      final later = EventMarks.of(s, 'player')!;
      expect(later.mud, isNotEmpty);
      await tester.pumpWidget(host(EventHistory(state: s, me: 'player')));
      expect(find.textContaining('A flood began'), findsOneWidget);
    });

    testWidgets('a drought that pulls the water back shows the seabed on the map', (tester) async {
      final s = EventRules.forceStart(river(), EventKind.drought);
      final marks = EventMarks.of(s, 'player')!;
      expect(marks.seabed, isNotEmpty);
      await tester.pumpWidget(host(WeatherSection(state: s, me: 'player', onLookAt: (_) {}, onBuild: (_, __) {})));
      expect(find.byKey(const ValueKey('weather-running-drought')), findsOneWidget);
    });

    testWidgets('the sky switch is in the set-up once events are on', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      GameSetup? result;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = (await Navigator.of(context).push<SetupChoice>(MaterialPageRoute(builder: (_) => const GameSetupScreen(initial: GameSetup(levels: ['easy'])))))?.setup,
            child: const Text('open'),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sky-help')), findsNothing);
      final normal = find.byKey(const ValueKey('events-Normal'));
      await tester.ensureVisible(normal);
      await tester.tap(normal);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sky-help')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('sky-help'))).data, startsWith('Off'));
      final rare = find.byKey(const ValueKey('sky-Rare'));
      await tester.ensureVisible(rare);
      await tester.tap(rare);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('start-game')));
      await tester.tap(find.byKey(const ValueKey('start-game')));
      await tester.pumpAndSettle();
      expect(result!.events, EventFrequency.normal);
      expect(result!.sky, EventFrequency.rare);
    });
  });

  testWidgets('the set-up has the random events option, off by default', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    GameSetup? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = (await Navigator.of(context).push<SetupChoice>(MaterialPageRoute(builder: (_) => const GameSetupScreen(initial: GameSetup(levels: ['easy'])))))?.setup,
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('events-help'))).data, startsWith('Off'));
    await tester.ensureVisible(find.byKey(const ValueKey('events-Wild')));
    await tester.tap(find.byKey(const ValueKey('events-Wild')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('start-game')));
    await tester.tap(find.byKey(const ValueKey('start-game')));
    await tester.pumpAndSettle();
    expect(result!.events, EventFrequency.wild);
  });
}
