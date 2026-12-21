// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/troop_panel_3d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  testWidgets('a move preview names the aircraft that would lose its seat', (tester) async {
    final fighter = UnitFactory.createUnit(UnitType.fighter, const Position(x: 3, y: 4), ownerID: 'player');
    Future<void> preview(List<Unit> displaced) => tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: TroopMoveCard(
              type: UnitType.fighter,
              movers: 1,
              chosen: 1,
              there: const [],
              displaced: displaced,
              onMove: () {},
              onSelectThere: null,
              onCancel: () {},
            ),
          ),
        ));
    await preview([fighter]);
    expect(find.textContaining('takes the seat of ${fighter.spec.name} at (3, 4)'), findsOneWidget);
    await preview([]);
    expect(find.textContaining('takes the seat'), findsNothing);
  });
}
