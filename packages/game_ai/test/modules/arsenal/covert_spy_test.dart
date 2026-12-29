// The computer player with a spy.
import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/covert.dart' show recording;
import 'package:game_core/testing/covert_crossing.dart' show me, pos;
import 'package:game_core/testing/espionage.dart' show setupSpy;
import 'package:test/test.dart';

import '../../support/covert.dart' show planOf;

void main() {
  setUp(() => GameRng.seed(1));

  test('only advanced spies move and steal with a remaining action', () {
    final spy = UnitFactory.createUnit(UnitType.spy, pos(-5, 0), ownerID: me);
    for (final skill in ArsenalSkill.values) {
      final session = recording(setupSpy(spy), me);
      CovertModule(TurnContext.forPlan(session, AiMemory(), planOf(session, skill))).run();
      expect(session.real.researchOf(me).completed.contains('tools'), skill == ArsenalSkill.advanced);
    }
  });
}
