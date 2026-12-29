import 'package:game_core/ai_support.dart';

import '../dials/ai_profile.dart';
import '../perception/ai_view.dart';
import '../session/ai_directive.dart';
import '../session/player_agent.dart';
import 'order_executor.dart';

/// One turn of a computer player with its directive, the same for every player and every directive: the orders are
/// carried out first, their units are locked in the session, and then the player plays on. So no player has to know
/// orders, and none can undo them. The reserved units are locked from the start. Without orders and reserved units it
/// only asks the player.
abstract final class DirectedTurn {
  /// [dials] are those of the level the player plays on: they say how well an ordered unit chooses its target.
  static void play(PlayerAgent agent, PlayerSession session, AiDirective directive, {required AiProfile dials}) {
    session.lock.lock(directive.reserved);
    // A side that is not free otherwise holds back what it trains now: it gets its orders from the next turn on.
    if (directive.otherwise is! Free) session.lock.holdNewcomers(session.real);
    // Asked before the orders are carried out, which may cost the side a unit.
    final busy = _allBusy(session, directive);
    if (directive.orders.isNotEmpty) {
      // Routes are remembered for the orders alone: a remembered route does not notice that a unit in the way has
      // fallen, and the player keeps a window of its own for what comes after.
      AiView.forgetLists();
      PathFinder.clearMemo();
      PathFinder.memoize = true;
      try {
        OrderExecutor(session, dials).run(directive);
      } finally {
        PathFinder.memoize = false;
        PathFinder.clearMemo();
      }
      // Who is aboard waits for the boat to land it, which therefore stays free: its order applies from then on.
      session.lock.lock(directive.orders.keys.where((id) => !session.real.isEmbarked(id)));
    }
    if (!busy) agent.playTurn(session, directive);
  }

  /// Whether the player has nothing left to decide: every unit of the side is under an order (of the mission, or by an
  /// `otherwise` that is not free), and it neither builds nor negotiates. Never so for a side without orders that is
  /// free otherwise, whatever is reserved: there the player's memory of the game must go on as always.
  static bool _allBusy(PlayerSession session, AiDirective directive) =>
      !directive.economy &&
      !directive.diplomacy &&
      (directive.orders.isNotEmpty || directive.otherwise is! Free) &&
      session.state.units.every((u) => u.ownerID != session.playerId || directive.orders.containsKey(u.id));
}
