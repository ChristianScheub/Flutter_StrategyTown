import '../../models/game/game_state.dart';
import '../../models/game/objective_state.dart';
import '../game_changes.dart';
import '../territory_expulsion.dart';
import '../territory_rules.dart';
import 'conditions.dart';
import 'objective_library.dart';
import 'objectives.dart';

/// Moves a mission on: counts what was lost, fires triggers, checks defeat, goals and the round limit. Both
/// hooks cost one null check in a game without objectives.
abstract final class ObjectiveRules {
  /// After a command of any side. [usedUp] is the unit the command itself consumed (a settler founding a city, a
  /// worker building), which is no loss.
  static GameState afterCommand(GameState before, GameState after,
      {String? usedUp, bool harvested = false, bool declaredWar = false, String? actor}) {
    final progress = after.scenario?.objectives;
    if (progress == null || progress.verdict != null) return after;
    final mine = actor == progress.side;
    final done = {
      ...progress.done,
      if (mine && harvested) Counter.harvested,
      if (mine && declaredWar) Counter.warDeclared,
      if (mine && after.events.sites.length < before.events.sites.length) Counter.ruinFound,
      if (after.researchOf(progress.side).active.length >= 2) Counter.twoUniversitiesBusy,
    };
    final counted = _count(before, after, progress.copyWith(done: done), usedUp: usedUp);
    // After another side's command the player's turn of this round is over: a notice given now is first seen in the next.
    return _check(after.copyWith(scenario: after.scenario!.withObjectives(counted)), after.turn,
        roundEnded: false, unseen: !mine);
  }

  /// At the end of a round: [before] is the state the round ended with (before the towers fired), [after] the state
  /// of the new round, [starved] the units that deserted for want of food.
  static GameState endOfRound(GameState before, GameState after, {Set<String> starved = const {}}) {
    final progress = after.scenario?.objectives;
    if (progress == null || progress.verdict != null) return after;
    final counted = _streaks(after, _count(before, after, progress, starved: starved), before.turn);
    final next = _check(after.copyWith(scenario: after.scenario!.withObjectives(counted)), before.turn, roundEnded: true);
    // A trigger may have made war or peace: nobody stays on land they have no right to be on.
    return TerritoryRules.sameBorders(after.diplomacy, next.diplomacy) ? next : TerritoryExpulsion.settle(next).$1;
  }

  /// The lasting goals of the current stage, counted on the state the round ended in.
  static ObjectiveState _streaks(GameState state, ObjectiveState progress, int round) {
    final stage = ObjectiveLibrary.of(state.scenario!.id).stages.firstWhere((s) => s.id == progress.stage);
    final view = ObjectiveView(state, progress, round);
    Map<String, int>? streaks;
    for (final goal in stage.goals) {
      final lasting = goal.when;
      if (lasting is! Lasting || (lasting.paused?.holds(view) ?? false)) continue;
      (streaks ??= {...progress.streaks})[lasting.id] = lasting.when.holds(view) ? lasting.count(view) + 1 : 0;
    }
    return streaks == null ? progress : progress.copyWith(streaks: streaks);
  }

  static ObjectiveState _count(GameState before, GameState after, ObjectiveState progress,
      {String? usedUp, Set<String> starved = const {}}) {
    if (identical(before.units, after.units) && identical(before.buildings, after.buildings)) return progress;
    Map<String, Map<String, int>>? lost;
    var done = progress.done;
    void add(String owner, String type) {
      lost ??= {for (final e in progress.lost.entries) e.key: {...e.value}};
      final of = lost![owner] ??= {};
      of[type] = (of[type] ?? 0) + 1;
    }

    for (final change in GameChanges.between(before, after, starved: starved)) {
      switch (change) {
        case BuildingChange(kind: ChangeKind.gone || ChangeKind.captured, before: final b):
          add(b.ownerID, b.type.name);
        case UnitChange(kind: ChangeKind.gone || ChangeKind.starved, before: final u) when u.id != usedUp:
          add(u.ownerID, u.type.name);
          if (change.kind == ChangeKind.starved && u.ownerID == progress.side) done = {...done, Counter.unitStarved};
        default:
      }
    }
    return lost == null && identical(done, progress.done) ? progress : progress.copyWith(lost: lost, done: done);
  }

  static GameState _check(GameState state, int round, {required bool roundEnded, bool unseen = false}) {
    final mission = ObjectiveLibrary.of(state.scenario!.id);
    var next = state;
    ObjectiveState progress() => next.scenario!.objectives!;
    void put(ObjectiveState p) => next = next.copyWith(scenario: next.scenario!.withObjectives(p));
    ObjectiveView view() => ObjectiveView(next, progress(), round);
    void end({required bool won}) => put(progress().copyWith(
        verdict: Verdict(
            won: won,
            round: round,
            stars: won ? 1 + mission.stars.where((s) => s.when.holds(view())).length : 0)));

    while (true) {
      final index = mission.stages.indexWhere((s) => s.id == progress().stage);
      final stage = mission.stages[index];
      void fire(Trigger trigger) {
        put(progress().copyWith(fired: {...progress().fired, trigger.id}));
        for (final effect in trigger.then) {
          next = effect.apply(view());
        }
      }

      // Those whose notice has run out act first, whatever stage they are of.
      if (progress().due.isNotEmpty) {
        for (final trigger in mission.allTriggers) {
          final round = progress().due[trigger.id];
          if (round == null || next.turn < round) continue;
          put(progress().copyWith(due: {...progress().due}..remove(trigger.id)));
          fire(trigger);
        }
      }
      for (final trigger in [...stage.triggers, ...mission.triggers, ...ObjectiveLibrary.impliedOf(state.scenario!.id)]) {
        if (progress().fired.contains(trigger.id) || progress().due.containsKey(trigger.id) || !trigger.when.holds(view())) {
          continue;
        }
        if (trigger.warning > 0) {
          final at = next.turn + trigger.warning + (unseen ? 1 : 0);
          put(progress().copyWith(due: {...progress().due, trigger.id: at}));
        } else {
          fire(trigger);
        }
      }
      // Defeat before victory; losing the player is always a defeat.
      if (next.isEliminated(progress().side) || mission.defeat.any((c) => c.holds(view()))) {
        end(won: false);
        return next;
      }
      if (!stage.goals.every((g) => g.when.holds(view()))) break;
      if (index == mission.stages.length - 1) {
        end(won: true);
        return next;
      }
      put(progress().copyWith(stage: mission.stages[index + 1].id, since: next.turn));
    }
    // The limit comes after the goals: a goal reached in the last round still counts.
    final limit = mission.roundLimit;
    if (roundEnded && limit != null && round >= limit) end(won: false);
    return next;
  }
}
