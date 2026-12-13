import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_provider.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/widgets/travel_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

void main() {
  testWidgets('a waiting trip names the enemy and can be sent on anyway', (tester) async {
    var state = world(testMap(), [
      unitAt(UnitType.settler, 0, 10, id: 's'),
      unitAt(UnitType.knight, 3, 10, owner: 'ai_player', id: 'e'),
    ], war: true);
    final runner = AutoHarvestRunner(
        read: () => state,
        dispatch: (c) {
          final r = executeCommand(state, c);
          if (r.ok) state = r.state;
          return r;
        },
        schedule: (f) => f());
    runner.setTravel('s', const Position(x: 14, y: 10));

    await tester.pumpWidget(ProviderScope(
      overrides: [autoHarvestProvider.overrideWith((ref) => runner)],
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(builder: (context, ref, _) {
            ref.watch(autoHarvestProvider);
            return TravelButton(gameState: state, unit: GameState.unitById(state.units, 's')!);
          }),
        ),
      ),
    ));
    final knight = UnitSpecs.of(UnitType.knight).name;
    expect(find.text('Waits: enemy $knight in reach'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('travel-anyway')));
    await tester.pump();
    expect(find.byKey(const ValueKey('travel-waits')), findsNothing);
    expect(GameState.unitById(state.units, 's')!.position, isNot(const Position(x: 0, y: 10)));
  });
}
