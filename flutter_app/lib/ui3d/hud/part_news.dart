import 'package:game_core/game_core.dart';

/// A mission that is no great battle has moved on to its next part: what was done, what is to do now, and whether
/// enemies have come with it. Read from the state before and after; nothing is changed.
class PartNews {
  final String mission;
  final int done, total;

  /// The ids of the goals finished and of the goals of the part that began.
  final List<String> finished, goals;
  final bool newEnemies;

  /// Where "Show on map" goes: the place of a new goal, else a new enemy (null: nowhere to show).
  final Position? place;

  const PartNews(
      {required this.mission,
      required this.done,
      required this.total,
      required this.finished,
      required this.goals,
      required this.newEnemies,
      this.place});

  /// This news with that of [earlier], which was not shown yet: the parts done in both.
  PartNews after(PartNews earlier) => PartNews(
      mission: mission,
      done: done,
      total: total,
      finished: [...earlier.finished, ...finished],
      goals: goals,
      newEnemies: newEnemies || earlier.newEnemies,
      place: place);

  /// The news of the step from [previous] to [next], null when no part began. [known] is [next] as the player knows it.
  static PartNews? between(GameState? previous, GameState next, {required GameState known}) {
    final scenario = next.scenario;
    final progress = scenario?.objectives;
    final before = previous?.scenario?.id == scenario?.id ? previous?.scenario?.objectives : null;
    if (previous == null || progress == null || before == null || progress.verdict != null) return null;
    final mission = ObjectiveLibrary.of(scenario!.id);
    // A great battle shows its acts.
    if (mission.battle != null) return null;
    final from = mission.stages.indexWhere((s) => s.id == before.stage);
    final to = mission.stages.indexWhere((s) => s.id == progress.stage);
    if (from < 0 || to <= from) return null;
    final side = progress.side;
    final old = {for (final u in previous.units) u.id};
    final enemies = [
      for (final u in known.units)
        if (!old.contains(u.id) && u.ownerID != side && DiplomacyRules.atWar(next, side, u.ownerID)) u,
    ];
    final stage = mission.stages[to];
    final view = ObjectiveView(next, progress, next.turn);
    Position? place;
    for (final goal in stage.goals) {
      place ??= goal.at ?? placeOf(goal.when, view, known);
    }
    return PartNews(
      mission: scenario.id,
      done: to,
      total: mission.stages.length,
      finished: [for (final s in mission.stages.sublist(from, to)) for (final g in s.goals) g.id],
      goals: [for (final g in stage.goals) g.id],
      newEnemies: enemies.isNotEmpty,
      place: place ?? enemies.firstOrNull?.position,
    );
  }

  /// Where on the map [condition] is decided, null for one that has no place (a number of rounds, a research).
  /// What is done is told by [view], the game itself; a unit is only shown where [known], the game as the player
  /// knows it, has it.
  static Position? placeOf(Condition condition, ObjectiveView view, GameState known) {
    Position centre(Area a) => Position(x: (a.left + a.right) ~/ 2, y: (a.top + a.bottom) ~/ 2);
    Position? member(Iterable<String> groups) {
      final ids = {for (final g in groups) ...?view.progress.tags[g]};
      return known.units.where((u) => ids.contains(u.id)).firstOrNull?.position;
    }

    Position? first(Iterable<Condition> all) {
      for (final c in all) {
        if (placeOf(c, view, known) case final p?) return p;
      }
      return null;
    }

    return switch (condition) {
      GroupIn(:final area) => centre(area),
      Buildings(:final area?) => centre(area),
      Units(:final area?) => centre(area),
      HeldPlace(:final x, :final y) => Position(x: x, y: y),
      GroupBeaten(:final tag) => member([tag]),
      GroupBroken(:final groups) => member(groups),
      Not(:final of) => placeOf(of, view, known),
      // (of several that all count, the one still to do)
      AllOf(:final of) => first(of.where((c) => !c.holds(view))),
      AnyOf(:final of) => first(of),
      Lasting(when: final counted) => placeOf(counted, view, known),
      _ => null,
    };
  }

  /// The ground [condition] is about, where it names some.
  static List<Area> areasOf(Condition condition, ObjectiveView view) => switch (condition) {
        GroupIn(:final area) => [area],
        Buildings(:final area?) => [area],
        Units(:final area?) => [area],
        HeldPlace(:final x, :final y) => [Area(x, y, x, y)],
        // (only a place to be taken: "not so many of us there" names ground to leave)
        Not(of: final HeldPlace held) => areasOf(held, view),
        AllOf(:final of) => [for (final c in of) if (!c.holds(view)) ...areasOf(c, view)],
        AnyOf(:final of) => [for (final c in of) ...areasOf(c, view)],
        Lasting(when: final counted) => areasOf(counted, view),
        _ => const [],
      };

  /// The ground of the goals that are still to do in the part being played; a great battle marks its own, unless its
  /// mission names places.
  static List<Area> goalAreas(GameState state) {
    final progress = state.scenario?.objectives;
    if (progress == null || progress.verdict != null) return const [];
    final mission = ObjectiveLibrary.of(state.scenario!.id);
    if (mission.battle != null && mission.places.isEmpty) return const [];
    final view = ObjectiveView(state, progress, state.turn);
    final open = [
      for (final goal in mission.stages.firstWhere((s) => s.id == progress.stage).goals)
        if (!goal.when.holds(view)) ..._standingAreasOf(goal.when, view),
    ];
    // (the same ground once, however many conditions speak of it)
    return {for (final a in open) (a.left, a.top, a.right, a.bottom): a}.values.toList();
  }

  /// Like [areasOf], but the ground where units have to stand stays until the whole goal holds: who has walked there
  /// must still see where to stay.
  static List<Area> _standingAreasOf(Condition condition, ObjectiveView view) => switch (condition) {
        AllOf(:final of) => [
            for (final c in of)
              if (c is GroupIn || c is Units) ...areasOf(c, view) else if (!c.holds(view)) ..._standingAreasOf(c, view),
          ],
        AnyOf(:final of) => [for (final c in of) ..._standingAreasOf(c, view)],
        Lasting(when: final counted) => _standingAreasOf(counted, view),
        _ => areasOf(condition, view),
      };
}
