import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/air_module.dart';
import 'package:game_core/src/agents/rule_based/training_module.dart';
import 'package:test/test.dart';

import 'ai_covert_module_test.dart'
    show Recording, planOf, world, unit, pos, me, other;

void main() {
  test('basic AI trains mobile flak when it sees a drone swarm', () {
    final s = world(
      units: [unit(UnitType.droneSwarm, -7, 8, other)],
      mine: [
        Building.create(BuildingType.cityCenter, pos(-8, 8), ownerID: me),
        Building.create(BuildingType.barracks, pos(-6, 8), ownerID: me),
      ],
      done: {'anti_air'},
      war: true,
    );
    final session = Recording(s, me);
    TrainingModule(session, planOf(session, ArsenalSkill.basic), AiMemory())
        .run();
    expect(
        session.real.units
            .where((u) => u.ownerID == me && u.type == UnitType.mobileFlak),
        hasLength(1));
  });

  test('basic AI can add a fighter when its air roster is already full', () {
    final s = world(
      units: [
        unit(UnitType.droneSwarm, -7, 8, other),
        for (var i = 0; i < 12; i++) unit(UnitType.bomber, -9, 5 + i, me),
      ],
      mine: [
        Building.create(BuildingType.cityCenter, pos(-8, 8), ownerID: me),
        Building.create(BuildingType.airfield, pos(-6, 8), ownerID: me),
      ],
      done: {'flight', 'fighters'},
      war: true,
    );
    for (final skill in ArsenalSkill.values) {
      final session = Recording(s, me);
      AirModule(session, planOf(session, skill), AiMemory()).train();
      expect(
          session.real.units
              .where((u) => u.ownerID == me && u.type == UnitType.fighter),
          hasLength(skill == ArsenalSkill.none ? 0 : 1));
    }
  });
}
