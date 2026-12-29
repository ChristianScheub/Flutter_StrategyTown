import 'package:game_core/ai_support.dart';

import '../memory/ai_memory.dart';
import '../session/turn_context.dart';

/// Something that acts in one field in the turn of a player. It is made anew for each turn and keeps nothing beyond it.
abstract base class AiModule {
  AiModule(this.t)
      : s = t.session,
        mem = t.memory;

  /// The turn it works in.
  final TurnContext t;

  /// The session and the memory of [t] once more: a hot loop reads a field of its own object.
  final PlayerSession s;
  final AiMemory mem;
}
