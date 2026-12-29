// Helpers of the tests (`ai_cyber_module_test.dart`) that use the computer players, for tests of more than one package.
import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';
import 'package:game_core/testing/cyber.dart' show me;

AiPlan planOf(GameState s, AiDifficulty level, [AiMemory? mem]) => AiPlan.decide(AiView(s, me), mem ?? AiMemory(), level.profile);

/// The module of [level] for one turn on [s]; returns the session (its state is the result).
PlayerSession turn(GameState s, AiDifficulty level, {AiMemory? mem}) {
  final session = PlayerSession(s, me);
  final memory = mem ?? AiMemory();
  CyberModule(TurnContext.forPlan(session, memory, planOf(s, level, memory))).run();
  return session;
}
