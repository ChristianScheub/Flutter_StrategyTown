import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/start/europe_setup_screen.dart';
import 'package:flutter_city_frontend/screens/start/playstyles.dart';
import 'package:flutter_city_frontend/screens/start/scenario_menu_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/settings_service.dart';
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

/// Opens [EuropeSetupScreen] from a button and gives back what it pops with.
Future<GameSetup?> Function() openSetup(WidgetTester tester, GameSetup initial, void Function(GameSetup?) onResult) {
  return () async {
    await tester.pumpWidget(app(Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () async => onResult(await Navigator.of(context).push<GameSetup>(MaterialPageRoute(builder: (_) => EuropeSetupScreen(initial: initial)))),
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
  final key = find.byKey(ValueKey('nation-$id'));
  final list = find.byKey(const ValueKey('nation-list'));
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

    testWidgets('Scenario Game opens the menu, which offers only Europe; Back returns', (tester) async {
      useSize(tester, wide);
      await tester.pumpWidget(app(const StartScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('scenario-game')));
      await tester.pumpAndSettle();
      expect(find.byType(ScenarioMenuScreen), findsOneWidget);
      expect(find.byKey(ValueKey('scenario-${europe2020.id}')), findsOneWidget);
      expect(find.text(europe2020.title), findsOneWidget);
      expect(find.text(europe2020.blurb), findsOneWidget);
      expect(ScenarioCatalog.all.length, 1);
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
      expect(find.byType(EuropeSetupScreen), findsOneWidget);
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
        GameSetup? result;
        await openSetup(tester, const GameSetup(scenario: 'europe', nation: 'DEU'), (r) => result = r)();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('nation-list')), findsOneWidget);
        expect(find.byKey(const ValueKey('nation-ALB')), findsOneWidget, reason: 'Albania is the first of the list');
        expect(tester.getTopLeft(find.byKey(const ValueKey('nation-ALB'))).dy, lessThan(tester.getTopLeft(find.byKey(const ValueKey('nation-AUT'))).dy));
        expect(find.textContaining('You play Germany'), findsOneWidget);
        expect(find.textContaining('${europeNations.firstWhere((n) => n.id == 'DEU').cities} more cities'), findsOneWidget);
        expect(result, isNull);
      });
    }

    testWidgets('picking a country and a level and pressing Start pops the set-up', (tester) async {
      useSize(tester, wide);
      GameSetup? result;
      await openSetup(tester, const GameSetup(scenario: 'europe', nation: 'DEU', levels: ['easy']), (r) => result = r)();
      await pickCountry(tester, 'WBK');
      expect(find.textContaining('You play Western Balkans'), findsOneWidget);
      await tapKey(tester, 'level-medium');
      await tapKey(tester, 'start-game');
      expect(result, isNotNull);
      expect(result!.scenario, 'europe');
      expect(result!.nation, 'WBK');
      expect(result!.levels, ['medium']);
    });

    testWidgets('every country of the list can be picked', (tester) async {
      useSize(tester, phone);
      GameSetup? result;
      await openSetup(tester, const GameSetup(scenario: 'europe', nation: 'DEU'), (r) => result = r)();
      for (final n in [europeNations.first, europeNations[17], europeNations.last]) {
        await pickCountry(tester, n.id);
        expect(find.textContaining('You play ${n.name}'), findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('start-game')));
      await tester.pumpAndSettle();
      expect(result!.nation, europeNations.last.id);
    });

    testWidgets('one difficulty for all, with its explanation; the options of a free game', (tester) async {
      useSize(tester, wide);
      GameSetup? result;
      await openSetup(tester, const GameSetup(scenario: 'europe', nation: 'FRA', levels: ['easy']), (r) => result = r)();
      expect(find.textContaining('All computer players play on this level.'), findsOneWidget);
      for (final l in LevelInfo.available) {
        expect(find.byKey(ValueKey('level-${l.level.name}')), findsOneWidget);
      }
      await tapKey(tester, 'fog-On');
      await tapKey(tester, 'diplomacy-Deep');
      expect(find.byKey(const ValueKey('sky-Off')), findsNothing, reason: 'sky events only with events on');
      await tapKey(tester, 'events-${EventFrequency.rare.label}');
      expect(find.byKey(const ValueKey('sky-Off')), findsOneWidget);
      await tapKey(tester, 'start-game');
      expect(result!.fogOfWar, isTrue);
      expect(result!.diplomacy, DiplomacyMode.deep);
      expect(result!.events, EventFrequency.rare);
      expect(result!.nation, 'FRA');
    });

    testWidgets('Back pops without a set-up', (tester) async {
      useSize(tester, wide);
      var popped = false;
      GameSetup? result = const GameSetup();
      await openSetup(tester, const GameSetup(scenario: 'europe'), (r) {
        popped = true;
        result = r;
      })();
      await tester.tap(find.byKey(const ValueKey('back')));
      await tester.pumpAndSettle();
      expect(popped, isTrue);
      expect(result, isNull);
    });

    test('makes any set-up fit: the scenario, a known country, one level', () {
      final s = EuropeSetupScreen.normalize(const GameSetup(levels: ['medium', 'hardRules'], nation: 'XXX'));
      expect(s.scenario, 'europe');
      expect(s.nation, 'DEU');
      expect(s.levels, ['medium']);
      expect(EuropeSetupScreen.normalize(const GameSetup(nation: 'FRA')).nation, 'FRA');
    });

    test('falls back to Easy for a level that is unknown or cannot be played', () {
      expect(EuropeSetupScreen.normalize(const GameSetup(levels: ['nonsense'])).levels, ['easy']);
      expect(EuropeSetupScreen.normalize(const GameSetup(levels: ['veryHard'])).levels, ['easy']);
      expect(EuropeSetupScreen.normalize(const GameSetup(levels: ['hardRules'])).levels, ['hardRules']);
    });
  });

  group('what is remembered', () {
    test('the first visit is Germany at Easy', () async {
      final s = await SettingsService.loadScenarioSetup('europe');
      expect(s.scenario, 'europe');
      expect(s.nation, 'DEU');
      expect(s.levels, ['easy']);
    });

    test('the last choice comes back, and the free game keeps its own', () async {
      await SettingsService.saveScenarioSetup(const GameSetup(scenario: 'europe', nation: 'POL', levels: ['hardRules'], fogOfWar: true));
      final back = await SettingsService.loadScenarioSetup('europe');
      expect(back.nation, 'POL');
      expect(back.levels, ['hardRules']);
      expect(back.fogOfWar, isTrue);
      // The free game's remembered set-up is untouched.
      expect(await SettingsService.loadGameSetup(), const GameSetup());
      await SettingsService.saveGameSetup(const GameSetup(levels: ['medium', 'medium']));
      expect((await SettingsService.loadScenarioSetup('europe')).nation, 'POL');
    });

    test('a set-up of no scenario is not saved as one', () async {
      await SettingsService.saveScenarioSetup(const GameSetup(levels: ['medium']));
      expect((await SettingsService.loadScenarioSetup('europe')).nation, 'DEU');
    });
  });
}
