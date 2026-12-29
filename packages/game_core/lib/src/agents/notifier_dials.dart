import 'package:game_core/ai_support.dart';

import '../services/game/game_state_notifier.dart';
import 'rule_based/ai_difficulty.dart';
import 'rule_based/ai_profile.dart';
import 'turn_orchestrator.dart';

/// For tools and tests, which reach the computer players of the running game through the notifier: what they think and
/// which hand-made dials they play with. The app names a level ([GameStateNotifier.setAiSetting]).
extension CentralPlayersOfGame on GameStateNotifier {
  /// Fails when somebody else fills the port.
  TurnOrchestrator get centralPlayers => computerPlayers as TurnOrchestrator;

  /// Gives every computer player hand-made dials.
  void setAiProfile(AiProfile profile) {
    // The state names the level and play style behind the dials, as for any choice of a level.
    setAiSetting(AiSetting(profile.level, style: profile.fixedDoctrine));
    final central = _centralFor(profile);
    if (central == null) return;
    central.setProfile(profile);
    // Hand-made dials are no level: the state cannot name them, so each player keeps them as its own.
    if (!identical(profile, profile.level.profile)) {
      for (final id in aiPlayerIds) {
        central.setPlayerProfile(id, profile);
      }
    }
  }

  /// [playerId] plays what the state records for it again, whatever dials it had been given.
  void forgetDials(String playerId) => _centralOrNull?.forgetDials(playerId);

  TurnOrchestrator? get _centralOrNull {
    final players = computerPlayers;
    return players is TurnOrchestrator ? players : null;
  }

  /// Gives [playerId] hand-made dials.
  void setAiPlayerProfile(String playerId, AiProfile profile) {
    setAiPlayerSetting(playerId, AiSetting(profile.level, style: profile.fixedDoctrine));
    _centralFor(profile)?.setPlayerProfile(playerId, profile);
  }

  /// The central computer players, or null when somebody else fills the port and [profile] is just a level to it.
  TurnOrchestrator? _centralFor(AiProfile profile) {
    final players = computerPlayers;
    if (players is TurnOrchestrator) return players;
    if (identical(profile, profile.level.profile)) return null;
    throw StateError('Hand-made dials need the central computer players: call CentralAi.install at start-up.');
  }
}
