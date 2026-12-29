import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/covert.dart' show Recording, me, other, pos, unit, world;
import 'package:test/test.dart';

import '../support/covert.dart' show planOf;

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
    TrainingModule(TurnContext.forPlan(session, AiMemory(), planOf(session, ArsenalSkill.basic)))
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
      AirModule(TurnContext.forPlan(session, AiMemory(), planOf(session, skill))).train();
      expect(
          session.real.units
              .where((u) => u.ownerID == me && u.type == UnitType.fighter),
          hasLength(skill == ArsenalSkill.none ? 0 : 1));
    }
  });
}
