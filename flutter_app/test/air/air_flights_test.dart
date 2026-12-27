import 'package:flutter/material.dart';
import 'package:flutter_city_frontend/ui3d/hud/air_flights_overlay.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

void main() {
  test('new flights are those not flown before; two alike are two', () {
    const flight = AirFlightRecord(
        round: 1,
        owner: 'player',
        order: AirOrder.attack,
        unitType: UnitType.fighter,
        count: 1,
        from: Position(x: 0, y: 0),
        to: Position(x: 5, y: 0));
    expect(AirFlightsOverlay.since([flight], [flight, flight], 1), [flight]);
    expect(AirFlightsOverlay.since([flight], [flight], 1), isEmpty);
    // (told differently now than then, but flown rounds ago: not new)
    expect(AirFlightsOverlay.since(const [], [flight], 2), isEmpty);
  });

  testWidgets('a flight ends by itself in under a second and a half, or at once by a tap', (tester) async {
    var done = 0;
    const flight = AirFlightRecord(
        round: 1,
        owner: 'player',
        order: AirOrder.attack,
        unitType: UnitType.fighter,
        count: 1,
        from: Position(x: 0, y: 0),
        to: Position(x: 5, y: 0));
    Widget overlay(Key key) => MaterialApp(
        home: AirFlightsOverlay(
            key: key,
            flights: [flight],
            me: 'player',
            pointOf: (p) => Offset(100 + p.x * 20, 200),
            onDone: () => done++));

    await tester.pumpWidget(overlay(const ValueKey(1)));
    await tester.pump(const Duration(milliseconds: 700));
    expect(done, 0);
    await tester.pumpAndSettle();
    expect(done, 1);
    expect(AirFlightsOverlay.duration, lessThanOrEqualTo(const Duration(milliseconds: 1500)));

    await tester.pumpWidget(overlay(const ValueKey(2)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const ValueKey('airFlights')));
    expect(done, 2);
    await tester.pumpWidget(const SizedBox());
  });
}
