// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_nav.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

void main() {
  final calls = <String>[];
  setUp(calls.clear);

  Future<void> open(WidgetTester tester, {Size size = const Size(390, 844), bool rival = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = eraWorld();
    await tester.pumpWidget(ProviderScope(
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
                map3d: true,
                canLeaveToMenu: true,
                autopilotLabel: 'Manual',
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
                onMastery: () => calls.add('mastery'),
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
    }
    expect(calls, ['autopilot', 'defence-tile', 'needs', 'world', 'report']);
  });

  testWidgets('the quick actions: quick save, go to city, find settler, rival capital, last autosave', (tester) async {
    await open(tester);
    for (final k in ['quick-save', 'quick-city', 'quick-settler', 'quick-rival', 'quick-autosave']) {
      await openMore(tester);
      await tapKey(tester, k);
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
    }
    expect(calls, ['save', 'load', 'autosave', 'load_autosave', 'new_game', 'main_menu']);
  });

  testWidgets('Players, Settings and Help hold the rest of the old menu', (tester) async {
    await open(tester);
    final groups = {
      'players': ['multiplayer_setup', 'player_management', 'switch_player'],
      'settings': ['map_3d', 'ai_difficulty', 'recording'],
      'help': ['first_steps', 'how_to_play'],
    };
    final expected = <String>[];
    for (final g in groups.entries) {
      for (final k in g.value) {
        await openMore(tester);
        await tapKey(tester, 'more-${g.key}');
        await tapKey(tester, 'more-$k');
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

  testWidgets('the defence view is a labelled tool on the map', (tester) async {
    await open(tester);
    expect(find.text('Defence'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('defenseView')));
    expect(calls, ['defence']);
  });

  testWidgets('every entry of the old menu is still reachable', (tester) async {
    // The old menu: new game, save, load, quick save, last autosave, multiplayer setup,
    // manage players, main menu, recording, statistics, diplomacy, research, autopilot,
    // AI difficulty, switch player, 3D map (and first steps, how to play).
    const old = {
      'new_game', 'save', 'load', 'autosave', 'load_autosave', 'multiplayer_setup', 'player_management',
      'main_menu', 'recording', 'autopilot', 'ai_difficulty', 'switch_player', 'map_3d', 'first_steps', 'how_to_play',
    };
    await open(tester);
    final reached = <String>{};
    final pages = {
      'saveload': ['save', 'load', 'autosave', 'load_autosave', 'new_game', 'main_menu'],
      'players': ['multiplayer_setup', 'player_management', 'switch_player'],
      'settings': ['map_3d', 'ai_difficulty', 'recording'],
      'help': ['first_steps', 'how_to_play'],
    };
    for (final p in pages.entries) {
      await openMore(tester);
      await tapKey(tester, 'more-${p.key}');
      for (final k in p.value) {
        expect(find.byKey(ValueKey('more-$k')), findsOneWidget, reason: k);
        reached.add(k);
      }
      await tester.tap(find.byKey(const ValueKey('morePageBack')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('hudWindowClose')));
      await tester.pumpAndSettle();
    }
    await openMore(tester);
    reached.add('autopilot');
    expect(find.byKey(const ValueKey('more-autopilot')), findsOneWidget);
    expect(reached, old);
  });
}
