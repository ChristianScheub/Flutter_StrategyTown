// The computer player at a side that its mission directs.
import 'package:game_ai/internals.dart';
import 'package:game_core/game_core.dart';
import 'package:game_core/src/ports/computer_round.dart';
import 'package:game_core/testing/directed_side.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(() {
    registerDirectedSketch();
    CentralPlayers.verbose = false;
  });
  setUp(() => GameRng.seed(3));

  test('the computer player plays it: in the quiet start it stands and holds its fire', () {
    final state = directedSide(SeatRole.directed);
    final errors = ComputerRound.agentErrors;
    final after = CentralPlayers().runAiPlayers(state);
    expect(ComputerRound.agentErrors, errors);
    expect(after.units.map((u) => (u.position, u.currentHealth)), state.units.map((u) => (u.position, u.currentHealth)));
  });
}
