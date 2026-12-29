import 'package:game_core/game_core.dart';
import 'package:riverpod/riverpod.dart';
import 'package:test/test.dart';

/// The port before anybody has filled it. A test file runs in an isolate of its own, so nothing is installed here
/// until this file does it: keep every test of the port in this state in this file.
final class _Recorder implements ComputerPlayers {
  final List<String> ids = [];
  final List<GameState> received = [];

  @override
  GameState playTurn(GameState state, String playerId, AiSetting setting) {
    ids.add(playerId);
    received.add(state);
    return state;
  }

  @override
  void handBack(String playerId) {}

  @override
  void reset() {}
}

void main() {
  test('without an installation the port refuses to play instead of doing nothing', () {
    expect(ComputerPlayers.isInstalled, isFalse);
    expect(() => ComputerPlayers.create().playTurn(GameState.empty(), 'a', const AiSetting(AiDifficulty.easy)),
        throwsStateError);
  });

  test('an installation after the start of a game still counts, and a person gets no BeginTurn', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    // Starting a game resets, and the screens ask for the level: neither makes the computer players.
    expect(c.read(initGameForGuiServiceProvider).initSinglePlayerGame(), isTrue);
    final notifier = c.read(gameStateProvider.notifier);
    final me = c.read(gameStateProvider).currentPlayerId;
    notifier.aiProfileOf(me);
    final players = _Recorder();
    ComputerPlayers.install(() => players);

    const centre = Position(x: 0, y: 0);
    notifier.updateState(
        c.read(gameStateProvider).copyWith(reveals: [Reveal(playerId: me, centre: centre, radius: 2)]));
    notifier.playSide(me, const AiSetting(AiDifficulty.hardRules));
    expect(players.ids, [me]);
    expect(players.received.single.reveals.single.playerId, me);
    c.read(gameControllerProvider).endTurn();
    expect(players.ids.length, greaterThan(1));

    // Somebody else fills the port: the level is still the one the state records.
    final ai = c.read(gameStateProvider).playerManager.allPlayers.firstWhere((p) => p.isAI).id;
    notifier.setAiPlayerSetting(ai, const AiSetting(AiDifficulty.hardRules));
    expect(notifier.aiProfileOf(ai).sameDials(AiDifficulty.hardRules.profile), isTrue);
  });
}
