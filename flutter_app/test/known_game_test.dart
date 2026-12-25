import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:flutter_city_frontend/services/known_game.dart';

void main() {
  test('the followed view of the player is the one worked out anew, after every command and round', () {
    // Every followed answer is also compared inside game_core.
    PerceptionTracker.check = true;
    addTearDown(() => PerceptionTracker.check = false);
    TurnOrchestrator.verbose = false;
    GameRng.seed(5);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(initGameForGuiServiceProvider).initAITestGame(aiPlayerCount: 3, distance: StartDistance.near);
    final notifier = c.read(gameStateProvider.notifier);
    notifier.setFogOfWar(true);
    for (final id in c.read(gameStateProvider).playerManager.playerIds) {
      notifier.setAiPlayerProfile(id, AiDifficulty.medium.profile);
    }
    final known = KnownGame();
    String picture(GameState g) => [
          g.turn,
          g.currentPlayerId,
          for (final u in g.units) '${u.id} ${u.ownerID} ${u.position} ${u.currentHealth}',
          for (final b in g.buildings) '${b.id} ${b.ownerID} ${b.position} ${b.currentHealth} ${b.level}',
        ].join(';');
    void compare() {
      final state = c.read(gameStateProvider);
      expect(picture(known.of(state)), picture(Perception.of(state, state.currentPlayerId)));
    }

    var moves = 0;
    final ctl = c.read(gameControllerProvider);
    for (var round = 0; round < 30 && !c.read(gameStateProvider).isGameOver; round++) {
      compare();
      final me = c.read(gameStateProvider).currentPlayerId;
      for (final unit in c.read(gameStateProvider).units.where((u) => u.ownerID == me).take(8).toList()) {
        final at = GameState.unitById(c.read(gameStateProvider).units, unit.id)?.position;
        if (at == null) continue;
        for (final (dx, dy) in const [(1, 0), (0, 1), (-1, 0), (0, -1)]) {
          if (ctl.dispatch(MoveUnit(me, unit.id, Position(x: at.x + dx, y: at.y + dy))).ok) {
            moves++;
            compare();
            break;
          }
        }
      }
      ctl.endTurn();
    }
    expect(moves, greaterThan(20));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
