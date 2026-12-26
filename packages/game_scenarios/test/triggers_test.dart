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
        // The card says what it is needed for, or by when it comes: with the value its trigger uses.
        expect(w.goal != null || w.byRound != null, isTrue, reason: '${mission.id} ${w.trigger}');
        if (w.byRound case final round?) {
          Iterable<int> rounds(Condition c) => switch (c) {
                RoundReached(:final round) => [round],
                AnyOf(:final of) => [for (final each in of) ...rounds(each)],
                _ => const [],
              };
          final trigger = objectives.allTriggers.singleWhere((t) => t.id == w.trigger);
          expect(rounds(trigger.when), contains(round), reason: '${mission.id} ${w.trigger}');
        }
        if (w.goal case final goal?) {
          expect([for (final s in objectives.stages) for (final g in s.goals) g.id], contains(goal), reason: mission.id);
        }
        // What waits is what its trigger brings, where it brings it.
        final brought = [
          for (final spawn in objectives.allTriggers.singleWhere((t) => t.id == w.trigger).then.whereType<Brings>())
            ...spawn.units,
        ];
        expect(brought, contains((w.type, w.x, w.y)), reason: '${mission.id} ${w.trigger}');
      }
    }
  });

  test('what comes over the sea has boats to carry it, room on the water and only what can board', () {
    for (final mission in Campaign.missions) {
      for (final trigger in mission.objectives!.allTriggers) {
        for (final landing in trigger.then.whereType<SpawnAboard>()) {
          final reason = '${mission.id} ${trigger.id}';
          final capacity = UnitSpecs.of(landing.boat).capacity;
          expect(capacity, greaterThan(0), reason: reason);
          expect(landing.places.length, greaterThanOrEqualTo(landing.boats), reason: reason);
          final rows = (mission.start as PlacedStart).rows;
          for (final (x, y) in landing.places) {
            expect(rows[y][x], '~', reason: '$reason: ($x, $y) is not water');
          }
          for (final type in landing.cargo) {
            final spec = UnitSpecs.of(type);
            expect(spec.domain == UnitDomain.land && spec.stealth == null, isTrue, reason: '$reason: ${type.name}');
          }
        }
      }
    }
  });
}
