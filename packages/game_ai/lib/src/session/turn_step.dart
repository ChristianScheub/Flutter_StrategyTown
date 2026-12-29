import 'ai_directive.dart';
import 'ai_timing.dart';

/// What a step needs the directive of the turn to allow.
enum Needs {
  nothing,
  economy,
  expansion,
  diplomacy;

  bool metBy(AiDirective directive) => switch (this) {
        nothing => true,
        economy => directive.economy,
        expansion => directive.expansion,
        diplomacy => directive.diplomacy,
      };
}

/// One step of a turn: what runs, what it [needs] of the directive and [when] it runs otherwise (asked at the moment it
/// is the step's turn: level, plan, events).
final class Step {
  const Step(this.name, this.run, {this.needs = Needs.nothing, this.when, this.timed = true});

  /// Its name, also in [AiTiming].
  final String name;
  final void Function() run;
  final Needs needs;
  final bool Function()? when;

  /// Whether [AiTiming] counts it by itself.
  final bool timed;

  void take(AiDirective directive) {
    if (!needs.metBy(directive) || !(when?.call() ?? true)) return;
    if (timed) {
      AiTiming.timed(name, run);
    } else {
      run();
    }
  }
}
