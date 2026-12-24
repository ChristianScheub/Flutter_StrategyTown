import 'package:flutter_city_frontend/utils/amounts.dart';
// ignore: deprecated_member_use
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_city_frontend/ui3d/hud/hud_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'fake_map.dart';

void main() {
  final state = GameState(
    map: TileMap(),
    // The computer still has a unit far away: a game that runs, not one
    // that has ended (that shows "RESULTS" instead of END TURN).
    units: const [
      TestUnit(id: 'u1', position: Position(x: 0, y: 0), ownerID: 'player'),
      TestUnit(id: 'ai1', position: Position(x: 40, y: 40), ownerID: 'ai_player'),
    ],
    buildings: const [],
    resources: ResourcesCollection.initial(),
    cameraPosition: const Position(x: 0, y: 0),
    turn: 7,
    playerManager: PlayerManager.withDefaultPlayersAndAI(),
    currentPlayerId: 'player',
  );

  final calls = <String>[];

  Widget hud(Selection selection, {Size size = const Size(1280, 800), GameState? game, int? needs, bool busy = false, VoidCallback? onNeeds}) => MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(
          theme: HudStyle.theme(ThemeData()),
          home: Scaffold(
            body: GameHud3D(
              gameState: game ?? state,
              selection: ResolvedSelection(selection, state),
              map: const ColoredBox(color: Colors.green, key: ValueKey('map')),
              actions: const Text('ACTIONS'),
              onEndTurn: () => calls.add('end'),
              needs: needs,
              onNeeds: onNeeds,
              turnBusy: busy,
              onJumpToFirstCity: () => calls.add('city'),
              onJumpToSettler: () => calls.add('settler'),
              onResearch: () => calls.add('research'),
              onSwitchPlayer: () => calls.add('switch'),
              onClearSelection: () => calls.add('clear'),
              onStats: () => calls.add('stats'),
            ),
          ),
        ),
      );

  setUp(calls.clear);

  testWidgets('a tap on the middle of End turn ends the round, also while something needs the player', (tester) async {
    await tester.pumpWidget(hud(Selection.none, needs: 1));
    await tester.pumpAndSettle();
    final button = find.ancestor(of: find.text('END TURN'), matching: find.byType(InkWell)).first;
    await tester.tapAt(tester.getCenter(button));
    expect(calls, ['end']);
  });

  testWidgets('while the computers play, only the spinner of the end turn button asks for frames', (tester) async {
    await tester.pumpWidget(hud(Selection.none, needs: 1));
    await tester.pumpAndSettle();
    // The player ends the round: nothing is left to do, and the computers are on.
    await tester.pumpWidget(hud(Selection.none, needs: 0, busy: true));
    await tester.pump(const Duration(milliseconds: 500));
    var frames = 0;
    for (var i = 0; i < 300; i++) {
      if (tester.binding.hasScheduledFrame) frames++;
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(frames, lessThanOrEqualTo(4));
  });

  testWidgets('the actions show only while something is selected', (tester) async {
    await tester.pumpWidget(hud(Selection.none));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('map')), findsOneWidget);
    expect(find.text('ACTIONS'), findsNothing);
    // The round is on the end turn button only: no second chip in the top bar.
    expect(find.text('Round 7'), findsOneWidget);
    // The dark band behind the resource row lets taps through to the map.
    final scrim = find.byKey(const ValueKey('topScrim'));
    expect(scrim, findsOneWidget);
    expect(find.ancestor(of: scrim, matching: find.byType(IgnorePointer)), findsWidgets);

    await tester.pumpWidget(hud(const Selection(unitId: 'u1')));
    await tester.pumpAndSettle();
    expect(find.text('ACTIONS'), findsOneWidget);
  });

  testWidgets('buttons and keys reach the game screen', (tester) async {
    await tester.pumpWidget(hud(const Selection(unitId: 'u1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('END TURN'));
    await tester.tap(find.byKey(const ValueKey('researchButton')));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    expect(calls, ['end', 'research', 'end', 'clear', 'research']);
  });

  testWidgets('Esc goes step by step: a pick, then what is open, then the selection', (tester) async {
    var picking = true, open = true;
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(
        body: GameHud3D(
          gameState: state,
          selection: ResolvedSelection(const Selection(unitId: 'u1'), state),
          map: const SizedBox.expand(),
          actions: const SizedBox(),
          onEndTurn: () {},
          onJumpToFirstCity: () {},
          onJumpToSettler: () {},
          onResearch: () {},
          onSwitchPlayer: () {},
          onClearSelection: () => calls.add('clear'),
          onCancelPick: () {
            if (!picking) return false;
            picking = false;
            calls.add('pick');
            return true;
          },
          onCloseOverlay: () {
            if (!open) return false;
            open = false;
            calls.add('overlay');
            return true;
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    }
    expect(calls, ['pick', 'overlay', 'clear']);
  });

  testWidgets('B, M, A, Space, ? and the right button', (tester) async {
    const two = [
      TestUnit(id: 'a', position: Position(x: 0, y: 0), ownerID: 'player'),
      TestUnit(id: 'b', position: Position(x: 2, y: 0), ownerID: 'player'),
      TestUnit(id: 'ai1', position: Position(x: 40, y: 40), ownerID: 'ai_player'),
    ];
    final game = state.copyWith(units: two);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(
        body: GameHud3D(
          gameState: game,
          selection: ResolvedSelection(Selection.none, game),
          map: const ColoredBox(color: Colors.green, key: ValueKey('map')),
          actions: const SizedBox(),
          onEndTurn: () => calls.add('end'),
          onJumpToFirstCity: () {},
          onJumpToSettler: () {},
          onResearch: () {},
          onSwitchPlayer: () {},
          onClearSelection: () => calls.add('clear'),
          onFocusUnit: (u) => calls.add(u.id),
          hasOrder: (id) => id == 'a',
          onFoundCity: () => calls.add('found'),
          onWorldMap: () => calls.add('world'),
          onArmy: () => calls.add('army'),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    for (final k in [LogicalKeyboardKey.keyB, LogicalKeyboardKey.keyM, LogicalKeyboardKey.keyA, LogicalKeyboardKey.space]) {
      await tester.sendKeyEvent(k);
    }
    expect(calls, ['found', 'world', 'army', 'b']);
    calls.clear();

    final middle = tester.getCenter(find.byKey(const ValueKey('map')));
    await tester.tapAt(middle, buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
    expect(calls, ['clear']);
    await tester.dragFrom(middle, const Offset(80, 0), buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
    await tester.tapAt(middle);
    expect(calls, ['clear']);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '?');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(find.text('Next idle unit'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Next idle unit'), findsNothing);
    expect(calls, ['clear']);
  });

  testWidgets('resources and the era chip fit on a phone; the players list lives in Empire', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(hud(Selection.none, size: const Size(390, 844)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // No players pill on the map any more: the list is the overview of the Empire door.
    expect(find.byKey(const ValueKey('playersPill')), findsNothing);
    expect(find.text('AI Opponent'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('barEmpire')));
    expect(calls, ['stats']);
  });

  testWidgets('on a phone an open panel is full width and stands above the bar with end turn', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(hud(const Selection(unitId: 'u1'), size: const Size(390, 844)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final panel = tester.getRect(find.text('ACTIONS'));
    final endTurn = tester.getRect(find.text('END TURN'));
    // The bar never moves and is never covered: the panel stands above it.
    expect(endTurn.top, greaterThan(panel.bottom));
    expect(tester.getRect(find.byKey(const ValueKey('hudBar'))).top, greaterThanOrEqualTo(panel.bottom));
    await tester.tap(find.text('END TURN'));
    expect(calls, ['end']);
    // Back and forth between the two layouts keeps one of each.
    await tester.pumpWidget(hud(Selection.none, size: const Size(390, 844)));
    await tester.pumpAndSettle();
    await tester.pumpWidget(hud(const Selection(unitId: 'u1'), size: const Size(390, 844)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('END TURN'), findsOneWidget);
  });

  testWidgets('a phone held sideways keeps the panel beside the turn buttons', (tester) async {
    tester.view.physicalSize = const Size(667, 375);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(hud(const Selection(unitId: 'u1'), size: const Size(667, 375)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('stackedBottom')), findsNothing);
    expect(find.text('ACTIONS'), findsOneWidget);
  });

  /// Taps at [at] on the end turn button and tells what that did.
  Future<List<String>> tapAt(WidgetTester tester, Offset at) async {
    calls.clear();
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    return List.of(calls);
  }

  for (final (name, size) in const [('on a desktop', Size(1440, 900)), ('on a phone', Size(390, 844))]) {
    testWidgets('the "needs you" badge leaves the whole round button to end the turn, $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(hud(Selection.none, size: size, needs: 1, onNeeds: () => calls.add('needs')));
      await tester.pumpAndSettle();

      final circle = tester.getRect(find.ancestor(of: find.text('END TURN'), matching: find.byType(InkWell)).first);
      final r = circle.width / 2;
      // The middle, straight above it, and toward the badge just inside the rim.
      for (final at in [
        circle.center,
        circle.center - Offset(0, r * 0.8),
        circle.center - Offset(r * 0.5, r * 0.5),
        circle.center - Offset(r * 0.68, r * 0.68),
      ]) {
        expect(await tapAt(tester, at), ['end'], reason: 'tap at $at, button $circle');
      }

      final badge = tester.getRect(find.byKey(const Key('needsYou')));
      expect(await tapAt(tester, badge.topLeft + const Offset(14, 14)), ['needs']);
    });
  }

  testWidgets('a click puts the tooltip of a door away until the mouse moves', (tester) async {
    await tester.pumpWidget(hud(Selection.none));
    await tester.pumpAndSettle();
    final door = find.byKey(const ValueKey('barEmpire'));
    final tip = find.textContaining('(S)');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(door));
    await tester.pump(const Duration(seconds: 1));
    expect(tip, findsOneWidget);

    await mouse.down(tester.getCenter(door));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(tip, findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(tip, findsNothing);

    // The mouse moves on: the next visit shows it again.
    await mouse.moveTo(const Offset(600, 300));
    await tester.pumpAndSettle();
    await mouse.moveTo(tester.getCenter(door));
    await tester.pump(const Duration(seconds: 1));
    expect(tip, findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('a new round is announced and the idle units can be stepped through', (tester) async {
    final focused = <String>[];
    GameState at(int turn) => GameState(
          map: TileMap(),
          units: const [
            TestUnit(id: 'a', position: Position(x: 0, y: 0), ownerID: 'player'),
            TestUnit(id: 'b', position: Position(x: 2, y: 0), ownerID: 'player'),
            TestUnit(id: 'ai1', position: Position(x: 40, y: 40), ownerID: 'ai_player'),
          ],
          buildings: const [],
          resources: ResourcesCollection.initial(),
          cameraPosition: const Position(x: 0, y: 0),
          turn: turn,
          playerManager: PlayerManager.withDefaultPlayersAndAI(),
          currentPlayerId: 'player',
        );
    Widget build(GameState s) => MaterialApp(
          theme: HudStyle.theme(ThemeData()),
          home: Scaffold(
            body: GameHud3D(
              gameState: s,
              selection: ResolvedSelection(Selection.none, s),
              map: const SizedBox.expand(),
              actions: const SizedBox(),
              onEndTurn: () {},
              onJumpToFirstCity: () {},
              onJumpToSettler: () {},
              onResearch: () {},
              onSwitchPlayer: () {},
              onClearSelection: () {},
              onFocusUnit: (u) => focused.add(u.id),
            ),
          ),
        );
    await tester.pumpWidget(build(at(3)));
    expect(find.text('ROUND 4'), findsNothing);
    await tester.pumpWidget(build(at(4)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('ROUND 4'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('ROUND 4'), findsNothing, reason: 'the banner goes away by itself');

    await tester.tap(find.byKey(const Key('idleUnits')));
    await tester.tap(find.byKey(const Key('idleUnits')));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    expect(focused, ['a', 'b', 'a']);
  });

  test('large amounts are shortened on a phone', () {
    expect(shortAmount(9999), '9999');
    expect(shortAmount(10999), '10k');
    expect(shortAmount(900000), '900k');
    expect(shortAmount(9999999), '9999k');
    expect(shortAmount(999999999), '999M');
    expect(shortAmount(-12345), '−12k');
    expect(shortCost(10001), '11k');
    expect(shortCost(9999999), '10M');
  });

  testWidgets('once the game has ended the round button shows the results', (tester) async {
    final over = GameState(
      map: TileMap(),
      units: const [TestUnit(id: 'u1', position: Position(x: 0, y: 0), ownerID: 'player')],
      buildings: const [],
      resources: ResourcesCollection.initial(),
      cameraPosition: const Position(x: 0, y: 0),
      turn: 7,
      playerManager: PlayerManager.withDefaultPlayersAndAI(),
      currentPlayerId: 'player',
    );
    expect(over.isGameOver, isTrue);
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(
        body: GameHud3D(
          gameState: over,
          selection: ResolvedSelection(Selection.none, over),
          map: const SizedBox.expand(),
          actions: const SizedBox.shrink(),
          onEndTurn: () => calls.add('results'),
          onJumpToFirstCity: () {},
          onJumpToSettler: () {},
          onResearch: () {},
          onSwitchPlayer: () {},
          onClearSelection: () {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('END TURN'), findsNothing);
    await tester.tap(find.text('RESULTS'));
    expect(calls, ['results']);
  });


}
