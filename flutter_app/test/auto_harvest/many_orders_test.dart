import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_runner.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_harvest_service.dart';
import 'package:flutter_city_frontend/services/auto_harvest/auto_order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';

import 'test_world.dart';

void main() {
  test('a turn has room for many more units than before', () {
    expect(AutoHarvestService.maxUnitsPerTurn, greaterThanOrEqualTo(1000));
  });

  test('more orders than one turn plans for: the next round goes on with the others', () {
    const cap = 64, n = cap + 10;
    final units = [
      for (var i = 0; i < n; i++) unitAt(UnitType.knight, i % 24, 1 + i ~/ 24, id: 'k${i.toString().padLeft(3, '0')}'),
    ];
    var s = world(testMap(), units);
    final runner = AutoHarvestRunner(
        read: () => s,
        dispatch: (c) {
          final r = executeCommand(s, c);
          if (r.ok) s = r.state;
          return r;
        },
        schedule: (f) => f(),
        maxUnitsPerTurn: cap);
    runner.restore({for (final u in units) u.id: AutoOrder.travel(Position(x: u.position.x, y: 20))}, s);
    Set<String> moved() => {
          for (final u in units)
            if (GameState.unitById(s.units, u.id)!.position != u.position) u.id
        };

    runner.runTurn();
    expect(moved(), hasLength(cap));

    // The next turn (actions back): the ten left out come first.
    s = s.copyWith(units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
    final before = moved();
    runner.runTurn();
    final now = moved();
    expect(now, hasLength(n), reason: 'every unit has moved by now');
    expect(now.difference(before), hasLength(10));
  });
}
