import 'package:flutter_city_frontend/services/autopilot/hub_provider.dart';
import 'package:flutter_city_frontend/services/autopilot/hub_settings.dart';
import 'package:flutter_city_frontend/services/autopilot/mode_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_ai/internals.dart';

/// The full mode with the real game: the computer logic plays the human's side
/// round after round, through the same controller the buttons use.
void main() {
  test('hand over, play three rounds: the side grows, digests come, take over ends it', () async {
    CentralPlayers.verbose = false;
    GameRng.seed(4);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(initGameForGuiServiceProvider).initSinglePlayerGame(), isTrue);
    final me = c.read(gameStateProvider).currentPlayerId;
    final mode = c.read(modeRunnerProvider);
    final hub = c.read(autopilotHubProvider);
    expect(hub.settings.mode, ControlMode.manual);
    final units0 = c.read(gameStateProvider).units.where((u) => u.ownerID == me).length;

    mode.handOver(const FullSettings(level: 'easy'));
    expect(hub.settings.mode, ControlMode.full);
    expect(mode.pending, isNotNull);
    expect(mode.history.length, 1);

    for (var i = 0; i < 3; i++) {
      final before = c.read(gameStateProvider);
      mode.confirm();
      for (var k = 0; k < 200 && c.read(gameStateProvider).turn == before.turn; k++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      final after = c.read(gameStateProvider);
      expect(after.turn, before.turn + 1);
      mode.observe(before, after); // what the game screen does on a change
      await Future<void>.delayed(Duration.zero);
      expect(mode.pending, isNotNull, reason: 'a digest for round ${after.turn}');
    }
    expect(mode.history.length, 4);
    final end = c.read(gameStateProvider);
    final mine = end.units.where((u) => u.ownerID == me).length + end.buildings.where((b) => b.ownerID == me).length;
    expect(mine, greaterThan(units0 + 1));

    mode.takeOver(ControlMode.manual);
    expect(hub.settings.mode, ControlMode.manual);
    expect(mode.pending, isNull);
    final turn = end.turn;
    mode.observe(end, end.copyWith(turn: turn + 1)); // by hand: nothing plays
    expect(mode.history.length, 4);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
