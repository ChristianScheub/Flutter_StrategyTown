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
