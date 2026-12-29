/// The computer players, for the app and the backend. A program registers them once at its start ([CentralAi.install]);
/// from then on the engine asks them through its port. Screens do not import this library (they ask
/// `services/computer_players.dart` of the app).
library;

export 'src/agents/ai_forecast.dart' show AiForecast;
export 'src/agents/ai_insight.dart' show AiInsight, SayOccasion;
export 'src/agents/central_ai.dart' show CentralAi;
// The event log switch of the app (`verbose`).
export 'src/agents/central_players.dart' show CentralPlayers;
export 'src/agents/combat_turn.dart' show combatAgent, playCombatTurn;
export 'src/agents/rule_based_agent.dart' show RuleBasedAgent;
export 'src/agents/settler_pilot.dart' show SettlerOutcome, SettlerPilot, SettlerReport;
export 'src/dials/ai_difficulty.dart' show AiDials, AiProfileLevel, AiSettingDials;
export 'src/dials/ai_levels.dart' show AiLevels;
export 'src/dials/ai_profile.dart' show AiProfile;
export 'src/dials/deal_policy.dart' show DealPolicy, DealWeights;
export 'src/dials/doctrine_dials.dart' show DoctrineDials;
export 'src/orders/directed_turn.dart' show DirectedTurn;
export 'src/session/ai_directive.dart' show AiDirective;
export 'src/session/combat_session.dart' show CombatSession;
export 'src/session/player_agent.dart' show PlayerAgent;
