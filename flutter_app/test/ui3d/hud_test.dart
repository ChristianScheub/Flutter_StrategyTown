import 'package:flutter_city_frontend/utils/amounts.dart';
// ignore: deprecated_member_use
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

  Widget hud(Selection selection, {Size size = const Size(1280, 800), GameState? game}) => MediaQuery(
        data: MediaQueryData(size: size),
        child: MaterialApp(
          theme: HudStyle.theme(ThemeData()),
          home: Scaffold(
            body: GameHud3D(
              gameState: game ?? state,
              selection: ResolvedSelection(selection, state),
              map: const ColoredBox(color: Colors.green, key: ValueKey('map')),
              menu: const Icon(Icons.menu),
              actions: const Text('ACTIONS'),
              onEndTurn: () => calls.add('end'),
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

  testWidgets('players and resources fit on a phone', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(hud(Selection.none, size: const Size(390, 844)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // On a phone the players start as a small pill to leave the map free.
    expect(find.byKey(const ValueKey('playersPill')), findsOneWidget);
    expect(find.text('AI Opponent'), findsNothing);
    expect(tester.getSize(find.byKey(const ValueKey('playersPill'))).height, greaterThanOrEqualTo(HudStyle.touch));
    await tester.tap(find.byKey(const ValueKey('playersPill')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Player (you)'), findsOneWidget);
    expect(find.text('AI Opponent'), findsOneWidget);
    expect(find.textContaining('0 cities'), findsWidgets);
    // The open list leads on to the full statistics.
    await tester.tap(find.byKey(const ValueKey('fullStatistics')));
    expect(calls, ['stats']);
    // And closes again.
    await tester.tap(find.text('Players · score · era'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('playersPill')), findsOneWidget);
  });

  testWidgets('with fog of war the others\' units are counted as far as they are seen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(hud(Selection.none, size: const Size(390, 844), game: state.copyWith(fogOfWar: true)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('playersPill')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // The computer's unit stands far away: not seen, and it is not counted.
    expect(find.textContaining('0 units seen'), findsOneWidget);
    expect(find.textContaining('fighters'), findsOneWidget, reason: 'only my own line counts fighters');
    expect(find.text('Eliminated'), findsNothing);
  });

  testWidgets('on a phone an open panel is full width with end turn above it', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(hud(const Selection(unitId: 'u1'), size: const Size(390, 844)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('stackedBottom')), findsOneWidget);
    final panel = tester.getRect(find.text('ACTIONS'));
    final endTurn = tester.getRect(find.text('END TURN'));
    expect(endTurn.bottom, lessThan(panel.top));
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
              menu: const Icon(Icons.menu),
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
          menu: const Icon(Icons.menu),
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

  testWidgets('on a phone the open players list closes when the map is touched', (tester) async {
    await tester.pumpWidget(hud(Selection.none, size: const Size(390, 844)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('playersPill')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('playersPill')), findsNothing, reason: 'the list is open');
    await tester.tapAt(const Offset(120, 500));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('playersPill')), findsOneWidget);
  });

  testWidgets('the players list shows a war with a symbol', (tester) async {
    final war = state.copyWith(
        diplomacy: state.diplomacy.withRelation('player', 'ai_player', const Relation(DiplomaticStatus.war, since: 5)));
    await tester.pumpWidget(MaterialApp(
      theme: HudStyle.theme(ThemeData()),
      home: Scaffold(
        body: GameHud3D(
          gameState: war,
          selection: ResolvedSelection(Selection.none, war),
          map: const SizedBox.expand(),
          menu: const Icon(Icons.menu),
          actions: const SizedBox.shrink(),
          onEndTurn: () {},
          onJumpToFirstCity: () {},
          onJumpToSettler: () {},
          onResearch: () {},
          onSwitchPlayer: () {},
          onClearSelection: () {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('relation-ai_player-war')), findsOneWidget);
  });
}
