import 'package:game_core/ai_support.dart';

import '../dials/ai_profile.dart';
import '../memory/ai_memory.dart';
import '../perception/ai_view.dart';
import '../planning/ai_plan.dart';
import 'ai_directive.dart';

/// Everything one turn of one player works with. Made once per turn and handed to every module.
final class TurnContext {
  TurnContext(this.session, this.memory, this.profile, {AiPlan? plan, this.directive = AiDirective.free}) {
    if (plan != null) this.plan = plan;
    // Units a module cannot move are not planned with.
    drafted.addAll(directive.reserved);
    drafted.addAll(directive.orders.keys);
  }

  /// A turn with a plan that is made already, with the dials it was made with (for tests and tools that run one module).
  TurnContext.forPlan(PlayerSession session, AiMemory memory, AiPlan plan)
      : this(session, memory, plan.profile, plan: plan);

  final PlayerSession session;

  /// What the player knows from the turns before.
  final AiMemory memory;

  /// The dials as this turn bends them.
  final AiProfile profile;

  /// What the player is told for this turn.
  final AiDirective directive;

  /// The plan of the turn, set by the step that plans. A module that plans by it is made after that and keeps it.
  late final AiPlan plan;

  /// Soldiers a module has drafted for something of its own this turn (a transport boat, the hunt, a ruin); the army
  /// leaves them be. The units somebody else steers are among them from the start.
  final Set<String> drafted = {};

  /// Architects a module has given work this turn; the others leave them alone.
  final Set<String> homeBusy = {};

  AiView? _view;

  /// The game as the player sees it now. It is worked out from the state alone, so it is the same one until a command
  /// changes the state.
  AiView get view {
    final state = session.state;
    final kept = _view;
    if (kept != null && identical(kept.state, state)) return kept;
    return _view = AiView(state, session.playerId);
  }
}
