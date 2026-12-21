import 'package:game_core/game_core.dart';
import 'package:game_core/src/agents/rule_based/ai_plan.dart';
import 'package:game_core/src/agents/rule_based/ai_view.dart';
import 'package:game_core/src/agents/rule_based/military_module.dart';
import 'package:game_core/src/agents/rule_based/training_module.dart';
import 'package:test/test.dart';

import 'ai_counter_picker_test.dart' show Recording, world, unit, me, building;

void main() {
  for (final skill in ArsenalSkill.values) {
    for (final war in [false, true]) {
      test('chemical training and use for $skill, war=$war', () {
        GameRng.seed(1);
        final gun = unit(UnitType.gasArtillery, -5, 0);
        final enemy = unit(UnitType.soldierTroop, -3, 0, 'player');
        final state = world(
          units: [gun, enemy],
          buildings: [building(BuildingType.barracks, -8, 3)],
          done: {'chemical_weapons'},
        );
        final session = Recording(war ? state : state.copyWith(diplomacy: Diplomacy().copyWith(defaultStatus: DiplomaticStatus.peace)), me);
        final mem = AiMemory();
        final plan = AiPlan.decide(AiView(session.state, me), mem, AiDifficulty.hard.profile.copyWith(arsenal: skill));
        final allowed = war && skill == ArsenalSkill.advanced;
        MilitaryModule(session, mem, plan).strike(gun.id, enemy.position);
        expect(session.state.units.firstWhere((u) => u.id == enemy.id).currentHealth < enemy.currentHealth, allowed);
        TrainingModule(session, plan, mem).run();
        if (!allowed) expect(session.trained, isNot(contains('gasArtillery@barracks')));
      });
    }
  }
}
