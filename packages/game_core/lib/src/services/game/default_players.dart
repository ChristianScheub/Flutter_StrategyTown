/// The one file of the engine that knows the computer players: it fills the port [ComputerPlayers] until they are a
/// package of their own, and hands on the few of their names the services still need. It goes when they move.
library;

import '../../agents/turn_orchestrator.dart';
import '../../ports/computer_players.dart';

export '../../agents/rule_based/ai_difficulty.dart' show AiDials, AiProfileLevel, AiSettingDials;
export '../../agents/rule_based/ai_profile.dart' show AiProfile;
export '../../agents/rule_based/rule_based_agent.dart' show RuleBasedAgent;
export '../../agents/turn_orchestrator.dart' show TurnOrchestrator;

/// The computer players of one game.
ComputerPlayers createComputerPlayers() {
  if (!ComputerPlayers.isInstalled) ComputerPlayers.install(TurnOrchestrator.new);
  return ComputerPlayers.create();
}
