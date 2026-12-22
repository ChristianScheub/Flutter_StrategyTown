import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_city_frontend/screens/start/playstyles.dart';
import 'package:flutter_city_frontend/screens/start/scenario_menu_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
import 'package:flutter_city_frontend/services/setup_choice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_scenarios/game_scenarios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

const wide = Size(1280, 720);
const phone = Size(390, 844);

void useSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget app(Widget home) => ProviderScope(child: MaterialApp(home: home));

/// Opens the set-up of Europe 2020 from a button and gives back what it pops with.
Future<GameSetup?> Function() openSetup(WidgetTester tester, GameSetup initial, void Function(SetupChoice?) onResult, {String? faction}) {
  return () async {
    await tester.pumpWidget(app(Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () async => onResult(await Navigator.of(context)
              .push<SetupChoice>(MaterialPageRoute(builder: (_) => GameSetupScreen(scenario: europe2020, initial: initial, initialFaction: faction)))),
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return null;
  };
}

/// Scrolls the list of countries to [id] (from the top, so it works in either direction) and taps it.
Future<void> pickCountry(WidgetTester tester, String id) async {
  final key = find.byKey(ValueKey('faction-$id'));
  final list = find.byKey(const ValueKey('faction-list'));
  await tester.drag(list, const Offset(0, 5000), warnIfMissed: false);
  await tester.pumpAndSettle();
  for (var i = 0; i < 60 && key.evaluate().isEmpty; i++) {
    await tester.drag(list, const Offset(0, -150), warnIfMissed: false);
    await tester.pumpAndSettle();
  }
  expect(key, findsOneWidget, reason: 'country $id in the list');
  await tester.tap(key);
  await tester.pumpAndSettle();
}

/// Taps the widget with [key], scrolling it into view first (the options scroll on a low window).
Future<void> tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SaveGameService.exploredToSave = null;
    SaveGameService.levelSummary = () => 'Very hard';
  });

  group('start screen', () {
    for (final size in [wide, phone]) {
      testWidgets('(${size.width.toInt()} wide) says New free game and offers Scenario Game below it', (tester) async {
        useSize(tester, size);
        await tester.pumpWidget(app(const StartScreen()));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('New free game'), findsOneWidget);
        expect(find.text('New game'), findsNothing);
        expect(find.byKey(const ValueKey('scenario-game')), findsOneWidget);
        expect(find.text('Scenario Game'), findsOneWidget);
        expect(tester.getTopLeft(find.byKey(const ValueKey('scenario-game'))).dy, greaterThan(tester.getBottomLeft(find.byKey(const ValueKey('new-game'))).dy - 1));
      });
    }

    testWidgets('with a save the free game button is a plain button and the scenario button is still there', (tester) async {
      useSize(tester, wide);
      final game = world(testMap(tiles: [forest(5, 5, 100)]), [unitAt(UnitType.lumberjack, 5, 5, id: 'lj')]);
      await tester.runAsync(() => SaveGameService.autoSave(game));
      await tester.pumpWidget(app(const StartScreen()));
      await tester.pumpAndSettle();
      expect(find.text('New free game'), findsOneWidget);
      expect(find.byKey(const ValueKey('scenario-game')), findsOneWidget);
      expect(find.byKey(const ValueKey('load-game')), findsOneWidget);
    });

    testWidgets('Scenario Game opens the menu, which lists the scenarios of the catalog by group; Back returns', (tester) async {
      useSize(tester, wide);
      await tester.pumpWidget(app(const StartScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('scenario-game')));
      await tester.pumpAndSettle();
      expect(find.byType(ScenarioMenuScreen), findsOneWidget);
      expect(find.byKey(ValueKey('scenario-${europe2020.id}')), findsOneWidget);
      expect(find.text(europe2020.title), findsOneWidget);
      expect(find.text(europe2020.blurb), findsOneWidget);
      expect(find.byKey(ValueKey('scenario-${europeMedieval.id}')), findsOneWidget, reason: 'the second scenario is in the menu too');
      expect(find.text(europeMedieval.title), findsOneWidget);
      // Two groups: each has its heading.
      expect(find.text('MODERN'), findsOneWidget);
      expect(find.text('MIDDLE AGES'), findsOneWidget);
      expect(ScenarioCatalog.all.length, 2);
      await tester.tap(find.byKey(const ValueKey('back')));
      await tester.pumpAndSettle();
      expect(find.byType(StartScreen), findsOneWidget);
    });

    testWidgets('Europe in the menu opens the set-up with Germany preselected', (tester) async {
      useSize(tester, wide);
      await tester.pumpWidget(app(const StartScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('scenario-game')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('scenario-${europe2020.id}')));
      await tester.pumpAndSettle();
      expect(find.byType(GameSetupScreen), findsOneWidget);
      expect(find.textContaining('You play Germany'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('back')));
      await tester.pumpAndSettle();
      expect(find.byType(ScenarioMenuScreen), findsOneWidget);
    });
  });

  group('the Europe set-up', () {
    for (final size in [wide, phone]) {
      testWidgets('(${size.width.toInt()} wide) lists the countries by name and preselects Germany', (tester) async {
        useSize(tester, size);
        SetupChoice? result;
        await openSetup(tester, const GameSetup(), (r) => result = r, faction: 'DEU')();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('faction-list')), findsOneWidget);
        expect(find.byKey(const ValueKey('faction-ALB')), findsOneWidget, reason: 'Albania is the first of the list');
        expect(tester.getTopLeft(find.byKey(const ValueKey('faction-ALB'))).dy, lessThan(tester.getTopLeft(find.byKey(const ValueKey('faction-AUT'))).dy));
        expect(find.textContaining('You play Germany'), findsOneWidget);
        expect(find.textContaining('${europeNations.firstWhere((n) => n.id == 'DEU').cities} more cities'), findsOneWidget);
        expect(find.text('Your country'), findsOneWidget, reason: 'the scenario names its factions "countries"');
        expect(result, isNull);
      });
    }

    testWidgets('of another scenario lists its realms, with the noun of the scenario', (tester) async {
      useSize(tester, wide);
      SetupChoice? result;
      await tester.pumpWidget(app(Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await Navigator.of(context).push<SetupChoice>(MaterialPageRoute(
                builder: (_) => GameSetupScreen(scenario: europeMedieval, initial: const GameSetup(), initialFaction: 'FRA'))),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Your realm'), findsOneWidget);
      expect(find.byKey(const ValueKey('faction-HRE')), findsOneWidget);
      expect(find.byKey(const ValueKey('faction-OTT')), findsOneWidget);
      expect(find.byKey(const ValueKey('faction-DEU')), findsNothing, reason: 'the realms, not the lands of today');
      expect(find.textContaining('You play Kingdom of France'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('faction-OTT')));
      await tester.pumpAndSettle();
      expect(find.textContaining('You play The Ottomans'), findsOneWidget);
      await tapKey(tester, 'start-game');
      expect(result!.faction, 'OTT');
    });

    testWidgets('has what a free game has not: no rivals, no start distance, no world style', (tester) async {
      useSize(tester, wide);
      await openSetup(tester, const GameSetup(), (_) {})();
      for (final k in ['fewer', 'more', 'distance-Near', 'world-Realistic', 'rival-count']) {
        expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
      }
      expect(find.byKey(const ValueKey('fog-Off')), findsOneWidget);
    });

    testWidgets('picking a country and a level and pressing Start pops the choice', (tester) async {
      useSize(tester, wide);
      SetupChoice? result;
      await openSetup(tester, const GameSetup(levels: ['easy']), (r) => result = r, faction: 'DEU')();
      await pickCountry(tester, 'WBK');
      expect(find.textContaining('You play Western Balkans'), findsOneWidget);
      await tapKey(tester, 'level-medium');
      await tapKey(tester, 'start-game');
      expect(result, isNotNull);
      expect(result!.faction, 'WBK');
      expect(result!.setup.levels, ['medium']);
    });

    testWidgets('every country of the list can be picked', (tester) async {
      useSize(tester, phone);
      SetupChoice? result;
      await openSetup(tester, const GameSetup(), (r) => result = r, faction: 'DEU')();
      for (final n in [europeNations.first, europeNations[17], europeNations.last]) {
        await pickCountry(tester, n.id);
        expect(find.textContaining('You play ${n.name}'), findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('start-game')));
      await tester.pumpAndSettle();
      expect(result!.faction, europeNations.last.id);
    });

    testWidgets('one difficulty for all, with its explanation; the options of a free game', (tester) async {
      useSize(tester, wide);
      SetupChoice? result;
      await openSetup(tester, const GameSetup(levels: ['easy']), (r) => result = r, faction: 'FRA')();
      expect(find.textContaining('All computer players play on this level.'), findsOneWidget);
      for (final l in LevelInfo.available) {
        expect(find.byKey(ValueKey('level-${l.level.name}')), findsOneWidget);
      }
      await tapKey(tester, 'fog-On');
      expect(find.byKey(const ValueKey('diplomacy-help')), findsNothing, reason: 'there is no diplomacy switch');
      expect(find.byKey(const ValueKey('sky-Off')), findsNothing, reason: 'sky events only with events on');
      await tapKey(tester, 'events-${EventFrequency.rare.label}');
      expect(find.byKey(const ValueKey('sky-Off')), findsOneWidget);
      await tapKey(tester, 'start-game');
      expect(result!.setup.fogOfWar, isTrue);
      expect(result!.setup.events, EventFrequency.rare);
      expect(result!.faction, 'FRA');
    });

    testWidgets('shows what the scenario fixes but does not let it be changed', (tester) async {
      useSize(tester, wide);
      final fixedFog = Scenario(
        id: 'fixed_fog',
        title: 'Fixed fog',
        start: europe2020.start,
        factionNoun: 'country',
        setup: const SetupPolicy(preset: GameSetup(fogOfWar: true), fixed: {SetupOption.fogOfWar}, hidden: {SetupOption.sky}),
      );
      SetupChoice? result;
      await tester.pumpWidget(app(Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await Navigator.of(context)
                .push<SetupChoice>(MaterialPageRoute(builder: (_) => GameSetupScreen(scenario: fixedFog, initial: const GameSetup(), initialFaction: 'DEU'))),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      // The preset wins over the remembered set-up, and the row cannot be tapped.
      expect(tester.widget<InkWell>(find.byKey(const ValueKey('fog-On'))).onTap, isNull);
      await tapKey(tester, 'events-${EventFrequency.rare.label}');
      expect(find.byKey(const ValueKey('sky-Off')), findsNothing, reason: 'the scenario hides the sky events');
      await tapKey(tester, 'start-game');
      expect(result!.setup.fogOfWar, isTrue);
    });

    testWidgets('Back pops without a choice', (tester) async {
      useSize(tester, wide);
      var popped = false;
      SetupChoice? result = const SetupChoice(GameSetup());
      await openSetup(tester, const GameSetup(), (r) {
        popped = true;
        result = r;
      })();
      await tester.tap(find.byKey(const ValueKey('back')));
      await tester.pumpAndSettle();
      expect(popped, isTrue);
      expect(result, isNull);
    });

    test('makes any set-up fit: what the scenario fixes, one level', () {
      final s = GameSetupScreen.normalize(europe2020, const GameSetup(levels: ['medium', 'hardRules']));
      expect(s.levels, ['medium']);
      final fixed = Scenario(
          id: 'f', title: 'F', start: europe2020.start, setup: const SetupPolicy(preset: GameSetup(fogOfWar: true), fixed: {SetupOption.fogOfWar}));
      expect(GameSetupScreen.normalize(fixed, const GameSetup()).fogOfWar, isTrue);
      // The free game keeps all its rivals.
      expect(GameSetupScreen.normalize(Scenario.free, const GameSetup(levels: ['medium', 'hardRules'])).levels, ['medium', 'hardRules']);
    });

    test('falls back to Easy for a level that is unknown or cannot be played', () {
      expect(GameSetupScreen.normalize(europe2020, const GameSetup(levels: ['nonsense'])).levels, ['easy']);
      expect(GameSetupScreen.normalize(europe2020, const GameSetup(levels: ['veryHard'])).levels, ['easy']);
      expect(GameSetupScreen.normalize(europe2020, const GameSetup(levels: ['hardRules'])).levels, ['hardRules']);
    });

    test('plays a known faction, else the default of the scenario', () {
      final factions = europe2020.start is SiteStart ? (europe2020.start as SiteStart).factionsOn(Maps.layerOf(Maps.europeModern)) : <Faction>[];
      expect(GameSetupScreen.normalizeFaction(europe2020, factions, 'FRA'), 'FRA');
      expect(GameSetupScreen.normalizeFaction(europe2020, factions, 'XXX'), 'DEU');
      expect(GameSetupScreen.normalizeFaction(europe2020, factions, null), 'DEU');
    });
  });

  group('what is remembered', () {
    test('the first visit is the preset and the default faction: Germany at Easy', () async {
      final s = await SettingsService.loadSetup(europe2020);
      expect(s.faction, 'DEU');
      expect(s.setup.levels, ['easy']);
    });

    test('the last choice comes back, and the free game keeps its own', () async {
      await SettingsService.saveSetup(europe2020, const SetupChoice(GameSetup(levels: ['hardRules'], fogOfWar: true), 'POL'));
      final back = await SettingsService.loadSetup(europe2020);
      expect(back.faction, 'POL');
      expect(back.setup.levels, ['hardRules']);
      expect(back.setup.fogOfWar, isTrue);
      // The free game's remembered set-up is untouched.
      expect((await SettingsService.loadSetup(Scenario.free)).setup, const GameSetup());
      expect((await SettingsService.loadSetup(Scenario.free)).faction, isNull);
      await SettingsService.saveSetup(Scenario.free, const SetupChoice(GameSetup(levels: ['medium', 'medium'])));
      expect((await SettingsService.loadSetup(europe2020)).faction, 'POL');
      expect((await SettingsService.loadSetup(Scenario.free)).setup.levels, ['medium', 'medium']);
    });

    test('the free game reads what the old code wrote under its key', () async {
      SharedPreferences.setMockInitialValues({'setting_game_setup': '{"levels":["medium","hard"],"fogOfWar":true}'});
      final s = await SettingsService.loadSetup(Scenario.free);
      expect(s.setup.levels, ['medium', 'hard']);
      expect(s.setup.fogOfWar, isTrue);
      expect(s.faction, isNull);
      await SettingsService.saveSetup(Scenario.free, SetupChoice(s.setup.copyWith(fogOfWar: false)));
      expect((await SharedPreferences.getInstance()).getString('setting_game_setup'), contains('"levels":["medium","hard"]'));
    });

    test('what the scenario fixes is enforced on what was stored', () async {
      final fixed = Scenario(
          id: 'f2', title: 'F', start: europe2020.start, setup: const SetupPolicy(preset: GameSetup(fogOfWar: true), fixed: {SetupOption.fogOfWar}));
      await SettingsService.saveSetup(fixed, const SetupChoice(GameSetup(), 'DEU'));
      expect((await SettingsService.loadSetup(fixed)).setup.fogOfWar, isTrue);
    });
  });
}
