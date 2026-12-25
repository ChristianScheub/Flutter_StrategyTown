// A notice is kept by the trigger's id, so an id is used once in a mission.
import 'package:game_scenarios/game_scenarios.dart';
import 'package:test/test.dart';

void main() {
  test('trigger ids are unique in every mission, and what waits names one of them', () {
    for (final mission in Campaign.missions) {
      final objectives = mission.objectives!;
      final ids = [for (final t in objectives.allTriggers) t.id];
      expect(ids.toSet(), hasLength(ids.length), reason: '${mission.id}: $ids');
      for (final w in objectives.waiting) {
        expect(ids, contains(w.trigger), reason: mission.id);
      }
    }
  });
}
