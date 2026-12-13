import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

void main() {

  test('ending a round in steps gives the same game as ending it at once', () async {
    final results = <int>[];
    for (final async in [false, true]) {
      GameRng.seed(5);
      TurnOrchestrator.verbose = false;
      TurnService.breath = Duration.zero;
      final c = ProviderContainer();
      c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3, distance: StartDistance.near);
      final ctl = c.read(gameControllerProvider);
      for (var i = 0; i < 6; i++) {
        if (async) {
          final f = ctl.endTurnAsync();
          expect(c.read(turnRunningProvider), isTrue);
          // A command while the round runs is refused.
          final s = c.read(gameStateProvider);
          final r = c.read(gameStateProvider.notifier).dispatch(Harvest(s.currentPlayerId, 'none'));
          expect(r.ok, isFalse);
          await f;
          expect(c.read(turnRunningProvider), isFalse);
        } else {
          ctl.endTurn();
        }
      }
      results.add(GameRecorder.checksum(c.read(gameStateProvider)));
      c.dispose();
    }
    expect(results[1], results[0]);
  });
}
