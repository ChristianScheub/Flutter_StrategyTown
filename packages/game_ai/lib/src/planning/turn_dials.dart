import 'package:game_core/ai_support.dart';

import '../dials/ai_profile.dart';
import '../dials/doctrine_dials.dart';
import '../dials/strategy_knobs.dart';
import '../memory/ai_memory.dart';
import '../perception/ai_view.dart';
import 'doctrine_chooser.dart';

/// A fixed style keeps the doctrine it chose by this round (the start rule of [DoctrineChooser] picks by the
/// surroundings until then).
const fixedStyleFrom = 30;

/// The style and the dials of [me] for this turn, and [profile] as they bend it. A level without doctrines keeps the
/// [current] dials; [offset] is added to the doctrine's (a neural network), [eventBoost] to the aggressiveness. What is
/// chosen is remembered in [memory].
({StrategyKnobs knobs, AiProfile effective}) chooseDials(GameState state, String me, AiProfile profile, AiMemory memory,
    {required StrategyKnobs current, StrategyKnobs? offset, required double eventBoost}) {
  var knobs = current;
  if (profile.doctrines) {
    // A doctrine: the one picked for this player, or one for the situation,
    // looked at again every few rounds. A fixed style keeps the one it has
    // once the start is over; an adaptive one changes it when the game turns.
    final picked = profile.fixedDoctrine;
    final turn = state.turn;
    final settled = profile.style == StyleMode.fixed && memory.doctrine != null && turn >= fixedStyleFrom;
    if (picked != null) {
      memory.doctrine = Doctrine.values.firstWhere((d) => d.name == picked, orElse: () => Doctrine.balanced);
    } else if (!settled && turn - memory.doctrineTurn >= DoctrineChooser.every) {
      memory.doctrineTurn = turn;
      memory.doctrine = DoctrineChooser.choose(AiView(state, me), memory, memory.doctrine, improved: true);
    }
    final base = (memory.doctrine ?? Doctrine.balanced).knobs;
    if (offset == null) {
      knobs = base;
    } else {
      final a = base.toList(), b = offset.toList();
      knobs = StrategyKnobs.fromList([for (var i = 0; i < a.length; i++) a[i] + b[i]]);
    }
  }
  memory.knobs = knobs;
  final effective = profile.copyWith(
    aggressiveness: (profile.aggressiveness + 0.4 * knobs.aggression + eventBoost).clamp(0.05, 1.0),
    caution: (profile.caution + 0.4 * knobs.caution).clamp(0.05, 1.0),
  );
  return (knobs: knobs, effective: effective);
}
