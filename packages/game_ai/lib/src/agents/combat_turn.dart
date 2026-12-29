import 'package:game_core/ai_support.dart';

import '../dials/ai_difficulty.dart';
import '../orders/directed_turn.dart';
import '../session/ai_directive.dart';
import '../session/combat_session.dart';
import 'rule_based_agent.dart';

/// The computer logic that gives the combat autopilot's orders. It keeps a tactical memory: one for each game and player.
RuleBasedAgent combatAgent() => RuleBasedAgent(profile: AiDifficulty.hardRules.profile);

/// One turn of the combat autopilot: [agent] gives the troops of [playerId] their orders, each sent through [dispatch].
///
/// Left alone are the units in [held], those [hasOrder] names and those that have already acted in this turn. With
/// [defendOnly] nothing is started away from home (see [CombatSession]). The session tells what went through.
CombatSession playCombatTurn(
  GameState state,
  String playerId, {
  required RuleBasedAgent agent,
  required ActionResult Function(GameCommand) dispatch,
  Set<String> held = const {},
  bool Function(String unitId)? hasOrder,
  bool defendOnly = false,
}) {
  final reserved = {...held};
  for (final u in state.units) {
    if (u.ownerID == playerId && ((hasOrder?.call(u.id) ?? false) || u.actionsLeft < u.maxActions)) {
      reserved.add(u.id);
    }
  }
  final session = CombatSession(state, playerId, dispatch, reserved, defendOnly: defendOnly);
  DirectedTurn.play(agent, session.session, AiDirective.combat(reserved: session.reserved, defendOnly: session.defendOnly),
      dials: agent.profile);
  return session;
}
