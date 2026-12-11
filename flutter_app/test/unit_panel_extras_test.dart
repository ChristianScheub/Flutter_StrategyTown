import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/screens/game_screen.dart';
import 'package:flutter_city_frontend/ui3d/hud/wall_plan_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  testWidgets('an architect gets both "Send to…" and the wall plan, not only the first', (tester) async {
    final extra = unitPanelExtras(const Text('SEND'), const Text('PLAN WALLS'));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: extra!)));
    expect(find.text('SEND'), findsOneWidget);
    expect(find.text('PLAN WALLS'), findsOneWidget);
  });

  test('one alone stays as it is; none gives nothing', () {
    const send = Text('SEND');
    const walls = Text('PLAN WALLS');
    expect(unitPanelExtras(send, null), same(send));
    expect(unitPanelExtras(null, walls), same(walls));
    expect(unitPanelExtras(null, null), isNull);
  });

  testWidgets('"Plan walls" sits on the right of the "Send to…" row, at the same height', (tester) async {
    final architect = UnitFactory.createUnit(UnitType.architect, const Position(x: 0, y: 0), ownerID: 'player');
    final state = GameState.empty().copyWith(units: [architect], currentPlayerId: 'player');
    final card = WallPlanCard(gameState: state, unit: architect, plan: null, hold: null,
        onPlan: () {}, onEdit: () {}, onPause: (_) {}, onStop: () {});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 360,
            child: unitPanelExtras(
                OutlinedButton(key: const ValueKey('send'), onPressed: () {}, child: const Text('Send to…')), card),
          ),
        ),
      ),
    ));
    expect(find.byKey(const ValueKey('unitExtrasRow')), findsOneWidget);
    final send = tester.getRect(find.byKey(const ValueKey('send')));
    final plan = tester.getRect(find.byKey(const ValueKey('planWalls')));
    expect(plan.center.dy, moreOrLessEquals(send.center.dy, epsilon: 1));
    expect(plan.right, moreOrLessEquals(360, epsilon: 1));
    expect(plan.left, greaterThan(send.right));
  });
}
