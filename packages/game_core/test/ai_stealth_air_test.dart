import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/air_module.dart';
import 'package:game_core/src/agents/rule_based/covert_module.dart';
import 'package:game_core/src/agents/rule_based/training_module.dart';
import 'package:test/test.dart';

import 'ai_covert_module_test.dart' show Recording, planOf, world, unit, pos, me, other;

void main() {
  setUp(() => GameRng.seed(1));
  test('a recent sighting prompts both unarmed detectors from basic', () {
    final s = world(mine: [
      Building.create(BuildingType.cityCenter, pos(-8, 8), ownerID: me),
      Building.create(BuildingType.airfield, pos(-7, 8), ownerID: me),
      Building.create(BuildingType.barracks, pos(-6, 8), ownerID: me),
    ], done: {'flight', 'radar', 'aesa_radar'});
    for (final skill in ArsenalSkill.values) {
      final session = Recording(s, me);
      final mem = AiMemory()..stealthSeen = s.turn;
      final plan = planOf(session, skill);
      AirModule(session, plan, mem).train();
      TrainingModule(session, plan, mem).run();
      for (final t in [UnitType.awacs, UnitType.mobileRadar]) {
        expect(session.real.units.where((u) => u.type == t).length, skill.wantsDetectors ? 1 : 0, reason: '$skill $t');
      }
      for (final id in ['radar', 'aesa_radar', 'sonar_networks', 'counter_intelligence']) {
        expect(CovertModule.researchWish(skill, true, id), skill.wantsDetectors ? CovertModule.wishSighted : CovertModule.wishNone);
      }
    }
  });

  test('only advanced sabotages an adjacent hostile data centre, only in wartime', () {
    final squad = unit(UnitType.specialForces, -1, 0, me);
    final target = Building.create(BuildingType.dataCentre, pos(0, 1), ownerID: other);
    for (final war in [false, true]) {
      final s = world(units: [squad.copyWith(position: pos(-1, 1))], mine: [target], war: war);
      for (final skill in ArsenalSkill.values) {
        final session = Recording(s, me);
        CovertModule(session, planOf(session, skill), AiMemory()).run();
        final hp = session.real.buildings.where((b) => b.id == target.id).firstOrNull?.currentHealth ?? 0;
        expect(hp < target.currentHealth, war && skill == ArsenalSkill.advanced, reason: '$skill war=$war');
      }
    }
  });
}
