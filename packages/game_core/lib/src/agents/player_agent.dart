import 'agent_session.dart';

/// Decides what one player does in its turn. The rule-based AI is one
/// implementation; a learned model behind the REST API can be another.
abstract class PlayerAgent {
  void playTurn(AgentSession session);
}
