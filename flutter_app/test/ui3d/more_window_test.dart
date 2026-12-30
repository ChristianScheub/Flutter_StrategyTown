import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/l10n/app_texts.dart';
import 'package:flutter_city_frontend/services/developer_mode.dart';
import 'package:flutter_city_frontend/services/save_game_service.dart';
import 'package:flutter_city_frontend/ui_scene/quality/device_hints.dart';
import 'package:flutter_city_frontend/ui_scene/quality/map_quality.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_nav.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_window.dart';
import 'package:flutter_city_frontend/ui_scene/map_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

void main() {
  final calls = <String>[];
  setUp(() {
    calls.clear();
    SharedPreferences.setMockInitialValues({});
    // Everything More can show; without the mode: see the last tests.
    DeveloperMode.instance = DeveloperMode(true);
  });
  tearDown(() => DeveloperMode.instance = DeveloperMode());

  Future<void> open(WidgetTester tester,
      {bool canLeave = true, Size size = const Size(390, 844), bool rival = true, bool hasCity = true, bool limited = false, bool realistic = false, VoidCallback? onSwitchPlayer,
      Locale? locale,
      double textScale = 1,
      int reportCount = 2}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = eraWorld();
    await tester.pumpWidget(ProviderScope(
      overrides: [if (realistic) mapStyleProvider.overrideWith((ref) => MapStyleNotifier(initial: MapStyle.realistic))],
      child: MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: locale == null ? null : AppTexts.delegates,
          supportedLocales: locale == null ? const [Locale('en')] : AppTexts.locales,
          theme: HudStyle.theme(ThemeData()),
          home: Scaffold(
            body: GameHud3D(
              gameState: state,
              selection: ResolvedSelection(Selection.none, state),
              map: const ColoredBox(color: Colors.green),
              actions: const SizedBox(),
              onEndTurn: () => calls.add('end'),
              onJumpToFirstCity: () => calls.add('city'),
              onJumpToSettler: () => calls.add('settler'),
              onResearch: () => calls.add('research'),
              onSwitchPlayer: onSwitchPlayer ?? () {},
              onClearSelection: () {},
              onDiplomacy: () => calls.add('diplomacy'),
              onStats: () => calls.add('stats'),
              onDefenseView: () => calls.add('defence'),
              moreMenu: MoreMenuData(
                onAction: calls.add,
                canLeaveToMenu: canLeave,
                hasCity: hasCity,
                limited: limited,
                onJumpToFirstCity: () => calls.add('city'),
                onJumpToSettler: () => calls.add('settler'),
                onJumpToEnemyHQ: rival ? () => calls.add('rival') : null,
                onReport: () => calls.add('report'),
                reportCount: reportCount,
                onNeeds: () => calls.add('needs'),
                needs: 1,
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> openMore(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await tester.pumpAndSettle();
  }

  /// Puts the game of the HUD into the provider too: the pages of More read it there.
  Future<void> loadGame(WidgetTester tester) async {
    ProviderScope.containerOf(tester.element(find.byType(GameHud3D))).read(gameStateProvider.notifier).loadGameState(eraWorld());
    await tester.pumpAndSettle();
  }

  void expectAllClosed(String why) {
    expect(find.byType(MoreWindow), findsNothing, reason: 'More still open after $why');
    expect(find.byKey(const ValueKey('morePageBack')), findsNothing, reason: 'a group page still open after $why');
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    expect(f, findsOneWidget, reason: key);
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('the bar doors reach statistics, research and diplomacy, the round button ends the turn', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('barEmpire')));
    await tester.tap(find.byKey(const ValueKey('researchColumnButton')));
    await tester.tap(find.byKey(const ValueKey('diplomacyButton')));
    await tester.tap(find.text('END TURN'));
    expect(calls, ['stats', 'research', 'diplomacy', 'end']);
  });

  testWidgets('More shows every tile with its state and a search', (tester) async {
    await open(tester);
    await openMore(tester);
    expect(find.byKey(const ValueKey('moreSearch')), findsOneWidget);
    for (final k in ['autopilot', 'army', 'eras', 'report', 'saveload', 'players', 'settings', 'help']) {
      final f = find.byKey(ValueKey('more-$k'));
      await tester.ensureVisible(f);
      expect(f, findsOneWidget, reason: k);
    }
    expect(find.text('Manual'), findsOneWidget);
    // The world map opens from the globe button under the minimap, not from here.
    expect(find.byKey(const ValueKey('more-world')), findsNothing);
  });

  /// The tiles of More, row by row from the top.
  List<List<Rect>> tileRows(WidgetTester tester) {
    final tiles = find.byWidgetPredicate((w) => w is InkWell && w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('more-'),
        // On a low screen the tiles begin under the fold.
        skipOffstage: false);
    final rows = <double, List<Rect>>{};
    for (var i = 0; i < tiles.evaluate().length; i++) {
      final r = tester.getRect(tiles.at(i));
      (rows[r.top] ??= []).add(r);
    }
    return [for (final top in rows.keys.toList()..sort()) rows[top]!..sort((a, b) => a.left.compareTo(b.left))];
  }

  /// At the large font the HUD behind More has an overflow of its own (the chip of the idle units): not this test's.
  void ignoreHudOverflow() {
    final report = FlutterError.onError!;
    FlutterError.onError = (d) {
      if (!d.toString().contains('game_hud_3d.dart')) report(d);
    };
    addTearDown(() => FlutterError.onError = report);
  }

  for (final (size, cols, textScale) in const [
    (Size(390, 844), 2, 1.0),
    (Size(390, 844), 2, 2.0),
    (Size(360, 640), 2, 2.0),
    (Size(844, 390), 3, 1.0),
    (Size(844, 390), 3, 2.0),
  ]) {
    testWidgets('the tiles of a row are as high as the highest one (German, ${size.width.toInt()}, text $textScale)', (tester) async {
      DeveloperMode.instance.value = false;
      ignoreHudOverflow();
      await open(tester, size: size, locale: const Locale('de'), textScale: textScale);
      await openMore(tester);
      final rows = tileRows(tester);
      // Seven tiles: the last row holds one.
      expect([for (final r in rows) r.length], [...List.filled(6 ~/ cols, cols), 1]);
      final width = rows.first.first.width;
      for (final row in rows) {
        for (final tile in row) {
          expect(tile.height, moreOrLessEquals(row.first.height));
          expect(tile.width, moreOrLessEquals(width));
        }
      }
      expect(rows.last.single.left, rows.first.first.left);
      // Rows are only as high as their own content needs.
      expect({for (final r in rows) r.first.height.roundToDouble()}.length, greaterThan(1));
    });
  }

  testWidgets('a number badge stays above the title, and the search keeps the rows', (tester) async {
    DeveloperMode.instance.value = false;
    ignoreHudOverflow();
    await open(tester, size: const Size(360, 640), locale: const Locale('de'), textScale: 2);
    await openMore(tester);
    for (final (key, title) in [('army', 'Armee'), ('report', 'Bericht')]) {
      final tile = find.byKey(ValueKey('more-$key'));
      final badge = find.descendant(of: tile, matching: find.text(key == 'army' ? '1' : '2'));
      expect(tester.getRect(badge).bottom, lessThanOrEqualTo(tester.getRect(find.descendant(of: tile, matching: find.text(title))).top), reason: key);
    }
    await tester.enterText(find.byKey(const ValueKey('moreSearch')), 'e');
    await tester.pumpAndSettle();
    for (final row in tileRows(tester)) {
      for (final tile in row) {
        expect(tile.height, moreOrLessEquals(row.first.height));
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the report counts one entry and several entries', (tester) async {
    for (final (locale, count, text) in const [
      (Locale('en'), 1, '1 entry'),
      (Locale('en'), 2, '2 entries'),
      (Locale('de'), 1, '1 Eintrag'),
      (Locale('de'), 2, '2 Einträge'),
    ]) {
      await open(tester, locale: locale, reportCount: count);
      await openMore(tester);
      expect(find.descendant(of: find.byKey(const ValueKey('more-report')), matching: find.text(text)), findsOneWidget, reason: text);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the tiles run their action: autopilot, army, report', (tester) async {
    await open(tester);
    for (final k in ['autopilot', 'army', 'report']) {
      await openMore(tester);
      await tapKey(tester, 'more-$k');
      expectAllClosed(k);
    }
    expect(calls, ['autopilot', 'needs', 'report']);
  });

  testWidgets('the quick actions: quick save, go to city, find settler, rival capital, last autosave', (tester) async {
    await open(tester);
    for (final k in ['quick-save', 'quick-city', 'quick-settler', 'quick-rival', 'quick-autosave']) {
      await openMore(tester);
      await tapKey(tester, k);
      expectAllClosed(k);
    }
    expect(calls, ['autosave', 'city', 'settler', 'rival', 'load_autosave']);
  });

  testWidgets('without a rival city there is no rival quick action', (tester) async {
    await open(tester, rival: false);
    await openMore(tester);
    expect(find.byKey(const ValueKey('quick-rival')), findsNothing);
  });

  testWidgets('Game: quick save, last autosave and main menu (set apart); a new game begins from the main menu', (tester) async {
    await open(tester);
    for (final k in ['autosave', 'load_autosave', 'main_menu']) {
      await openMore(tester);
      await tapKey(tester, 'more-saveload');
      expect(find.byKey(const ValueKey('more-new_game')), findsNothing);
      await tapKey(tester, 'more-$k');
      expectAllClosed(k);
    }
    expect(calls, ['autosave', 'load_autosave', 'main_menu']);
    // Who looks for a new game finds the way there.
    for (final word in ['new', 'New game']) {
      await openMore(tester);
      await tester.enterText(find.byKey(const ValueKey('moreSearch')), word);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('found-more-main_menu')), findsOneWidget, reason: word);
      await tester.tap(find.byKey(const ValueKey('hudWindowClose')));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('without a main menu to go to, a new game is offered here', (tester) async {
    await open(tester, canLeave: false);
    await openMore(tester);
    await tapKey(tester, 'more-saveload');
    expect(find.byKey(const ValueKey('more-main_menu')), findsNothing);
    await tapKey(tester, 'more-new_game');
    expect(calls, ['new_game']);
  });

  testWidgets('Help opens the guide over More, which stays with its search', (tester) async {
    await open(tester);
    await openMore(tester);
    await tester.enterText(find.byKey(const ValueKey('moreSearch')), 'help');
    await tester.pumpAndSettle();
    await tapKey(tester, 'more-help');
    expect(calls, ['how_to_play']);
    expect(find.byType(MoreWindow), findsOneWidget);
    expect(find.byKey(const ValueKey('morePageBack')), findsNothing, reason: 'no page between');
    expect(tester.widget<TextField>(find.byKey(const ValueKey('moreSearch'))).controller!.text, 'help');
  });

  testWidgets('Players and Settings hold the rest of the old menu', (tester) async {
    await open(tester);
    final groups = {
      'players': ['switch_player'],
      'settings': ['map_style'],
    };
    final expected = <String>[];
    for (final g in groups.entries) {
      for (final k in g.value) {
        await openMore(tester);
        await tapKey(tester, 'more-${g.key}');
        await tapKey(tester, 'more-$k');
        expectAllClosed(k);
        expected.add(k);
      }
    }
    expect(calls, expected);
  });

  String title(WidgetTester tester) => tester
      .widget<HudWindow>(find.byType(HudWindow))
      .title;

  testWidgets('the pages replace the content of the one More window; "‹" goes back one level', (tester) async {
    await open(tester);
    await loadGame(tester);
    await openMore(tester);
    for (final p in {
      'saveload': {'save': 'Save game', 'load': 'Load game', 'recording': 'Recording'},
      'players': {'player_management': 'Manage players'},
      'settings': {'ai_difficulty': 'AI difficulty'},
    }.entries) {
      await tapKey(tester, 'more-${p.key}');
      final group = title(tester);
      for (final sub in p.value.entries) {
        await tapKey(tester, 'more-${sub.key}');
        expect(find.byType(HudWindow), findsOneWidget, reason: 'one window only');
        expect(title(tester), sub.value);
        expect(tester.takeException(), isNull, reason: sub.key);
        await tapKey(tester, 'morePageBack');
        expect(title(tester), group);
      }
      await tapKey(tester, 'morePageBack');
      expect(title(tester), 'More');
      expect(find.byKey(const ValueKey('morePageBack')), findsNothing);
    }
    expect(calls, isEmpty);
  });

  testWidgets('"✕" closes everything from a page; Android back and Escape go one level back', (tester) async {
    await open(tester);
    Future<void> deep() async {
      await openMore(tester);
      await tapKey(tester, 'more-settings');
      await tapKey(tester, 'more-ai_difficulty');
    }

    await deep();
    await tapKey(tester, 'hudWindowClose');
    expectAllClosed('✕');

    for (final back in <Future<void> Function()>[
      () async => tester.binding.handlePopRoute(),
      () async => tester.sendKeyEvent(LogicalKeyboardKey.escape),
    ]) {
      await deep();
      await back();
      await tester.pumpAndSettle();
      expect(title(tester), 'Settings');
      await back();
      await tester.pumpAndSettle();
      expect(title(tester), 'More');
      await back();
      await tester.pumpAndSettle();
      expectAllClosed('back from the start');
    }
  });

  testWidgets('a swipe from the left edge goes one level back on iOS', (tester) async {
    await open(tester);
    await openMore(tester);
    await tapKey(tester, 'more-settings');
    await tester.flingFrom(const Offset(5, 400), const Offset(200, 0), 1000);
    await tester.pumpAndSettle();
    expect(title(tester), 'More');
    await tester.flingFrom(const Offset(5, 400), const Offset(200, 0), 1000);
    await tester.pumpAndSettle();
    expectAllClosed('swipe from the start');
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('the More door leads from a page to the start of the window, from the start to the map', (tester) async {
    await open(tester);
    await openMore(tester);
    await tapKey(tester, 'more-settings');
    await tapKey(tester, 'more-ai_difficulty');
    await tester.tap(find.byKey(const ValueKey('barMore')).last);
    await tester.pumpAndSettle();
    expect(title(tester), 'More');
    await tester.tap(find.byKey(const ValueKey('barMore')).last);
    await tester.pumpAndSettle();
    expectAllClosed('the door on the start');
  });

  testWidgets('AI difficulty: one opponent keeps the page open, all go back to Settings with a message', (tester) async {
    await open(tester);
    await loadGame(tester);
    await openMore(tester);
    await tapKey(tester, 'more-settings');
    await tapKey(tester, 'more-ai_difficulty');
    // The chips of the single opponents (the first chip is "All").
    final chips = find.byType(ChoiceChip);
    expect(chips, findsAtLeastNWidgets(3));
    await tester.tap(chips.at(1));
    await tester.pumpAndSettle();
    await tapKey(tester, 'difficulty:${AiDifficulty.medium.name}');
    expect(title(tester), 'AI difficulty');
    await tapKey(tester, 'difficulty-for:all');
    await tapKey(tester, 'difficulty:${AiDifficulty.easy.name}');
    expect(title(tester), 'Settings');
    expect(find.byType(SnackBar), findsWidgets);
  });

  testWidgets('saving from the Save game page closes the window to the map', (tester) async {
    await open(tester);
    await loadGame(tester);
    await openMore(tester);
    await tapKey(tester, 'more-saveload');
    await tapKey(tester, 'more-save');
    // As on a loaded machine: the game is written with a pause (a timer of the test's clock) between all pieces.
    final slice = SaveGameService.slice;
    SaveGameService.slice = Duration.zero;
    addTearDown(() => SaveGameService.slice = slice);
    await tester.tap(find.byKey(const ValueKey('saveButton')));
    // Writing the save takes turns on the test's clock (those pauses) and in real time (packing it in an isolate):
    // both go on until the window is closed. (The bound only ends a test whose save never does.)
    final waited = Stopwatch()..start();
    while (find.byType(MoreWindow).evaluate().isNotEmpty && waited.elapsed < const Duration(seconds: 30)) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expectAllClosed('saving');
    expect(find.byType(SnackBar), findsWidgets);
  });

  testWidgets('"‹ More" goes back from a group page', (tester) async {
    await open(tester);
    await openMore(tester);
    await tapKey(tester, 'more-settings');
    expect(find.byKey(const ValueKey('morePageBack')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('morePageBack')));
    await tester.pumpAndSettle();
    // More is back (its list stayed scrolled to the tile that was tapped).
    expect(find.byKey(const ValueKey('more-settings')), findsOneWidget);
    expect(find.byKey(const ValueKey('morePageBack')), findsNothing);
  });

  testWidgets('the search finds tiles and the entries inside the pages', (tester) async {
    await open(tester);
    await openMore(tester);
    await tester.enterText(find.byKey(const ValueKey('moreSearch')), 'record');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('found-more-recording')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('found-more-recording')));
    await tester.pumpAndSettle();
    expect(title(tester), 'Recording');
    // "‹" goes up a level (Game), then to the start, where the search still stands.
    await tapKey(tester, 'morePageBack');
    expect(title(tester), 'Game');
    await tapKey(tester, 'morePageBack');
    expect(find.text('record'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('moreSearch')), 'zzzz');
    await tester.pumpAndSettle();
    expect(find.text('Nothing found.'), findsOneWidget);
  });

  testWidgets('the defence view is a tool on the map: an icon on a phone, labelled on a wide screen', (tester) async {
    await open(tester);
    expect(find.byKey(const ValueKey('defenseView')), findsOneWidget);
    expect(find.text('Defence'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('defenseView')));
    expect(calls, ['defence']);
    await open(tester, size: const Size(844, 390));
    expect(find.text('Defence'), findsOneWidget);
  });

  testWidgets('the defence view is no tile and no search result of More, the tool on the map stays', (tester) async {
    for (final developer in [false, true]) {
      DeveloperMode.instance.value = developer;
      for (final size in const [Size(390, 844), Size(844, 390), Size(360, 640), Size(1280, 800)]) {
        await open(tester, size: size);
        expect(find.byKey(const ValueKey('defenseView')), findsOneWidget, reason: '$size');
        await openMore(tester);
        expect(find.byKey(const ValueKey('more-defence')), findsNothing);
        await tester.enterText(find.byKey(const ValueKey('moreSearch')), 'defence');
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('more-defence')), findsNothing);
        expect(find.byKey(const ValueKey('found-more-defence')), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('players and recording are there in the developer mode only', (tester) async {
    for (final developer in [false, true]) {
      DeveloperMode.instance.value = developer;
      final shown = developer ? findsOneWidget : findsNothing;
      await open(tester);
      await openMore(tester);
      expect(find.byKey(const ValueKey('more-players')), shown);
      for (final (query, key) in [('record', 'recording'), ('switch player', 'switch_player'), ('manage', 'player_management')]) {
        await tester.enterText(find.byKey(const ValueKey('moreSearch')), query);
        await tester.pumpAndSettle();
        expect(find.byKey(ValueKey('found-more-$key')), shown, reason: query);
      }
      await tester.enterText(find.byKey(const ValueKey('moreSearch')), '');
      await tester.pumpAndSettle();
      await tapKey(tester, 'more-saveload');
      expect(find.byKey(const ValueKey('more-recording')), shown);
      expect(find.byKey(const ValueKey('more-save')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the player chip switches in the developer mode only, else it shows who plays', (tester) async {
    for (final developer in [false, true]) {
      DeveloperMode.instance.value = developer;
      var switched = 0;
      await open(tester, size: const Size(1280, 800), onSwitchPlayer: () => switched++);
      final chip = find.byWidgetPredicate((w) => w is Tooltip && (w.message?.startsWith('Playing: ') ?? false));
      expect(chip, findsOneWidget);
      expect(tester.widget<Tooltip>(chip).message!.contains('tap to switch'), developer);
      final ink = tester.widget<InkWell>(find.descendant(of: chip, matching: find.byType(InkWell)));
      expect(ink.onTap != null, developer);
      await tester.tap(chip);
      await tester.pumpAndSettle(const Duration(seconds: 2));
      expect(switched, developer ? 1 : 0);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('without a city there is no "Go to city" quick action', (tester) async {
    await open(tester, hasCity: false);
    await openMore(tester);
    expect(find.byKey(const ValueKey('quick-city')), findsNothing);
    expect(find.byKey(const ValueKey('quick-settler')), findsOneWidget);
  });

  testWidgets('a limited More (the small 3D entry) offers only the new game', (tester) async {
    await open(tester, limited: true);
    await openMore(tester);
    expect(find.byKey(const ValueKey('more-new_game')), findsOneWidget);
    expect(find.byKey(const ValueKey('more-saveload')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('more-new_game')));
    await tester.pumpAndSettle();
    expect(calls, ['new_game']);
    expectAllClosed('new game');
  });

  testWidgets('Map detail shows its choices and marks the one in use', (tester) async {
    final before = MapQualityControl.instance;
    addTearDown(() => MapQualityControl.instance = before);
    SharedPreferences.setMockInitialValues({});
    MapQualityControl.instance = MapQualityControl(probe: () => const DeviceHints());
    await open(tester, realistic: true);
    await openMore(tester);
    await tapKey(tester, 'more-settings');
    ChoiceChip chip(MapQuality q) => tester.widget<ChoiceChip>(find.byKey(ValueKey('map-detail:${q.name}')));
    expect([for (final q in MapQuality.values) chip(q).selected], [true, false, false, false]);
    await tapKey(tester, 'map-detail:medium');
    expect(MapQualityControl.instance.setting, MapQuality.medium);
    expect(chip(MapQuality.medium).selected, isTrue, reason: 'the page stays open and shows the choice');
  });

  testWidgets('every key the game screen\'s menu runs is reachable in More (read from the source)', (tester) async {
    final src = File('lib/screens/game_screen.dart').readAsStringSync();
    final start = src.indexOf('Future<void> _menuAction(String value) async {');
    expect(start, greaterThan(0));
    final end = src.indexOf('\n  }\n', start);
    final body = src.substring(start, end);
    // statistics, diplomacy and research are the doors of the bar.
    final keys = {for (final m in RegExp(r"case '([a-z_0-9]+)'").allMatches(body)) m.group(1)!}
      ..removeAll({'statistics', 'diplomacy', 'research'});
    expect(keys, isNotEmpty);
    await open(tester, realistic: true);
    final reached = <String>{};
    final pages = {
      'saveload': ['autosave', 'load_autosave', 'main_menu'],
      'players': ['switch_player'],
      'settings': ['map_style'],
    };
    for (final p in pages.entries) {
      await openMore(tester);
      await tapKey(tester, 'more-${p.key}');
      for (final k in p.value) {
        if (find.byKey(ValueKey('more-$k')).evaluate().isNotEmpty) reached.add(k);
      }
      await tester.tap(find.byKey(const ValueKey('morePageBack')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('hudWindowClose')));
      await tester.pumpAndSettle();
    }
    await openMore(tester);
    if (find.byKey(const ValueKey('more-autopilot')).evaluate().isNotEmpty) reached.add('autopilot');
    // (the Help tile opens the guide itself)
    if (find.byKey(const ValueKey('more-help')).evaluate().isNotEmpty) reached.add('how_to_play');
    await tester.tap(find.byKey(const ValueKey('hudWindowClose')));
    await tester.pumpAndSettle();
    // A new game has its place where there is no main menu.
    await tester.pumpWidget(const SizedBox());
    await open(tester, realistic: true, canLeave: false);
    await openMore(tester);
    await tapKey(tester, 'more-saveload');
    if (find.byKey(const ValueKey('more-new_game')).evaluate().isNotEmpty) reached.add('new_game');
    expect(reached, keys, reason: 'a menu key without a place in More (or a place without a key)');
  });
}
