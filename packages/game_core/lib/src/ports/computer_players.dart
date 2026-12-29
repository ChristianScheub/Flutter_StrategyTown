import '../models/ai/ai_setting.dart';
import 'missing_computer_players.dart';
import 'player_session.dart';

/// The computer players as the engine sees them: it asks for one turn of one player and knows nothing of how it is
/// thought out. Who moves when is the engine's own business (`ComputerRound`).
abstract interface class ComputerPlayers {
  /// Plays one turn in [session], with the level and style of [setting], by giving its commands there. A turn never
  /// waits: who waits for a network sends its commands from outside, as a person does. What is thrown here is caught by
  /// the engine (`ComputerRound.turn`), and what was done so far stays.
  void playTurn(PlayerSession session, AiSetting setting);

  /// The player plays this side again (autopilot "Full" switched off).
  void handBack(String playerId);

  /// Forgets everything (new game, load).
  void reset();

  static ComputerPlayers Function()? _create;

  /// Whether somebody fills the port.
  static bool get isInstalled => _create != null;

  /// Filled once at start-up, like `ObjectiveLibrary` and `Maps`. Gives back what was installed before (null: nothing),
  /// so that whoever stands in for a while can put it back.
  static ComputerPlayers Function()? install(ComputerPlayers Function()? create) {
    final before = _create;
    _create = create;
    return before;
  }

  /// Computer players with a memory of their own: one instance for each game. Without an installation a stand-in that
  /// refuses to play, since a silent one would hide a forgotten call.
  static ComputerPlayers create() => _create?.call() ?? const MissingComputerPlayers();
}
