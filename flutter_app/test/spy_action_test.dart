// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/spy_action.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  testWidgets('a player can inspect and cancel a theft without spending the spy', (tester) async {
    GameRng.seed(1);
    const at = Position(x: 3, y: 0);
    final spy = UnitFactory.createUnit(UnitType.spy, at, ownerID: 'player');
    final state = GameState.empty().copyWith(
      buildings: [
        Building.create(BuildingType.cityCenter, const Position(x: 0, y: 0), ownerID: 'ai_player'),
        Building.create(BuildingType.library, const Position(x: 20, y: 0), ownerID: 'player'),
      ],
      research: {'ai_player': PlayerResearch(completed: {'tools'})},
      units: [spy],
    );
    await tester.pumpWidget(ProviderScope(child: MaterialApp(home: Scaffold(body: SpyAction(state: state, spy: spy)))));
    await tester.tap(find.textContaining('city detection 2'));
    await tester.pumpAndSettle();
    expect(EspionageRules.problem(state, spy.ownerID, 'ai_player', 'tools'), isNull);
    await tester.tap(find.byType(ListTile));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.textContaining('spy will be used up'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('city detection 2'), findsOneWidget);
  });
}
