import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/counter_picker.dart' show Trained, building, me, recording, soldiers, unit, world;
import 'package:test/test.dart';

void main() {
  for (final skill in ArsenalSkill.values) {
    for (final planes in [3, 4]) {
      for (final existing in [false, true]) {
        test('$skill with $planes aircraft, existing carrier: $existing', () {
          GameRng.seed(1);
          final state = world(
            units: [
              ...soldiers(16),
              for (var i = 0; i < planes; i++) unit(UnitType.fighter, -4, i),
              if (existing) unit(UnitType.carrier, 5, 0),
            ],
            buildings: [building(BuildingType.harbour, 0, 0)],
            done: {'naval_aviation'},
          );
          final session = recording(state, me);
          final mem = AiMemory();
          final plan = AiPlan.decide(AiView(session.state, me), mem, AiDifficulty.hard.profile.copyWith(arsenal: skill));
          FleetModule(TurnContext.forPlan(session, mem, plan)).run();
          final carriers = session.trained.where((s) => s == 'carrier@harbour');
          expect(carriers.length, skill == ArsenalSkill.advanced && planes >= 4 && !existing ? 1 : 0);
        });
      }
    }
  }
}
