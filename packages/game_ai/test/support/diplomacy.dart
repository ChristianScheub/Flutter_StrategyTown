// Helpers of the diplomacy tests of the computer players that more than one test file uses.
import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';
import 'package:test/test.dart';

GameState play(GameState s, AiProfile profile) {
  final session = PlayerSession(s, 'a');
  DiplomacyModule(TurnContext(session, AiMemory(), profile)).run();
  return session.state;
}

GameState step(GameState s, GameCommand c) {
  final r = executeCommand(s, c);
  expect(r.ok, isTrue, reason: '${c.type}: ${r.error}');
  return r.state;
}
