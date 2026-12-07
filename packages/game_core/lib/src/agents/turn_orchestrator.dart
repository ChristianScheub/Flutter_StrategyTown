import '../models/game/game_state.dart';
import 'agent_session.dart';
import 'player_agent.dart';
import 'rule_based/rule_based_agent.dart';

/// Lets every AI player take its turn. All AI players act in the same round
/// with the same action points as a human; the order rotates each round so
/// nobody always moves first.
class TurnOrchestrator {
  final PlayerAgent Function(String playerId) _agentFactory;
  final Map<String, PlayerAgent> _agents = {};

  TurnOrchestrator({PlayerAgent Function(String playerId)? agentFactory})
      : _agentFactory = agentFactory ?? ((_) => RuleBasedAgent());

  /// The phase each rule-based agent chose in its latest turn (for debugging).
  Map<String, String> get phases => {
        for (final e in _agents.entries)
          if (e.value is RuleBasedAgent) e.key: (e.value as RuleBasedAgent).lastPhase.name,
      };

  /// Forgets agent memory, e.g. when a new game starts or a game is loaded.
  void reset() => _agents.clear();

  GameState runAiPlayers(GameState state) {
    final ids = state.playerManager.allPlayers
        .where((p) => p.isAI)
        .map((p) => p.id)
        .toList();
    if (ids.isEmpty) return state;
    final start = state.turn % ids.length;
    var current = state;
    for (var i = 0; i < ids.length; i++) {
      final id = ids[(start + i) % ids.length];
      final session = AgentSession(current, id);
      try {
        _agents.putIfAbsent(id, () => _agentFactory(id)).playTurn(session);
      } catch (e, st) {
        // A broken agent must never block the round for everyone else.
        print('AI player $id failed: $e\n$st');
      }
      current = session.state;
    }
    return current;
  }
}
