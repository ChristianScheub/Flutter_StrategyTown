// Helpers of the tests (`fortify_test.dart`) that use the computer players, for tests of more than one package.
import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/testing/fortify.dart' show me;

GameState round(GameState s, AiMemory mem) {
  s = s.copyWith(turn: s.turn + 1, units: [for (final u in s.units) u.copyWith(actionsLeft: u.maxActions)]);
  final session = PlayerSession(s, me);
  final plan = AiPlan.decide(AiView(s, me), AiMemory(), AiDifficulty.mediumEnhanced.profile);
  FortifyModule(TurnContext.forPlan(session, mem, plan)).run();
  return session.state;
}
