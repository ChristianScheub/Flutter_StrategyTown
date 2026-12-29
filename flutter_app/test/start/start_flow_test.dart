import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/codex/codex_window.dart';
import 'package:flutter_city_frontend/screens/start/load_game_screen.dart';
import 'package:flutter_city_frontend/screens/start/game_setup_screen.dart';
import 'package:flutter_city_frontend/screens/start/start_backdrop.dart';
import 'package:flutter_city_frontend/screens/start/start_screen.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/services/setup_choice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auto_harvest/test_world.dart';

const wide = Size(1280, 720);
const phone = Size(390, 844);

void useSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  late GameState game;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SaveGameService.exploredToSave = null;
    SaveGameService.levelSummary = () => 'Very hard';
    game = world(testMap(tiles: [forest(5, 5, 100)]), [unitAt(UnitType.lumberjack, 5, 5, id: 'lj')]);
  });

  Widget app(Widget home) => ProviderScope(child: MaterialApp(home: home));

  group('start screen', () {
    for (final size in [wide, phone]) {
      testWidgets('first launch (${size.width.toInt()} wide): the campaign is the main button, no continue or load', (tester) async {
        useSize(tester, size);
        await tester.pumpWidget(app(const StartScreen()));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('new-here')), findsOneWidget);
        expect(find.byKey(const ValueKey('continue')), findsNothing);
        expect(find.byKey(const ValueKey('load-game')), findsNothing);
        final campaign = find.byKey(const ValueKey('campaign'));
        final newGame = find.byKey(const ValueKey('new-game'));
        expect(find.descendant(of: campaign, matching: find.byType(FilledButton)), findsOneWidget);
        expect(find.descendant(of: campaign, matching: find.text('Learn the game step by step')), findsOneWidget);
        expect(find.descendant(of: newGame, matching: find.byType(ElevatedButton)), findsOneWidget);
        expect(tester.getTopLeft(campaign).dy, lessThan(tester.getTopLeft(newGame).dy));
        expect(find.byKey(const ValueKey('how-to-play')), findsOneWidget);
        expect(tester.getSize(find.byType(StartBackdrop)), size, reason: 'the scene covers the whole screen');
      });

      testWidgets('with a save (${size.width.toInt()} wide): continue shows what was saved and load is offered', (tester) async {
        useSize(tester, size);
        await tester.runAsync(() => SaveGameService.autoSave(game));
        await tester.pumpWidget(app(const StartScreen()));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('continue')), findsOneWidget);
        expect(find.textContaining('players'), findsWidgets);
        expect(find.byKey(const ValueKey('load-game')), findsOneWidget);
        expect(find.byKey(const ValueKey('new-here')), findsNothing);
        expect(find.descendant(of: find.byKey(const ValueKey('campaign')), matching: find.byType(ElevatedButton)), findsOneWidget);
        expect(tester.getTopLeft(find.byKey(const ValueKey('new-game'))).dy,
            lessThan(tester.getTopLeft(find.byKey(const ValueKey('campaign'))).dy));
      });
    }

    testWidgets('a game that has ended is not offered to continue: an older running one is, else there is no button', (tester) async {
      useSize(tester, phone);
      Future<List<String>> keys() async => [for (final s in await SaveGameService.getSaveList()) s['key'] as String];
      late String running, ended;
      await tester.runAsync(() async {
        SaveGameService.enterGame(game.copyWith());
        await SaveGameService.autoSave(game);
        running = (await keys()).last;
        SaveGameService.enterGame(game.copyWith()); // another game, won or lost later
        await SaveGameService.autoSave(game);
        ended = (await keys()).last;
      });
      Future<String?> offered() async => (await SaveGameService.latestAutoOrQuickSave(running: true))?['key'] as String?;
      expect(await tester.runAsync(offered), ended);
      await tester.runAsync(SaveGameService.markEnded);
      expect(await tester.runAsync(offered), running);
      // Nothing is deleted, and "Load last autosave" in the game still finds the newest.
      expect(await tester.runAsync(keys), [running, ended]);
      expect((await tester.runAsync(SaveGameService.latestAutoOrQuickSave))!['key'], ended);

      // The end taken back (a give-up undone): the game's saves are offered again, those made from now on too.
      await tester.runAsync(SaveGameService.markRunning);
      expect(await tester.runAsync(offered), ended);
      await tester.runAsync(SaveGameService.markEnded);

      // Loaded and played on, what is saved from then on is a game like any other.
      await tester.runAsync(() async {
        SaveGameService.enterGame((await SaveGameService.loadGame(ended))!);
        await SaveGameService.saveGame(game, name: 'Quick Save');
      });
      expect(await tester.runAsync(offered), (await tester.runAsync(keys))!.last);

      // The older save of the running game, loaded and finished: now nothing is left to continue.
      await tester.runAsync(() async {
        await SaveGameService.markEnded();
        SaveGameService.enterGame((await SaveGameService.loadGame(running))!);
        await SaveGameService.markEnded();
      });
      await tester.pumpWidget(app(const StartScreen()));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('continue')), findsNothing);
      expect(find.byKey(const ValueKey('new-here')), findsNothing);
      expect(find.byKey(const ValueKey('load-game')), findsOneWidget);
    });

    testWidgets('how to play opens the encyclopedia', (tester) async {
      useSize(tester, wide);
      await tester.pumpWidget(app(const StartScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('how-to-play')));
      await tester.pumpAndSettle();
      expect(find.byType(CodexWindow), findsOneWidget, reason: 'the encyclopedia took the place of the popup');
      expect(find.text('How to play'), findsWidgets);
    });
  });

  group('new game screen', () {
    Future<GameSetup?> run(WidgetTester tester, GameSetup initial, Future<void> Function() body) async {
      SetupChoice? result;
      await tester.pumpWidget(app(Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await Navigator.of(context).push<SetupChoice>(MaterialPageRoute(builder: (_) => GameSetupScreen(initial: initial))),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await body();
      return result?.setup;
    }

    const six = GameSetup(
      levels: ['hardRules', 'hardRules', 'mediumEnhanced', 'medium', 'easy', 'hard'],
      styles: [null, 'turtle', 'rusher', 'boomer', null, null],
    );

    for (final size in [wide, phone]) {
      testWidgets('six rivals fit without overflow (${size.width.toInt()} wide)', (tester) async {
        useSize(tester, size);
        await run(tester, six, () async {
          expect(find.byKey(const ValueKey('rival-count')), findsOneWidget);
          expect(tester.widget<Text>(find.byKey(const ValueKey('rival-count'))).data, '6');
          expect(find.byKey(const ValueKey('rival-0')), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      });
    }

    testWidgets('a low wide window scrolls one column instead of squeezing the rival list away', (tester) async {
      useSize(tester, const Size(933, 598));
      await run(tester, six, () async {
        expect(find.byKey(const ValueKey('rival-list')), findsNothing);
        expect(find.byKey(const ValueKey('rival-5')), findsOneWidget);
        expect(find.byKey(const ValueKey('start-game')), findsOneWidget);
      });
    });

    testWidgets('eight rivals are the most, one the least', (tester) async {
      useSize(tester, wide);
      await run(tester, const GameSetup(levels: ['easy']), () async {
        await tester.tap(find.byKey(const ValueKey('fewer')));
        await tester.pump();
        expect(tester.widget<Text>(find.byKey(const ValueKey('rival-count'))).data, '1');
        for (var i = 0; i < 10; i++) {
          await tester.tap(find.byKey(const ValueKey('more')));
          await tester.pump();
        }
        expect(tester.widget<Text>(find.byKey(const ValueKey('rival-count'))).data, '8');
      });
    });

    testWidgets('the rival sheet fixes a playstyle for every rule level, and locks it for the Adaptive AI', (tester) async {
      useSize(tester, wide);
      final result = await run(tester, six, () async {
        // Rival 1 is Hard: pick Raider.
        await tester.tap(find.byKey(const ValueKey('rival-0')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('playstyle-locked')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('style-raider')));
        await tester.pump();
        // Switch the same rival to Easy: it plays one style all game, so the playstyle stays open.
        await tester.tap(find.byKey(const ValueKey('level-easy')));
        await tester.pump();
        expect(find.byKey(const ValueKey('playstyle-locked')), findsNothing);
        // And back to Very hard with Bastion.
        await tester.tap(find.byKey(const ValueKey('level-mediumEnhanced')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('style-turtle')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('rival-done')));
        await tester.pumpAndSettle();
        // The Adaptive AI (rival 6) has no playstyle to choose; the list scrolls to it.
        await tester.drag(find.byKey(const ValueKey('rival-list')), const Offset(0, -400));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('rival-5')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('playstyle-locked')), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('start-game')));
        await tester.pumpAndSettle();
      });
      expect(result, isNotNull);
      expect(result!.levels.first, 'mediumEnhanced');
      expect(result.styleOf(0), 'turtle');
      expect(result.styleOf(5), isNull);
      expect(result.opponents, 6);
    });

    testWidgets('on a phone the sheet has a Difficulty and a Playstyle tab', (tester) async {
      useSize(tester, phone);
      await run(tester, six, () async {
        await tester.tap(find.byKey(const ValueKey('rival-1')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('level-hardRules')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('tab-1')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('style-rusher')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('presets set the rivals, and any edit makes the setup custom', (tester) async {
      useSize(tester, wide);
      final result = await run(tester, const GameSetup(levels: ['easy']), () async {
        await tester.tap(find.byKey(const ValueKey('preset-mixed')));
        await tester.pump();
        expect(tester.widget<Text>(find.byKey(const ValueKey('rival-count'))).data, '6');
        expect(tester.widget<Text>(find.byKey(const ValueKey('counts'))).textSpan!.toPlainText(), contains('Very hard ×1'));
        await tester.tap(find.byKey(const ValueKey('more')));
        await tester.pump();
        expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('preset-custom'))).selected, isTrue);
        await tester.tap(find.byKey(const ValueKey('start-game')));
        await tester.pumpAndSettle();
      });
      expect(result!.opponents, 7);
    });

    testWidgets('fog of war is off unless switched on; the summary names it', (tester) async {
      useSize(tester, wide);
      final result = await run(tester, const GameSetup(levels: ['easy']), () async {
        String world() => tester.widget<Text>(find.byKey(const ValueKey('world-summary'))).textSpan!.toPlainText();
        expect(world(), isNot(contains('fog of war')));
        await tester.ensureVisible(find.byKey(const ValueKey('fog-On')));
        await tester.tap(find.byKey(const ValueKey('fog-On')));
        await tester.pump();
        expect(world(), contains('fog of war'));
        expect(tester.widget<Text>(find.byKey(const ValueKey('fog-help'))).data, contains('see rivals only where'));
        await tester.tap(find.byKey(const ValueKey('start-game')));
        await tester.pumpAndSettle();
      });
      expect(result!.fogOfWar, isTrue);
      expect(GameSetup.fromJson(result.toJson()).fogOfWar, isTrue);
      expect(const GameSetup().toJson().containsKey('fogOfWar'), isFalse);
    });

    testWidgets('the world can be huge and its cities far apart; the summary names the spacing', (tester) async {
      useSize(tester, wide);
      final result = await run(tester, const GameSetup(levels: ['easy']), () async {
        String world() => tester.widget<Text>(find.byKey(const ValueKey('world-summary'))).textSpan!.toPlainText();
        expect(world(), isNot(contains('city spacing')));
        await tester.ensureVisible(find.byKey(const ValueKey('distance-Huge')));
        await tester.tap(find.byKey(const ValueKey('distance-Huge')));
        await tester.pump();
        await tester.ensureVisible(find.byKey(const ValueKey('spacing-Wide')));
        await tester.tap(find.byKey(const ValueKey('spacing-Wide')));
        await tester.pump();
        expect(world(), contains('wide city spacing'));
        expect(tester.widget<Text>(find.byKey(const ValueKey('spacing-help'))).data, contains('at least 12 tiles'));
        await tester.tap(find.byKey(const ValueKey('start-game')));
        await tester.pumpAndSettle();
      });
      expect(result!.distance, StartDistance.huge);
      expect(result.citySpacing, CitySpacing.wide);
    });

    testWidgets('set all to a difficulty keeps the playstyles where they are allowed', (tester) async {
      useSize(tester, wide);
      final result = await run(tester, six, () async {
        await tester.tap(find.byKey(const ValueKey('set-all-level')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Easy').last);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('start-game')));
        await tester.pumpAndSettle();
      });
      expect(result!.levels.toSet(), {'easy'});
      // Easy plays a playstyle too: the ones picked stay.
      expect(result.styles, [null, 'turtle', 'rusher', 'boomer', null, null]);
    });

    testWidgets('set all to the Adaptive AI clears the playstyles (it chooses for itself)', (tester) async {
      useSize(tester, wide);
      final result = await run(tester, six, () async {
        await tester.tap(find.byKey(const ValueKey('set-all-level')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Adaptive AI').last);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('start-game')));
        await tester.pumpAndSettle();
      });
      expect(result!.levels.toSet(), {'hard'});
      expect(result.styles.every((s) => s == null), isTrue);
    });
  });

  group('load game screen', () {
    Future<String?> open(WidgetTester tester) async {
      String? key;
      await tester.pumpWidget(app(Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => key = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const LoadGameScreen())),
            child: const Text('open'),
          ),
        ),
      )));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      return key;
    }

    testWidgets('with no saves it says so', (tester) async {
      useSize(tester, wide);
      await open(tester);
      expect(find.byKey(const ValueKey('no-saves')), findsOneWidget);
      expect(find.text('No saved games yet'), findsOneWidget);
    });

    for (final size in [wide, phone]) {
      testWidgets('lists the saves with round, players and level, and loads the selected one (${size.width.toInt()} wide)', (tester) async {
        useSize(tester, size);
        await tester.runAsync(() async {
          await SaveGameService.saveGame(game, name: 'Island war');
          await Future<void>.delayed(const Duration(milliseconds: 3));
          await SaveGameService.autoSave(game);
        });
        String? loaded;
        await tester.pumpWidget(app(Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => loaded = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const LoadGameScreen())),
              child: const Text('open'),
            ),
          ),
        )));
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Very hard'), findsWidgets);
        expect(find.textContaining('players'), findsWidgets);
        await tester.tap(find.byKey(const ValueKey('load-this')));
        await tester.pumpAndSettle();
        expect(loaded, isNotNull);
        expect((await SaveGameService.getSaveList()).any((s) => s['key'] == loaded), isTrue);
      });
    }

    testWidgets('deleting asks first, Cancel keeps the save, Delete removes it', (tester) async {
      useSize(tester, wide);
      await tester.runAsync(() => SaveGameService.saveGame(game, name: 'Island war'));
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('delete-this')));
      await tester.pumpAndSettle();
      expect(find.textContaining('This cannot be undone'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Island war', findRichText: true), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('delete-this')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-delete')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('no-saves')), findsOneWidget);
    });

    testWidgets('the tabs separate autosaves from the player\'s own saves', (tester) async {
      useSize(tester, wide);
      await tester.runAsync(() async {
        await SaveGameService.saveGame(game, name: 'Island war');
        await Future<void>.delayed(const Duration(milliseconds: 3));
        await SaveGameService.autoSave(game);
      });
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('tab-mine')));
      await tester.pumpAndSettle();
      bool isAutosaveRow(Widget w) => w is Text && (w.data ?? '').startsWith('Autosave ');
      expect(find.byWidgetPredicate(isAutosaveRow), findsNothing);
      expect(find.textContaining('Island war'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('tab-autosaves')));
      await tester.pumpAndSettle();
      expect(find.byWidgetPredicate(isAutosaveRow), findsWidgets);
    });
  });
}
