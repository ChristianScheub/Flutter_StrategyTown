import 'package:game_core/ai_support.dart';

import '../perception/ai_view.dart';
import '../session/ai_directive.dart';
import '../session/player_agent.dart';

/// One turn of a computer player with its directive, the same for every player and every directive: the orders are
/// carried out first, their units are locked in the session, and then the player plays on. So no player has to know
/// orders, and none can undo them. The reserved units are locked from the start. Without orders and reserved units it
/// only asks the player.
abstract final class DirectedTurn {
  /// [carryOut] carries the orders out; until the executor of the orders is built there is none, and that is an error.
  static void play(PlayerAgent agent, PlayerSession session, AiDirective directive,
      {void Function(PlayerSession, AiDirective) carryOut = _noExecutor}) {
    session.lock.lock(directive.reserved);
    if (directive.orders.isNotEmpty) {
      // Routes are remembered for the orders alone: a remembered route does not notice that a unit in the way has
      // fallen, and the player keeps a window of its own for what comes after.
      AiView.forgetLists();
      PathFinder.clearMemo();
      PathFinder.memoize = true;
      try {
        carryOut(session, directive);
      } finally {
        PathFinder.memoize = false;
        PathFinder.clearMemo();
      }
      session.lock.lock(directive.orders.keys);
    }
    agent.playTurn(session, directive);
  }

  static void _noExecutor(PlayerSession session, AiDirective directive) =>
      throw UnimplementedError('nothing carries out the orders of a mission yet');
}
