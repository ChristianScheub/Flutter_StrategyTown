// A notice is kept by the trigger's id, so an id is used once in a mission.
import 'package:game_core/game_core.dart';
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

  // In these chapters nothing appears out of nowhere: it waits on its tile from the first round, or it comes over the
  // edge of the map after two rounds of notice.
  test('what a trigger brings was waiting or is announced at the edge', () {
    for (final chapter in ['foundations', 'alexander', 'hannibal', 'caesar']) {
      for (final mission in Campaign.missions.where((m) => m.id.startsWith('${chapter}_'))) {
        final objectives = mission.objectives!;
        final rows = (mission.start as PlacedStart).rows;
        for (final trigger in objectives.allTriggers) {
          final waiting = {for (final w in objectives.waiting) if (w.trigger == trigger.id) (w.type, w.x, w.y)};
          for (final spawn in trigger.then.whereType<Spawn>()) {
            if (waiting.isNotEmpty) {
              expect({...spawn.units}, waiting, reason: '${mission.id} ${trigger.id}');
              continue;
            }
            expect(trigger.warning, 2, reason: '${mission.id} ${trigger.id}');
            for (final (_, x, y) in spawn.units) {
              final edge = x <= 2 || y <= 2 || x >= rows.first.length - 3 || y >= rows.length - 3;
              expect(edge, isTrue, reason: '${mission.id} ${trigger.id} ($x, $y)');
            }
          }
        }
      }
    }
  });
}
