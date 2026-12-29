// The map keeps its own controls clear of the notch of a phone held sideways.
// The app still builds on Flutter releases before material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/game_hud_3d.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  for (final (name, size) in [('a phone held sideways', const Size(844, 390)), ('a big screen', const Size(1280, 720))]) {
    testWidgets('the map controls stay inside the safe area on $name', (tester) async {
      late EdgeInsets insets;
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: size, padding: const EdgeInsets.only(left: 47, right: 34)),
          child: Builder(builder: (context) {
            insets = GameHud3D.mapInsetsFor(context, GameState.empty());
            return const SizedBox();
          }),
        ),
      ));
      expect(insets.left, greaterThanOrEqualTo(47));
      expect(insets.right, 34);
    });
  }

  testWidgets('what stands beside the mini map moves in with it', (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<(double, double, double)> left(double notch) async {
      final unit = UnitFactory.createUnit(UnitType.settler, const Position(x: 1, y: 1), ownerID: 'player');
      final state = GameState.empty().copyWith(units: [unit], playerManager: PlayerManager.withDefaultPlayersAndAI(), currentPlayerId: 'player');
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: const Size(844, 390), padding: EdgeInsets.only(left: notch, right: notch)),
            child: Scaffold(
              body: GameHud3D(
                gameState: state,
                selection: ResolvedSelection(Selection(unitId: unit.id), state),
                map: const SizedBox(),
                actions: const SizedBox(width: double.infinity, height: 40),
                missionPanel: const SizedBox(key: ValueKey('goals'), width: 48, height: 48),
                report: const SizedBox(key: ValueKey('report'), width: 100, height: 48),
                onEndTurn: () {},
                onJumpToFirstCity: () {},
                onJumpToSettler: () {},
                onResearch: () {},
                onSwitchPlayer: () {},
                onClearSelection: () {},
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      return (
        tester.getTopLeft(find.byKey(const ValueKey('goals'))).dx,
        tester.getTopRight(find.byKey(const ValueKey('report'))).dx,
        tester.getTopLeft(find.byKey(const ValueKey('actions'))).dx,
      );
    }

    final (goals, report, sheet) = await left(0);
    final (goalsIn, reportIn, sheetIn) = await left(47);
    expect(goalsIn, goals + 47);
    expect(reportIn, report - 47);
    // The panel of the selection does not lie over the goals.
    expect(sheetIn, greaterThanOrEqualTo(sheet + 47));
  });

  testWidgets('only on a phone held sideways do the mission goals lie over the panel of the selection', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (size, onTop) in [(const Size(844, 390), true), (const Size(1024, 600), false), (const Size(390, 844), false)]) {
      tester.view.physicalSize = size;
      final unit = UnitFactory.createUnit(UnitType.settler, const Position(x: 1, y: 1), ownerID: 'player');
      final state = GameState.empty().copyWith(units: [unit], playerManager: PlayerManager.withDefaultPlayersAndAI(), currentPlayerId: 'player');
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: GameHud3D(
              gameState: state,
              selection: ResolvedSelection(Selection(unitId: unit.id), state),
              map: const SizedBox(),
              actions: const SizedBox(width: double.infinity, height: 40),
              missionPanel: const SizedBox(key: ValueKey('goals'), width: 48, height: 48),
              onEndTurn: () {},
              onJumpToFirstCity: () {},
              onJumpToSettler: () {},
              onResearch: () {},
              onSwitchPlayer: () {},
              onClearSelection: () {},
            ),
          ),
        ),
      ));
      await tester.pump();
      // What is painted later lies on top.
      final order = tester.allElements.map((e) => e.widget.key).toList();
      expect(order.indexOf(const ValueKey('goals')) > order.indexOf(const ValueKey('actions')), onTop, reason: '$size');
    }
  });
}
