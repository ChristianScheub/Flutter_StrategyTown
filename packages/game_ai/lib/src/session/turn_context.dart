import 'package:game_core/ai_support.dart';

import '../dials/ai_profile.dart';
import '../memory/ai_memory.dart';
import '../planning/ai_plan.dart';

/// Everything one turn of one player works with. Made once per turn and handed to every module.
final class TurnContext {
  TurnContext(this.session, this.memory, this.profile, {this.plan});

  /// A turn with a plan that is made already, with the dials it was made with (for tests and tools that run one module).
  TurnContext.forPlan(PlayerSession session, AiMemory memory, AiPlan plan)
      : this(session, memory, plan.profile, plan: plan);

  final PlayerSession session;

  /// What the player knows from the turns before.
  final AiMemory memory;

  /// The dials as this turn bends them.
  final AiProfile profile;

  /// The plan of the turn: null until the step that plans has run. A module that plans by it is made after that.
  AiPlan? plan;
}
