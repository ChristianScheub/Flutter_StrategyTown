import '../models/ai/ai_setting.dart';
import '../models/game/game_state.dart';

/// The computer players as the engine sees them: it asks for one turn of one player and knows nothing of how it is
/// thought out. Who moves when is the engine's own business (`ComputerRound`).
abstract interface class ComputerPlayers {
  /// Plays one turn of [playerId] with the level and style of [setting] and returns the state after it. An error of the
  /// agent never leaves it: what it has done so far stays. Only a missing installation throws.
  GameState playTurn(GameState state, String playerId, AiSetting setting);

  /// The player plays this side again (autopilot "Full" switched off).
  void handBack(String playerId);

  /// Forgets everything (new game, load).
  void reset();

  static ComputerPlayers Function()? _create;

  /// Whether somebody fills the port.
  static bool get isInstalled => _create != null;

  /// Filled once at start-up, like `ObjectiveLibrary` and `Maps`.
  static void install(ComputerPlayers Function() create) => _create = create;

  /// Computer players with a memory of their own: one instance for each game. Without an installation a stand-in that
  /// refuses to play, since a silent one would hide a forgotten call.
  static ComputerPlayers create() => _create?.call() ?? const _Missing();
}

final class _Missing implements ComputerPlayers {
  const _Missing();

  @override
  GameState playTurn(GameState state, String playerId, AiSetting setting) =>
      throw StateError('No computer players installed: call ComputerPlayers.install at start-up.');

  @override
  void handBack(String playerId) {}

  @override
  void reset() {}
}
