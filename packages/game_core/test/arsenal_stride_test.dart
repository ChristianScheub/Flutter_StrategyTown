import 'package:game_core/game_core.dart';
import 'package:test/test.dart';

import 'ai_counter_picker_test.dart' show world, unit, me, pos;

void main() {
  for (final stride in [1, 2]) {
    test('complete Hard turn advances the assigned builder at stride $stride',
        () {
      GameRng.seed(79);
      final worker = unit(UnitType.farmer, -17, 0);
      final state =
          world(units: [worker], done: {if (stride == 2) 'exoskeletons'});
      final session = AgentSession(state, me);
      final agent = RuleBasedAgent(profile: AiDifficulty.hardRules.profile);
      agent.memory.builders.add(worker.id);
      agent.memory.buildSites[worker.id] = pos(-2, 0);
      agent.playTurn(session);
      final after = session.real.units.firstWhere((u) => u.id == worker.id);
      expect(after.position, pos(-17 + worker.actionsLeft * stride, 0));
      expect(after.actionsLeft, 0);
      expect(session.rejected.keys.where((key) => key.startsWith('moveUnit:')),
          isEmpty);
    });
  }
}
