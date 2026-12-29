import 'package:game_core/ai_support.dart';

import 'ai_directive.dart';

/// Decides what one player does in its turn. The rule-based AI is one
/// implementation; a learned model behind the REST API can be another.
abstract class PlayerAgent {
  /// Plays the turn of the player of [session] as [directive] says. Orders are not its business: `DirectedTurn` has
  /// them carried out before.
  void playTurn(PlayerSession session, AiDirective directive);
}
