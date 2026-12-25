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
        final kind = owner == progress.side
            ? ArrivalKind.own
            : DiplomacyRules.atWar(state, progress.side, owner)
                ? ArrivalKind.enemy
                : ArrivalKind.ally;
        final (_, x, y) = spawn.units.first;
        result.add(Coming(
            trigger: arrival.trigger,
            kind: kind,
            rounds: (arrival.round - state.turn).clamp(1, 99),
            place: Position(x: x, y: y)));
      }
    }
    return result;
  }
}
