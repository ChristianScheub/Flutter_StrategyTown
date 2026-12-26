import 'package:game_core/game_core.dart';

/// A unit of a mission that waits to be handed over, as the map and its card show it. [name] is what the mission calls
/// it, empty where it says nothing.
class WaitingUnit {
  final String trigger;
  final UnitType type;
  final Position place;
  final String? goal;
  final int? byRound;
  final String name;

  /// Which of those waiting this is: one trigger may hand over several.
  String get id => '$trigger@${place.x},${place.y}';

  const WaitingUnit({required this.trigger, required this.type, required this.place, this.goal, this.byRound, this.name = ''});

  /// Those still waiting in [state]; [nameOf] gives the name of a trigger's unit.
  static List<WaitingUnit> of(GameState state, {String Function(String mission, String trigger)? nameOf}) {
    final scenario = state.scenario;
    final progress = scenario?.objectives;
    if (progress == null || progress.verdict != null) return const [];
    final result = [
      for (final w in ObjectiveLibrary.of(scenario!.id).stillWaiting(progress))
        WaitingUnit(
            trigger: w.trigger,
            type: w.type,
            place: Position(x: w.x, y: w.y),
            goal: w.goal,
            byRound: w.byRound,
            name: nameOf?.call(scenario.id, w.trigger) ?? ''),
    ];
    return result.isEmpty ? const [] : result;
  }

  /// The player's own units the mission of [state] needs under a name (see [Objectives.named]), one for each tile, as
  /// entries of a name sign: the tag stands for the trigger. [nameOf] writes the name for [count] of them.
  static List<WaitingUnit> named(GameState state, String Function(String mission, String tag, int count) nameOf) {
    final scenario = state.scenario;
    final progress = scenario?.objectives;
    if (progress == null || progress.verdict != null) return const [];
    final mission = scenario!.id;
    final result = <WaitingUnit>[];
    final taken = <Position, int>{};
    for (final tag in ObjectiveLibrary.of(mission).named) {
      final ids = {...?progress.tags[tag]};
      for (final unit in state.units) {
        if (ids.contains(unit.id) && unit.ownerID == progress.side && !state.isEmbarked(unit.id)) {
          final there = taken[unit.position] = (taken[unit.position] ?? 0) + 1;
          if (there > 1) continue;
          result.add(WaitingUnit(trigger: tag, type: unit.type, place: unit.position, name: nameOf(mission, tag, 1)));
        }
      }
    }
    if (result.isEmpty) return const [];
    // Those under one sign are named as several.
    return [
      for (final group in groups(result))
        for (final entry in group)
          WaitingUnit(
              trigger: entry.trigger,
              type: entry.type,
              place: entry.place,
              name: nameOf(mission, entry.trigger, group.fold(0, (n, e) => n + taken[e.place]!))),
    ];
  }

  /// Those that share a name sign: of one trigger and one name, on tiles that touch. Parts that do not touch each get
  /// their own.
  static List<List<WaitingUnit>> groups(List<WaitingUnit> units) {
    bool touch(WaitingUnit a, WaitingUnit b) =>
        a.trigger == b.trigger &&
        a.name == b.name &&
        (a.place.x - b.place.x).abs() <= 1 &&
        (a.place.y - b.place.y).abs() <= 1;
    final groups = <List<WaitingUnit>>[];
    for (final unit in units) {
      final near = [for (final g in groups) if (g.any((u) => touch(u, unit))) g];
      groups.removeWhere(near.contains);
      groups.add([for (final g in near) ...g, unit]);
    }
    return groups;
  }

  @override
  bool operator ==(Object other) =>
      other is WaitingUnit && other.trigger == trigger && other.type == type && other.place == place && other.name == name;

  @override
  int get hashCode => Object.hash(trigger, type, place, name);
}
