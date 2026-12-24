import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui_scene/quality/device_hints.dart';
import 'package:flutter_city_frontend/ui_scene/quality/map_quality.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_nav.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui_scene/map_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

void main() {
  final calls = <String>[];
  setUp(calls.clear);

  Future<void> open(WidgetTester tester,
      {Size size = const Size(390, 844), bool rival = true, bool hasCity = true, bool limited = false, bool realistic = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = eraWorld();
    await tester.pumpWidget(ProviderScope(
      overrides: [if (realistic) mapStyleProvider.overrideWith((ref) => MapStyleNotifier(initial: MapStyle.realistic))],
      child: MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(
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
              onSwitchPlayer: () {},
              onClearSelection: () {},
              onDiplomacy: () => calls.add('diplomacy'),
              onStats: () => calls.add('stats'),
              onDefenseView: () => calls.add('defence'),
              moreMenu: MoreMenuData(
                onAction: calls.add,
                canLeaveToMenu: true,
                hasCity: hasCity,
                limited: limited,
                  defenseView: false,
                onDefenseView: () => calls.add('defence-tile'),
                onWorldMap: () => calls.add('world'),
                onJumpToFirstCity: () => calls.add('city'),
                onJumpToSettler: () => calls.add('settler'),
                onJumpToEnemyHQ: rival ? () => calls.add('rival') : null,
                onReport: () => calls.add('report'),
                reportCount: 2,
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
    for (final k in ['autopilot', 'defence', 'army', 'eras', 'world', 'report', 'saveload', 'players', 'settings', 'help']) {
      final f = find.byKey(ValueKey('more-$k'));
      await tester.ensureVisible(f);
      expect(f, findsOneWidget, reason: k);
    }
    expect(find.text('Manual'), findsOneWidget);
  });

  testWidgets('the tiles run their action: autopilot, defence, army, world map, report', (tester) async {
    await open(tester);
    for (final k in ['autopilot', 'defence', 'army', 'world', 'report']) {
      await openMore(tester);
      await tapKey(tester, 'more-$k');
      expectAllClosed(k);
    }
    expect(calls, ['autopilot', 'defence-tile', 'needs', 'world', 'report']);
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

  testWidgets('Save & load: save, load, quick save, last autosave, new game and main menu (set apart)', (tester) async {
    await open(tester);
    for (final k in ['save', 'load', 'autosave', 'load_autosave', 'new_game', 'main_menu']) {
      await openMore(tester);
      await tapKey(tester, 'more-saveload');
      await tapKey(tester, 'more-$k');
      expectAllClosed(k);
    }
    expect(calls, ['save', 'load', 'autosave', 'load_autosave', 'new_game', 'main_menu']);
  });

  testWidgets('Players, Settings and Help hold the rest of the old menu', (tester) async {
    await open(tester);
    final groups = {
      'players': ['player_management', 'switch_player'],
      'settings': ['ai_difficulty', 'recording', 'map_style'],
      'help': ['first_steps', 'how_to_play'],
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
    expect(calls, ['recording']);
    await openMore(tester);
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
      'saveload': ['save', 'load', 'autosave', 'load_autosave', 'new_game', 'main_menu'],
      'players': ['player_management', 'switch_player'],
      'settings': ['ai_difficulty', 'recording', 'map_style'],
      'help': ['first_steps', 'how_to_play'],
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
    expect(reached, keys, reason: 'a menu key without a place in More (or a place without a key)');
  });
}
