import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/counter_picker.dart' show Trained, building, me, recording, unit, world;
import 'package:test/test.dart';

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
        final session = recording(war ? state : state.copyWith(diplomacy: Diplomacy().copyWith(defaultStatus: DiplomaticStatus.peace)), me);
        final mem = AiMemory();
        final plan = AiPlan.decide(AiView(session.state, me), mem, AiDifficulty.hard.profile.copyWith(arsenal: skill));
        final allowed = war && skill == ArsenalSkill.advanced;
        final engagement = Engagement(session, plan.profile, mayBreak: (_) => false);
        landedStrike(engagement, gun.id, enemy.position, view: () => AiView(session.state, me));
        expect(session.state.units.firstWhere((u) => u.id == enemy.id).currentHealth < enemy.currentHealth, allowed);
        TrainingModule(TurnContext.forPlan(session, mem, plan)).run();
        if (!allowed) expect(session.trained, isNot(contains('gasArtillery@barracks')));
      });
    }
  }
}
