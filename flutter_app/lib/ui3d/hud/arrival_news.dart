import 'package:game_core/game_core.dart';

/// Whose units are on their way.
enum ArrivalKind { enemy, own, ally }

/// Units of a mission that have given notice: whose they are, in how many rounds they come and where.
class Coming {
  final String trigger;
  final ArrivalKind kind;
  final int rounds;
  final Position place;

  const Coming({required this.trigger, required this.kind, required this.rounds, required this.place});

  @override
  bool operator ==(Object other) =>
      other is Coming && other.trigger == trigger && other.kind == kind && other.rounds == rounds && other.place == place;

  @override
  int get hashCode => Object.hash(trigger, kind, rounds, place);

  /// What is on its way in [state], the soonest first; nothing for a game that is no mission.
  static List<Coming> of(GameState state) {
    final scenario = state.scenario;
    final progress = scenario?.objectives;
    if (progress == null) return const [];
    final view = ObjectiveView(state, progress, state.turn);
    final result = <Coming>[];
    for (final arrival in ObjectiveLibrary.of(scenario!.id).arrivals(progress)) {
      for (final spawn in arrival.spawns) {
        if (spawn.units.isEmpty) continue;
        final owner = playerOfSide(view, spawn.side);
        // Who is no ally is an enemy to be: war may be declared by the same trigger that brings them.
        final kind = owner == progress.side
            ? ArrivalKind.own
            : state.diplomacy.relation(progress.side, owner).status == DiplomaticStatus.alliance
                ? ArrivalKind.ally
                : ArrivalKind.enemy;
        final (_, x, y) = spawn.units.first;
        result.add(Coming(
            trigger: arrival.trigger,
            kind: kind,
            rounds: (arrival.round - state.turn).clamp(1, 99),
            place: Position(x: x, y: y)));
      }
    }
    return result.isEmpty ? const [] : result;
  }
}
