import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import '../tool/counter_matrix_passes.dart';
import '../tool/counter_matrix_rows.dart';
import '../tool/counter_matrix_strikes.dart';
import 'package:game_core/testing/missile_strike.dart' show at, battery, silo, unit, world;

void main() {
  test('both hunters retain at least 60 percent against missile submarines',
      () {
    final rows = {for (final row in unitRows()) row.type: row};
    final target = rows[UnitType.missileSubmarine]!;
    for (final type in [UnitType.destroyer, UnitType.nuclearSubmarine]) {
      final a = rows[type]!;
      for (final budget in [3360, defaultBudget]) {
        for (final fight in [
          engagement(a, target, budget: budget),
          for (final stride in [1, 2])
            reach(a, target, stride: stride, budget: budget),
        ]) {
          expect(fight.forceA, greaterThanOrEqualTo(forceToWin),
              reason: '$type, $budget');
          expect(fight.forceB, 0);
        }
      }
    }
  });

  test(
      'four batteries delay equal-budget stage 7 volleys by at least two rounds',
      () {
    final rounds = {
      for (final r in strikeRows(2160))
        if (r['target'] == 'cityCenter' && r['batteries'] == 4)
          r['unit']: r['rounds'] as int
    };
    for (final missile in ['v2Rocket', 'cruiseMissile', 'ballisticMissile']) {
      expect(rounds[missile]!, greaterThanOrEqualTo(rounds['cannon']! + 2));
    }
  });

  test('layered city protection applies to actual launches and stops at four',
      () {
    final city = CityCenter.create(at(7), ownerID: 'b');
    final shot = unit(UnitType.ballisticMissile, 'a', 0);
    for (final count in [4, 5]) {
      final state = world([shot],
          [silo('a', 0), city, for (var y = 1; y <= count; y++) battery(y)]);
      final hit = executeCommand(state, Attack('a', shot.id, city.position));
      expect(hit.ok, isTrue);
      expect(hit.state.getBuildingAt(city.position)!.currentHealth,
          city.currentHealth - 89);
    }
  });
}
