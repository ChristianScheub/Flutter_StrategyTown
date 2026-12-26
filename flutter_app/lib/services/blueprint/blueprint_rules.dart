import 'dart:math' as math;

import 'package:game_core/game_core.dart';

import '../../l10n/app_texts.dart';
import '../../ui3d/plan/wall_plan.dart';
import '../auto_harvest/send_build.dart';
import 'blueprint.dart';

/// Why a step cannot be built now.
enum StepProblem {
  /// Not enough in the store: the architect waits at this step.
  money,

  /// Not researched yet: the next step goes first.
  research,

  /// The tile does not allow it now (taken, outside the own land, ...): the next step goes first.
  blocked,
}

/// What an architect does for a blueprint in one turn.
class BlueprintTurn {
  final List<GameCommand> commands;

  /// Steps the architect found no way to.
  final Set<int> noWay;

  const BlueprintTurn(this.commands, this.noWay);
}

/// Works out blueprints. Pure: it only asks the game's rules (on copies of the
/// state) and never changes the game.
abstract final class BlueprintRules {
  /// Whether nothing of [step] is left to build.
  static bool isDone(GameState state, String me, BuildStep step) => step.isRow
      ? open(state, me, step).isEmpty
      : state.buildings.any((b) => b.ownerID == me && b.type == step.type && b.position == step.site);

  /// The tiles of [step] still to build.
  static List<Position> open(GameState state, String me, BuildStep step) => step.isRow
      ? [
          // A tile that is taken for now (a building, foreign land, a flood) stays open: it waits.
          for (final t in step.tiles)
            if (const {PlanSpot.wall, PlanSpot.blocked}.contains(WallPlanner.spotOf(state, me, t, type: step.type))) t
        ]
      : (isDone(state, me, step) ? const [] : [step.site]);

  /// The tiles [step] keeps for itself: all of a row that has nothing of its
  /// kind yet, also one that takes nothing for now (a dam's tile in a drought).
  static List<Position> held(GameState state, String me, BuildStep step) => step.isRow
      ? [
          for (final t in step.tiles)
            if (!state.buildings.any((b) => b.ownerID == me && b.type == step.type && b.position == t)) t
        ]
      : open(state, me, step);

  static WallPlan _plan(String unitId, BuildStep step) => WallPlan(unitId: unitId, tiles: step.tiles, type: step.type);

  /// Why [unit] cannot go on with [step] now (null: it can).
  static StepProblem? problemOf(GameState state, String me, Unit unit, BuildStep step) {
    if (!ResearchRules.canBuild(state, me, step.type)) return StepProblem.research;
    if (step.isRow) {
      if (!isDone(state, me, step) && WallPlanner.remaining(state, me, _plan('', step)).isEmpty) {
        return StepProblem.blocked;
      }
      return WallPlanner.affordable(state, me, type: step.type) == 0 ? StepProblem.money : null;
    }
    if (isDone(state, me, step)) return null;
    if (state.getBuildingAt(step.site) != null) return StepProblem.blocked;
    return switch (buildError(state, me, unit, step)) {
      null => null,
      ActionError.notEnoughResources => StepProblem.money,
      ActionError.notResearched => StepProblem.research,
      _ => StepProblem.blocked,
    };
  }

  /// What the build rule itself says to a building step, as if the architect
  /// stood on its tile with all actions (null: it can be built; rows have no one answer).
  static ActionError? buildError(GameState state, String me, Unit unit, BuildStep step) => step.isRow
      ? null
      : BuildRules.buildWithUnit(SendBuild.rested(state, unit, at: step.site), me, unit.id, step.type).error;

  /// Why [error] keeps a building off [at], in words (null: the rules give no reason to name).
  static String? reason(GameState state, Position at, ActionError? error, {BuildingType? type}) {
    final text = SendBuild.failureText(state, at, error, type: type);
    return text == tr('sendBuild:failOther') ? null : text;
  }

  /// The step the architect goes on with: the first that is neither done nor
  /// held up by research or its tile (short of money it stays the one).
  static BuildStep? current(GameState state, String me, Unit unit, List<BuildStep> steps,
      {Set<int> noWay = const {}}) {
    for (final s in steps) {
      if (isDone(state, me, s) || noWay.contains(s.id)) continue;
      final p = problemOf(state, me, unit, s);
      if (p == null || p == StepProblem.money) return s;
    }
    return null;
  }

  /// What the next round of [step] costs: one building, or the walls a round
  /// takes (two actions).
  static Map<ResourceType, int> nextCost(GameState state, String me, BuildStep step) {
    final cost = ResearchRules.buildCost(state, me, step.type);
    if (step.type != BuildingType.wall) return cost;
    final n = math.min(2, WallPlanner.remaining(state, me, _plan('', step)).length);
    return {for (final e in cost.entries) e.key: e.value * n};
  }

  /// The price of all that is still to build in [steps].
  static Map<ResourceType, int> totalCost(GameState state, String me, List<BuildStep> steps) {
    final out = <ResourceType, int>{};
    for (final s in steps) {
      final n = open(state, me, s).length;
      for (final e in ResearchRules.buildCost(state, me, s.type).entries) {
        if (e.value > 0 && n > 0) out[e.key] = (out[e.key] ?? 0) + e.value * n;
      }
    }
    return out;
  }

  /// About how many rounds [steps] take an architect standing at [from]: two
  /// actions a round, one a tile walked, one a wall or dam, two a building.
  static int rounds(GameState state, String me, Position? from, List<BuildStep> steps) {
    var actions = 0;
    var at = from;
    for (final s in steps) {
      for (final t in open(state, me, s)) {
        actions += (at == null ? 0 : t.manhattanDistance(at)) + (s.isRow ? 1 : 2);
        at = t;
      }
    }
    return (actions + 1) ~/ 2;
  }

  /// What [unitId] does this turn: the current step, and the next one while
  /// actions are left. Short of money the architect walks there and waits.
  static BlueprintTurn turn(GameState start, String me, String unitId, List<BuildStep> steps) {
    var state = start;
    final commands = <GameCommand>[];
    final noWay = <int>{};

    bool apply(GameCommand c) {
      final r = executeCommand(state, c);
      if (!r.ok) return false;
      state = r.state;
      commands.add(c);
      return true;
    }

    for (final step in steps) {
      var unit = GameState.unitById(state.units, unitId);
      if (unit == null || unit.ownerID != me || unit.actionsLeft <= 0) break;
      if (isDone(state, me, step)) continue;
      final problem = problemOf(state, me, unit, step);
      if (problem == StepProblem.research || problem == StepProblem.blocked) continue;
      if (step.isRow) {
        final t = WallPlanner.planTurn(state, me, _plan(unitId, step));
        var ok = true;
        for (final c in t.commands) {
          if (!(ok = apply(c))) break;
        }
        if (!ok || (t.hold == PlanHold.noWay && t.commands.isEmpty)) {
          noWay.add(step.id);
          continue;
        }
        if (t.finished) continue;
        break;
      }
      if (unit.position != step.site) {
        final route = PathFinder.path(state, unit, step.site);
        final to = route == null || route.isEmpty ? null : MovementRules.legEnd(state, unit, route);
        if (to == null || !apply(MoveUnit(me, unitId, to))) {
          noWay.add(step.id);
          continue;
        }
        unit = GameState.unitById(state.units, unitId);
        if (unit == null || unit.position != step.site) break;
      }
      if (!apply(BuildWithUnit(me, unitId, step.type))) break;
    }
    return BlueprintTurn(commands, noWay);
  }
}
