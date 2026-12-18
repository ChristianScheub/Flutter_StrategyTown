// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_nav.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_window.dart';
import 'package:flutter_city_frontend/ui3d/hud/stats_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'era_world.dart';

/// The windows over the map keep the bottom bar: a door switches the window,
/// the lit door closes it, the round button works from a window.
void main() {
  final calls = <String>[];
  setUp(calls.clear);

  Future<void> open(WidgetTester tester, {Size size = const Size(390, 844), bool provide = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = eraWorld();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(state);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: HudStyle.theme(ThemeData()),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => GameHud3D(
              gameState: state,
              selection: ResolvedSelection(Selection.none, state),
              map: const ColoredBox(color: Colors.green),
              actions: const SizedBox(),
              onEndTurn: () => calls.add('end'),
              onJumpToFirstCity: () {},
              onJumpToSettler: () {},
              onResearch: () => calls.add('research'),
              onSwitchPlayer: () {},
              onClearSelection: () {},
              onDiplomacy: () {
                calls.add('diplomacy');
                HudWindow.show(ctx, const HudWindow(title: 'Second window', child: SizedBox()), door: HudDoor.diplomacy);
              },
              onStats: () {
                calls.add('stats');
                Stats3D.show(ctx);
              },
              moreMenu: MoreMenuData(
                onAction: calls.add,
                map3d: true,
                canLeaveToMenu: true,
                defenseView: false,
                onDefenseView: null,
                onWorldMap: () {},
                onJumpToFirstCity: () {},
                onJumpToSettler: () {},
                onJumpToEnemyHQ: null,
                onReport: null,
                reportCount: null,
                onNeeds: null,
                needs: 0,
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('a window shows the bar under it, with its door lit', (tester) async {
    await open(tester);
    expect(find.byType(HudBar), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('barEmpire')));
    await tester.pumpAndSettle();
    expect(find.byType(Stats3D), findsOneWidget);
    expect(find.byType(HudBar), findsNWidgets(2), reason: 'the map\'s bar and the window\'s copy');
    // The window ends above the bar.
    final bar = tester.getRect(find.byType(HudBar).last);
    expect(tester.getRect(find.byType(Stats3D)).bottom, lessThanOrEqualTo(bar.top + 0.5));
  });

  testWidgets('another door closes the window and opens its own', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('barEmpire')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('diplomacyButton')).last);
    await tester.pumpAndSettle();
    // The second window opened, the first one is gone, and the bar stands under it with its own door lit.
    expect(find.byType(Stats3D), findsNothing);
    expect(find.text('Second window'), findsOneWidget);
    expect(calls, ['stats', 'diplomacy']);
    expect(find.byType(HudBar), findsNWidgets(2));
  });

  testWidgets('the lit door only closes its window', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('barEmpire')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('barEmpire')).last);
    await tester.pumpAndSettle();
    expect(find.byType(Stats3D), findsNothing);
    expect(calls, ['stats'], reason: 'it did not open a second window');
  });

  testWidgets('the round button ends the turn from a window and closes it', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('barEmpire')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('END TURN').last);
    await tester.pumpAndSettle();
    expect(calls, ['stats', 'end']);
    expect(find.byType(Stats3D), findsNothing);
  });

  testWidgets('More keeps the bar too; its door closes it, a tile still works', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await tester.pumpAndSettle();
    expect(find.byType(MoreWindow), findsOneWidget);
    expect(find.byType(HudBar), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('barMore')).last);
    await tester.pumpAndSettle();
    expect(find.byType(MoreWindow), findsNothing);
    await tester.tap(find.byKey(const ValueKey('barMore')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('more-autopilot')));
    await tester.pumpAndSettle();
    expect(calls, ['autopilot']);
  });

  testWidgets('on a big screen the bar is a rail at the left, windows start beside it', (tester) async {
    await open(tester, size: const Size(1280, 800));
    final rail = tester.getRect(find.byKey(const ValueKey('hudBar')));
    expect(rail.left, 0);
    expect(rail.width, HudBar.railWidth);
    final lefts = {
      for (final k in ['barEmpire', 'researchColumnButton', 'diplomacyButton', 'barMore'])
        tester.getRect(find.byKey(ValueKey(k))).left,
    };
    expect(lefts.length, 1, reason: 'the doors stand in one column');
    await tester.tap(find.byKey(const ValueKey('barEmpire')));
    await tester.pumpAndSettle();
    expect(find.byType(Stats3D), findsOneWidget);
    expect(tester.getRect(find.byType(Stats3D)).left, greaterThanOrEqualTo(HudBar.railWidth - 0.5));
    // The round button sits in the rail.
    expect(tester.getRect(find.text('END TURN').last).right, lessThanOrEqualTo(HudBar.railWidth));
  });

  testWidgets('a phone held sideways keeps the bar at the bottom', (tester) async {
    await open(tester, size: const Size(844, 390));
    final bar = tester.getRect(find.byKey(const ValueKey('hudBar')));
    expect(bar.bottom, greaterThan(380));
    expect(bar.top, greaterThan(300), reason: 'a bar at the bottom, not a rail running down the side');
    expect(bar.width, greaterThan(HudBar.railWidth * 2), reason: 'wider than a rail');
  });

  testWidgets('a window opened without a HUD has no bar', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(gameStateProvider.notifier).loadGameState(eraWorld());
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => Stats3D.show(c), child: const Text('go'))))),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.byType(Stats3D), findsOneWidget);
    expect(find.byType(HudBar), findsNothing);
  });
}
